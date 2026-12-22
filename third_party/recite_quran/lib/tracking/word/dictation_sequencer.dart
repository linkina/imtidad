import 'dart:math';

import '../../data/quran_data.dart';
import '../tajweed/error_explainer.dart';
import 'dictation_matcher.dart';
import 'phoneme_alignment_isolate.dart';

// ═══════════════════════════════════════════════════════════════════════════════
// Forward Dictation Sequencer (Direct Continuous String Matching)
//
// Per-word sequential matching with anchored consumption:
// 1. Slice the continuous ASR string at the character anchor.
// 2. Try matching the current word. If GREEN → commit, advance anchor & cursor.
// 3. If current word fails, try skip+1 and skip+2 (omission detection).
// 4. If nothing matches → stay NEUTRAL, wait for more text.
// 5. Loop: after each commit, immediately try the next word.
// ═══════════════════════════════════════════════════════════════════════════════

class DictationSequencer {
  final void Function(Map<String, dynamic> event) onEvent;

  // ── Reference ──
  List<int> wordBoundaries = [];
  String fullPhonemes = '';
  bool isTajweed = false;
  int currentSurahNumber = 0;
  List<List<WordTajweedRule>>? surahWordRules;

  // ── ASR Stream ──
  String currentSegmentAsrText = '';
  List<double> currentSegmentTimestamps = [];
  int asrCharAnchor = 0;
  int _trimmedOffset = 0;
  String? _pendingTail;

  // ── Tracking ──
  int targetWordCursor = 0;
  final Set<int> committedGreenWords = {};
  final Set<int> committedRedWords = {};
  String? lastMatchedPhoneme;

  /// Imtidad : dernier mot du passage récité.
  int? _endWord;

  /// Imtidad : mots signalés oubliés → place dans le texte entendu (depuis le
  /// début du segment) à partir de laquelle on cherche leur correction.
  final Map<int, int> _toCorrect = {};

  // =========================================================================
  // [EARLY MATCHING / FAST WORD COMMITTING - TAJWEED OFF]
  // -------------------------------------------------------------------------
  // Master toggle lives in `QuranDictationMatcher.kEnableEarlyMatching`.
  // - When FALSE: All early matching, tail reservation, and shield logic are
  //   completely skipped. Sequencer behaves 100% identically to baseline.
  // - When TRUE:  Shield holds upcoming words while trailing Madd/vowels decay.
  // =========================================================================
  static const bool kEnableEarlyMatching =
      QuranDictationMatcher.kEnableEarlyMatching;

  final QuranDictationMatcher _matcher = QuranDictationMatcher();
  TrackerConfig config = const TrackerConfig();

  DictationSequencer(this.onEvent);

  /// Updates the tracking configuration dynamically at runtime.
  void updateConfig(TrackerConfig newConfig) {
    config = newConfig;
  }

  int get _wordCount => max(0, wordBoundaries.length - 1);

  void debugLog(String message) {
    final buf = (asrCharAnchor < currentSegmentAsrText.length)
        ? currentSegmentAsrText.substring(asrCharAnchor)
        : '';
    onEvent(DebugLogEvent(message: message, asrBuffer: buf).toMap());
  }

  // ─────────────────────────────────────────────────────────────────────────────
  // Public API (called from Isolate message handler)
  // ─────────────────────────────────────────────────────────────────────────────

  void setSurahReference(SetSurahReferenceCommand cmd) {
    currentSurahNumber = cmd.surahNumber;
    fullPhonemes = cmd.fullPhonemes.replaceAll(' ', '');
    wordBoundaries = cmd.boundaries;
    isTajweed = cmd.isTajweed;
    surahWordRules = cmd.wordRules;

    committedGreenWords.clear();
    committedRedWords.clear();
    asrCharAnchor = 0;
    _trimmedOffset = 0;
    _pendingTail = null;
    _endWord = cmd.endGlobalWord;
    _toCorrect.clear();

    if (cmd.forceClear) {
      currentSegmentAsrText = '';
      currentSegmentTimestamps = [];
    }

    targetWordCursor = cmd.startGlobalWord.clamp(0, _wordCount);
    lastMatchedPhoneme = null;

    debugLog(
      '📖 Surah $currentSurahNumber | $_wordCount words | cursor=$targetWordCursor | tajweed=$isTajweed',
    );

    if (!cmd.forceClear && currentSegmentAsrText.isNotEmpty) {
      _processSequence();
    }
  }

  void jumpToWord(JumpToWordCommand cmd) {
    targetWordCursor = cmd.globalWordIndex.clamp(0, _wordCount);
    currentSegmentAsrText = '';
    currentSegmentTimestamps = [];
    asrCharAnchor = 0;
    _trimmedOffset = 0;
    _pendingTail = null;
    lastMatchedPhoneme = null;
    _toCorrect.clear();
    committedGreenWords.removeWhere((w) => w >= targetWordCursor);
    committedRedWords.removeWhere((w) => w >= targetWordCursor);
    debugLog('🎯 Jumped to word $targetWordCursor');
  }

  void syncStream(SyncStreamCommand cmd) {
    if (cmd.isNewSegment || cmd.asrText.length < _trimmedOffset) {
      currentSegmentAsrText = '';
      currentSegmentTimestamps = [];
      asrCharAnchor = 0;
      _trimmedOffset = 0;
      _pendingTail = null;
      _toCorrect.updateAll((w, from) => 0);
      debugLog('🔄 New segment');
    }
    currentSegmentAsrText = cmd.asrText.substring(_trimmedOffset);
    final int tsStart = min(_trimmedOffset, cmd.timestamps.length);
    currentSegmentTimestamps = cmd.timestamps.sublist(tsStart);
    _processSequence();
  }

  // ─────────────────────────────────────────────────────────────────────────────
  // Core Tracking Loop
  // ─────────────────────────────────────────────────────────────────────────────

  // ─────────────────────────────────────────────────────────────────────────────
  // [EARLY MATCHING - TAIL DRAIN HELPER: START]
  // Absorbs prolonged Madd vowels or unuttered trailing letters of an early-committed
  // word. If reciter moves on to next word (non-tail phoneme), lifts immediately.
  // ─────────────────────────────────────────────────────────────────────────────
  void _drainPendingTail() {
    if (!kEnableEarlyMatching) {
      _pendingTail = null;
      return;
    }
    if (_pendingTail == null || _pendingTail!.isEmpty) return;
    int tailIdx = 0;
    while (asrCharAnchor < currentSegmentAsrText.length &&
        tailIdx < _pendingTail!.length) {
      final int code = currentSegmentAsrText.codeUnitAt(asrCharAnchor);
      final int expectedCode = _pendingTail!.codeUnitAt(tailIdx);
      if (code == expectedCode) {
        asrCharAnchor++;
        tailIdx++;
      } else if (PhoneticCostEngine.isMaddVowel(expectedCode) &&
          PhoneticCostEngine.isMaddVowel(code)) {
        // Absorbs repeated / prolonged vowel frames without advancing tailIdx
        asrCharAnchor++;
      } else {
        // Non-tail sound arrived (reciter moved on to next word); lift shield immediately
        _pendingTail = null;
        return;
      }
    }
    if (tailIdx >= _pendingTail!.length) {
      _pendingTail = null;
    }
  }
  // [EARLY MATCHING - TAIL DRAIN HELPER: END]
  // ─────────────────────────────────────────────────────────────────────────────

  /// Imtidad : place (dans [asr]) du premier phonème aligné sur le mot.
  static int _startOf(WordMatchResult r) {
    for (final a in r.trace) {
      if (a.opType != 'delete' && a.predIdx >= 0) return a.predIdx;
    }
    return r.tokensConsumed;
  }

  /// Imtidad : le mot [w] est dit au début de [asr], à [lead] phonèmes près.
  bool _follows(String asr, int w, int lead) {
    if (asr.isEmpty || w >= _wordCount) return false;
    final r = _match(asr, w, w);
    return r != null && !r.isPartial && _startOf(r) <= lead;
  }

  WordMatchResult? _match(
    String asr,
    int startW,
    int endW, [
    TrackerConfig? cfg,
  ]) => _matcher.matchWord(
    asrText: asr,
    asrTimestamps: const [],
    fullPhonemes: fullPhonemes,
    refStart: wordBoundaries[startW],
    refEnd: wordBoundaries[endW + 1],
    config: cfg ?? config,
  );

  static const int _joinLead = 5;

  /// Imtidad : un saut n'est cru que si la récitation continue après le mot
  /// retrouvé. Un mot isolé peut venir de l'isti'adha, d'une reprise de
  /// quelques mots en arrière ou d'un mot fréquent.
  bool _confirmSkip(String rest, int endW, double cost) {
    final int last = _endWord ?? _wordCount - 1;
    if (endW >= last) return true;
    final next = rest.isEmpty ? null : _match(rest, endW + 1, endW + 1);
    if (next != null && !next.isPartial && _startOf(next) <= _joinLead) {
      if (_justSaid(endW, 2, 8)) return false;
      // Deux petits mots à peu près entendus peuvent être un hasard : il en
      // faut un troisième.
      final int len = wordBoundaries[endW + 2] - wordBoundaries[endW];
      return cost + next.pathCost <= 0.15 ||
          len >= 14 ||
          endW + 1 >= last ||
          _follows(
            rest.substring(next.tokensConsumed),
            endW + 2,
            _joinLead,
          );
    }
    if (_justSaid(endW, 1, 8)) return false;
    // Le mot suivant est mal dit ou mal entendu, mais pas l'un des deux
    // d'après.
    for (int w = endW + 2; w <= endW + 3 && w < _wordCount; w++) {
      final int len = wordBoundaries[w] - wordBoundaries[endW + 1];
      if (rest.length > len ~/ 2 && _follows(rest, w, len + _joinLead)) {
        return true;
      }
    }
    return false;
  }

  /// Imtidad : le suivi a perdu le fil (beaucoup de sons sans aucun mot
  /// retrouvé). On cherche alors plus loin, mais jamais sur deux mots qui se
  /// suivent aussi un peu en arrière : ce serait une simple reprise.
  static const int _lostAfter = 45;
  static const int _lostSkip = 8;

  bool _lostMatch(String rest, int endW, double cost) {
    if (!_follows(rest, endW + 1, _joinLead)) return false;
    if (endW + 1 >= _wordCount) return false;
    return !_justSaid(endW, 2, 40);
  }

  static final RegExp _vowels = RegExp('[\u064E\u064F\u0650\u06E5\u06E6]');

  /// Imtidad : les [count] mots à partir de [w] sont aussi (aux voyelles
  /// près) dans les [back] derniers mots récités : les entendre peut être une
  /// simple reprise en arrière, pas un saut en avant.
  bool _justSaid(int w, int count, int back) {
    String key(int k) => _getWordReference(k).replaceAll(_vowels, '');
    for (int p = max(0, targetWordCursor - back); p < targetWordCursor; p++) {
      bool same = true;
      for (int i = 0; i < count && same; i++) {
        final String x = key(p + i), y = key(w + i);
        // Même mot, avec ou sans « wa » / « fa » devant.
        same = x == y ||
            (min(x.length, y.length) >= 3 && (x.endsWith(y) || y.endsWith(x)));
      }
      if (same) return true;
    }
    return false;
  }

  /// Imtidad : dans [asr] (ce qui a été dit à la place des mots sautés), le
  /// mot [w] est assez reconnaissable pour ne pas être compté faux. Renvoie
  /// ce qu'il consomme, ou -1.
  int _doubtful(String asr, int w, {bool lost = false}) {
    if (asr.isEmpty) return -1;
    // Fil perdu : la voix était là, on est plus indulgent.
    final double c = config.omissionDoubtCost + (lost ? 0.10 : 0);
    final r = _match(
      asr,
      w,
      w,
      config.copyWith(
        defaultMaxPathCost: c,
        mediumWordPathCost: c,
        shortWordPathCost: min(c, 0.34),
      ),
    );
    return r == null || r.isPartial ? -1 : r.tokensConsumed;
  }

  /// Imtidad : un mot signalé oublié est redit. Tant que la récitation n'a
  /// pas avancé, le mot seul suffit ; ensuite il faut aussi un voisin, car un
  /// mot fréquent revient plus loin dans le texte.
  void _lookForCorrections() {
    for (final int w in _toCorrect.keys.toList()..sort()) {
      if (targetWordCursor - w > correctionWindow) {
        _toCorrect.remove(w);
        continue;
      }
      int from = max(0, _toCorrect[w]! - _trimmedOffset);
      while (from < currentSegmentAsrText.length) {
        final String asr = currentSegmentAsrText.substring(from);
        final r = _match(asr, w, w);
        if (r == null || r.isPartial || r.tokensConsumed <= 0) break;
        final String before = asr.substring(0, _startOf(r));
        final String after = asr.substring(r.tokensConsumed);
        final bool alone =
            targetWordCursor - w <= config.maxSkipWords + 1 &&
            from + _startOf(r) + 1 >= asrCharAnchor &&
            wordBoundaries[w + 1] - wordBoundaries[w] >= 4;
        if (alone || _endsWith(before, w - 1) || _follows(after, w + 1, 3)) {
          _toCorrect.remove(w);
          _commitGreen(w, r, asr, const []);
          break;
        }
        from += r.tokensConsumed;
      }
    }
  }

  /// Le mot [w] est dit à la fin de [asr].
  bool _endsWith(String asr, int w) {
    if (w < 0 || asr.isEmpty) return false;
    final int len = wordBoundaries[w + 1] - wordBoundaries[w];
    final String tail = asr.substring(max(0, asr.length - len - 3));
    final r = _match(tail, w, w);
    return r != null && !r.isPartial && tail.length - r.tokensConsumed <= 3;
  }

  /// Nombre de mots récités après lesquels on n'attend plus de correction.
  static const int correctionWindow = 12;

  void _processSequence() {
    _follow();
    if (_toCorrect.isNotEmpty) _lookForCorrections();
    _trimHead();
  }

  void _follow() {
    final int wordCount = _wordCount;

    while (asrCharAnchor < currentSegmentAsrText.length &&
        targetWordCursor < wordCount) {
      // [EARLY MATCHING - FRONTIER SHIELD: START]
      // When early matching is enabled and Tajweed is OFF, drain unuttered tail
      // phonemes from previous word before matching the next word.
      if (kEnableEarlyMatching && !isTajweed && _pendingTail != null) {
        _drainPendingTail();
        if (_pendingTail != null) break;
      }
      // [EARLY MATCHING - FRONTIER SHIELD: END]

      final unconsumed = currentSegmentAsrText.substring(asrCharAnchor);
      final int tsStart = min(asrCharAnchor, currentSegmentTimestamps.length);
      final unconsumedTs = currentSegmentTimestamps.sublist(tsStart);

      final int maxSkip = unconsumed.length > _lostAfter
          ? _lostSkip
          : config.maxSkipWords;
      bool matched = false;
      bool waitingForPartial = false;

      // Outer loop: how many words to SKIP (0 = no skip, 1 = skip W, etc.)
      for (
        int skip = 0;
        skip <= maxSkip && targetWordCursor + skip < wordCount;
        skip++
      ) {
        final int startW = targetWordCursor + skip;

        // Inner loop: try single word first, then try merging with the next word (Wasl handling)
        for (int merge = 1; merge <= 2; merge++) {
          final int endW = startW + merge - 1;
          if (endW >= wordCount) break;

          final int refStart = wordBoundaries[startW];
          final int refEnd = (endW + 1 < wordBoundaries.length)
              ? wordBoundaries[endW + 1]
              : fullPhonemes.length;

          WordMatchResult? result = _matcher.matchWord(
            asrText: unconsumed,
            asrTimestamps: unconsumedTs,
            fullPhonemes: fullPhonemes,
            refStart: refStart,
            refEnd: refEnd,
            config: config,
            isTajweed: isTajweed,
          );

          if (result != null) {
            if (result.isPartial) {
              if (skip == 0) {
                waitingForPartial = true;
                break; // Stop looking ahead, wait for next segment
              } else {
                continue; // A future word is partially matched, ignore for now
              }
            }

            if (result.tokensConsumed > 0) {
              // Ensure that merged words are actually legitimate boundary-merges (Wasl/Idgham)
              if (merge > 1 &&
                  !_isValidMerge(result, startW, endW, unconsumed)) {
                continue; // Reject this merge and try another combination
              }

              // 1. Mark skipped words RED
              if (skip > 0) {
                // Imtidad : le premier endroit où le mot se retrouve n'est pas
                // forcément le bon, on essaie aussi plus loin.
                int from = 0;
                final bool Function(String, int, double) confirm =
                    skip > config.maxSkipWords ? _lostMatch : _confirmSkip;
                while (!confirm(
                  unconsumed.substring(from + result!.tokensConsumed),
                  endW,
                  result.pathCost,
                )) {
                  from += result.tokensConsumed;
                  result = _match(unconsumed.substring(from), startW, endW);
                  if (result == null ||
                      result.isPartial ||
                      result.tokensConsumed <= 0) {
                    result = null;
                    break;
                  }
                }
                if (result == null) continue;
                String said = unconsumed.substring(0, from + _startOf(result));
                final int heardAt = _trimmedOffset + asrCharAnchor;
                for (int s = 0; s < skip; s++) {
                  final int w = targetWordCursor + s;
                  final int used = _doubtful(
                    said,
                    w,
                    lost: skip > config.maxSkipWords,
                  );
                  if (used > 0) {
                    said = said.substring(used);
                    _commitGreen(w, result, unconsumed, unconsumedTs);
                  } else {
                    _commitRed(w, startW);
                    _toCorrect[w] =
                        heardAt + from + result.tokensConsumed;
                  }
                }
                asrCharAnchor += from;
              }
              // 2. Mark the matched (or merged) words GREEN
              for (int m = 0; m < merge; m++) {
                final w = startW + m;
                _commitGreen(w, result, unconsumed, unconsumedTs);
              }

              asrCharAnchor += result.tokensConsumed;
              targetWordCursor = endW + 1;
              matched = true;

              // ─────────────────────────────────────────────────────────────────
              // [EARLY MATCHING - TAIL RESERVATION: START]
              // -----------------------------------------------------------------
              // If early matching is active and Tajweed is OFF:
              // When a word commits early (before reciter finished trailing letters),
              // reserve the remaining unuttered phonemes as `_pendingTail`.
              // Upcoming words won't be allowed to match against these leftovers.
              // If `kEnableEarlyMatching == false`, this block is completely skipped.
              // -----------------------------------------------------------------
              if (kEnableEarlyMatching && !isTajweed) {
                final int wordRefEnd = (endW + 1 < wordBoundaries.length)
                    ? wordBoundaries[endW + 1]
                    : fullPhonemes.length;
                int lastMatchedRef = -1;
                for (int k = result.trace.length - 1; k >= 0; k--) {
                  if (result.trace[k].opType != 'delete') {
                    lastMatchedRef = result.trace[k].refIdx;
                    break;
                  }
                }
                if (lastMatchedRef != -1 && lastMatchedRef < wordRefEnd - 1) {
                  _pendingTail = fullPhonemes.substring(
                    lastMatchedRef + 1,
                    wordRefEnd,
                  );
                  _drainPendingTail();
                } else {
                  _pendingTail = null;
                }
              }
              // [EARLY MATCHING - TAIL RESERVATION: END]
              // ─────────────────────────────────────────────────────────────────
              break;
            }
          }
        }

        if (matched || waitingForPartial) break;
      }

      if (!matched) break; // Wait for more ASR text
    }

  }

  void _trimHead() {
    // Sliding-window head-trimming:
    // Keep a generous 50-phoneme cushion (~7-9 words) of consumed text.
    // If consumed text exceeds 100 phonemes, trim the oldest text from the head.
    const int keepCushion = 50;
    if (asrCharAnchor > keepCushion + 50) {
      final int trim = asrCharAnchor - keepCushion;
      _trimmedOffset += trim;
      currentSegmentAsrText = currentSegmentAsrText.substring(trim);
      currentSegmentTimestamps = currentSegmentTimestamps.sublist(
        min(trim, currentSegmentTimestamps.length),
      );
      asrCharAnchor = keepCushion;
    }
  }

  // ─────────────────────────────────────────────────────────────────────────────
  // Commit Helpers
  // ─────────────────────────────────────────────────────────────────────────────

  void _commitGreen(
    int w,
    WordMatchResult result,
    String slicedAsr,
    List<double> slicedTs,
  ) {
    if (committedGreenWords.contains(w)) return;
    committedGreenWords.add(w);
    committedRedWords.remove(w);

    // Tajweed evaluation
    List<Map<String, dynamic>>? tajweedErrors;
    if (isTajweed && result.trace.isNotEmpty) {
      final List<WordTajweedRule> expectedWordRules =
          (surahWordRules != null && w < surahWordRules!.length)
              ? surahWordRules![w]
              : const [];

      final errors = ErrorExplainer.evaluatePreAlignedWords(
        alignments: result.trace,
        fullPhonemes: fullPhonemes,
        wordBoundaries: wordBoundaries,
        currentAsrText: slicedAsr,
        trackingTimestamps: slicedTs,
        bestAsrStartIdx: 0,
        targetCharCursor: 0,
        startWordId: w,
        nextWordId: w + 1,
        totalAyahWords: max(1, _wordCount),
        expectedWordRules: expectedWordRules,
        config: config,
      );
      if (errors.containsKey(w)) {
        tajweedErrors = errors[w]!.map((e) => e.toMap()).toList();
      }
    }

    final String refText = _getWordReference(w);
    debugLog(
      '✅ [GREEN] Word $w (Ref: "$refText") -> ASR: "${result.cleanAsr}" (cost=${result.pathCost.toStringAsFixed(2)})',
    );

    onEvent(
      WordMatchedEvent(
        wordId: w,
        score: max(0.0, 1.0 - result.pathCost),
        cleanAsr: result.cleanAsr,
        isRed: false,
        isNeutral: false,
        tajweedErrors: tajweedErrors,
      ).toMap(),
    );

    if (w + 1 < wordBoundaries.length && wordBoundaries[w + 1] - 1 < fullPhonemes.length) {
      lastMatchedPhoneme = fullPhonemes[wordBoundaries[w + 1] - 1];
    }
  }

  void _commitRed(int w, int matchedWordIndex) {
    if (committedRedWords.contains(w) || committedGreenWords.contains(w)) {
      return;
    }
    committedRedWords.add(w);

    final String refText = _getWordReference(w);
    final String matchedRefText = _getWordReference(matchedWordIndex);

    debugLog(
      '❌ [RED] Word $w (Ref: "$refText") skipped because lookahead matched Word $matchedWordIndex (Ref: "$matchedRefText")',
    );

    onEvent(
      WordMatchedEvent(
        wordId: w,
        score: 0.0,
        cleanAsr: '',
        isRed: true,
        isNeutral: false,
      ).toMap(),
    );
  }

  String _getWordReference(int w) {
    if (w < 0 || w >= _wordCount) return "";
    final start = wordBoundaries[w];
    final end = (w + 1 < wordBoundaries.length)
        ? wordBoundaries[w + 1]
        : fullPhonemes.length;
    return fullPhonemes.substring(start, min(end, fullPhonemes.length));
  }

  bool _isValidMerge(
    WordMatchResult result,
    int startW,
    int endW,
    String asrText,
  ) {
    if (startW == endW) return true;

    // The merge feature is specifically for Idgham, Iqlab, Wasl, etc., which happen at the BOUNDARIES.
    for (int w = startW; w <= endW; w++) {
      final int refStart = wordBoundaries[w];
      final int refEnd = (w + 1 < wordBoundaries.length)
          ? wordBoundaries[w + 1]
          : fullPhonemes.length;
      final int wordLen = refEnd - refStart;

      final int forgiveStart = (w > startW) ? min(2, wordLen ~/ 3) : 0;
      final int forgiveEnd = (w < endW) ? min(2, wordLen ~/ 3) : 0;

      final int coreStart = refStart + forgiveStart;
      final int coreEnd = refEnd - forgiveEnd;
      final int coreLen = coreEnd - coreStart;

      if (coreLen <= 0) continue;

      double coreCost = 0.0;

      for (final align in result.trace) {
        if (align.refIdx >= coreStart && align.refIdx < coreEnd) {
          if (align.opType == 'delete') {
            coreCost += config.costDel;
          } else if (align.opType == 'replace') {
            if (align.predIdx >= 0 &&
                align.refIdx >= 0 &&
                align.predIdx < asrText.length) {
              final int asrCode = asrText.codeUnitAt(align.predIdx);
              final int refCode = fullPhonemes.codeUnitAt(align.refIdx);
              coreCost += PhoneticCostEngine.getSubstitutionCost(asrCode, refCode);
            } else {
              coreCost += config.costIns;
            }
          }
        }
      }

      if ((coreCost / coreLen) > config.maxPathCost) {
        return false;
      }
    }
    return true;
  }
}
