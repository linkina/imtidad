import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/settings.dart';
import '../app/theme.dart';
import '../hifz/hifz_setup_screen.dart' show passageLabel;
import '../hifz/hifz_store.dart';
import '../quran/kfgqpc_document.dart';
import '../quran/quran_repository.dart';
import 'listen_sheet.dart';
import 'recitation_player.dart';
import 'tasmi3.dart';

enum _Mode { record, speech }

/// Tasmi3 : réciter un passage de mémoire, puis vérifier et se noter.
class Tasmi3Screen extends StatefulWidget {
  const Tasmi3Screen({
    super.key,
    required this.riwaya,
    required this.text,
    required this.indexes,
  });

  final Riwaya riwaya;
  final QuranText text;
  final List<int> indexes;

  @override
  State<Tasmi3Screen> createState() => _Tasmi3ScreenState();
}

class _Tasmi3ScreenState extends State<Tasmi3Screen> {
  _Mode _mode = _Mode.record;

  // ---- Enregistrement ----
  final _recorder = AudioRecorder();
  final _mine = AudioPlayer();
  bool _recording = false;
  String? _recordPath;
  Duration _elapsed = Duration.zero;
  Timer? _timer;
  bool _showText = false;

  // ---- Reconnaissance vocale ----
  final _speech = SpeechToText();
  bool _listening = false;
  bool _speechDone = false;
  String _heard = '';
  String? _speechError;

  late final List<String> _words = [
    for (final i in widget.indexes) ...widget.text.allVerses[i].text.split(' '),
  ];

  @override
  void dispose() {
    _timer?.cancel();
    _recorder.dispose();
    _mine.dispose();
    _speech.cancel();
    RecitationPlayer.instance.stop();
    super.dispose();
  }

  Future<void> _startRecording() async {
    final l10n = AppLocalizations.of(context);
    if (!await _recorder.hasPermission()) {
      _snack(l10n.tasmi3MicDenied);
      return;
    }
    await _mine.stop();
    final path = kIsWeb
        ? ''
        : '${(await getTemporaryDirectory()).path}/tasmi3.m4a';
    await _recorder.start(const RecordConfig(), path: path);
    _elapsed = Duration.zero;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => _elapsed += const Duration(seconds: 1));
    });
    setState(() {
      _recording = true;
      _recordPath = null;
      _showText = false;
    });
  }

  Future<void> _stopRecording() async {
    _timer?.cancel();
    final path = await _recorder.stop();
    setState(() {
      _recording = false;
      _recordPath = path;
      _showText = true;
    });
    if (path != null) {
      await (kIsWeb ? _mine.setUrl(path) : _mine.setFilePath(path));
    }
  }

  Future<void> _toggleSpeech() async {
    final l10n = AppLocalizations.of(context);
    if (_listening) {
      await _speech.stop();
      setState(() {
        _listening = false;
        _speechDone = true;
      });
      return;
    }
    final ok = await _speech.initialize(
      onError: (e) => setState(() {
        _speechError = e.errorMsg;
        _listening = false;
      }),
      onStatus: (s) {
        if (s == 'done' || s == 'notListening') {
          if (mounted && _listening) {
            setState(() {
              _listening = false;
              _speechDone = true;
            });
          }
        }
      },
    );
    if (!ok) {
      _snack(l10n.tasmi3SpeechUnavailable);
      return;
    }
    final locales = await _speech.locales();
    final ar = locales
        .where((l) => l.localeId.toLowerCase().startsWith('ar'))
        .map((l) => l.localeId)
        .toList();
    if (ar.isEmpty) {
      _snack(l10n.tasmi3NoArabic);
      return;
    }
    setState(() {
      _heard = '';
      _speechError = null;
      _speechDone = false;
      _listening = true;
    });
    await _speech.listen(
      listenOptions: SpeechListenOptions(
        localeId: ar.contains('ar-SA') ? 'ar-SA' : ar.first,
        listenFor: const Duration(minutes: 5),
        pauseFor: const Duration(seconds: 8),
        partialResults: true,
        listenMode: ListenMode.dictation,
        cancelOnError: true,
      ),
      onResult: (r) => setState(() => _heard = r.recognizedWords),
    );
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _grade(HifzGrade g) async {
    await hifzStore.grade(widget.riwaya, widget.text, widget.indexes, g);
    await hifzStore.recordTasmi3();
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final finished =
        (_mode == _Mode.record && _recordPath != null) ||
        (_mode == _Mode.speech && _speechDone);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.tasmi3Title),
        actions: [
          IconButton(
            tooltip: l10n.audioTitle,
            icon: const Icon(Icons.headphones),
            onPressed: () => showListenSheet(
              context,
              riwaya: widget.riwaya,
              text: widget.text,
              start: widget.indexes.first,
              end: _sameSuraEnd(),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text(
              passageLabel(l10n, widget.text, [
                widget.indexes.first,
                widget.indexes.last,
              ]),
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: SegmentedButton<_Mode>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                  value: _Mode.record,
                  icon: const Icon(Icons.mic_none),
                  label: Text(l10n.tasmi3ModeRecord),
                ),
                ButtonSegment(
                  value: _Mode.speech,
                  icon: const Icon(Icons.science_outlined),
                  label: Text(l10n.tasmi3ModeSpeech),
                ),
              ],
              selected: {_mode},
              onSelectionChanged: _recording || _listening
                  ? null
                  : (s) => setState(() => _mode = s.first),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  _mode == _Mode.record
                      ? l10n.tasmi3RecordHelp
                      : l10n.tasmi3SpeechHelp,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                if (_mode == _Mode.record) ..._recordBody(l10n, theme),
                if (_mode == _Mode.speech) ..._speechBody(l10n, theme),
              ],
            ),
          ),
          RecitationBar(text: widget.text),
          if (finished)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Row(
                  children: [
                    for (final (g, label, color) in [
                      (HifzGrade.again, l10n.hifzAgain, SectionColors.siyam),
                      (
                        HifzGrade.hesitant,
                        l10n.hifzHesitant,
                        SectionColors.streak,
                      ),
                      (HifzGrade.good, l10n.hifzGood, StyleColors.accentDark),
                    ])
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: color,
                              foregroundColor: Colors.white,
                              minimumSize: const Size(0, 48),
                            ),
                            onPressed: () => _grade(g),
                            child: Text(label, textAlign: TextAlign.center),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Fin de la plage écoutable : la fin du passage s'il reste dans la
  /// sourate du premier verset.
  int? _sameSuraEnd() {
    final first = widget.text.allVerses[widget.indexes.first];
    final last = widget.text.allVerses[widget.indexes.last];
    return first.sura == last.sura ? widget.indexes.last : null;
  }

  List<Widget> _recordBody(AppLocalizations l10n, ThemeData theme) => [
    Center(
      child: SizedBox(
        width: 120,
        height: 120,
        child: FilledButton(
          style: FilledButton.styleFrom(
            shape: const CircleBorder(),
            backgroundColor: _recording
                ? SectionColors.siyam
                : SectionColors.hifz,
            foregroundColor: Colors.white,
          ),
          onPressed: _recording ? _stopRecording : _startRecording,
          child: Icon(_recording ? Icons.stop : Icons.mic, size: 48),
        ),
      ),
    ),
    const SizedBox(height: 8),
    Text(
      _recording
          ? '${l10n.tasmi3Recording} · ${_fmt(_elapsed)}'
          : _recordPath == null
          ? l10n.tasmi3TapToRecord
          : l10n.tasmi3Recorded(_fmt(_elapsed)),
      textAlign: TextAlign.center,
    ),
    if (_recordPath != null) ...[
      const SizedBox(height: 12),
      StreamBuilder<PlayerState>(
        stream: _mine.playerStateStream,
        builder: (context, snap) {
          final playing = snap.data?.playing ?? false;
          return OutlinedButton.icon(
            icon: Icon(playing ? Icons.pause : Icons.play_arrow),
            label: Text(l10n.tasmi3PlayMine),
            onPressed: () async {
              if (playing) {
                await _mine.pause();
              } else {
                if (_mine.processingState == ProcessingState.completed) {
                  await _mine.seek(Duration.zero);
                }
                await _mine.play();
              }
            },
          );
        },
      ),
    ],
    const SizedBox(height: 12),
    SwitchListTile(
      value: _showText,
      title: Text(l10n.tasmi3ShowText),
      onChanged: (v) => setState(() => _showText = v),
    ),
    if (_showText) _passageText(theme, null),
  ];

  List<Widget> _speechBody(AppLocalizations l10n, ThemeData theme) {
    final matched = matchWords(
      _words,
      _heard.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList(),
    );
    final found = matched.where((m) => m).length;
    return [
      Card(
        color: SectionColors.streak.withValues(alpha: 0.12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Text(l10n.tasmi3SpeechWarning),
        ),
      ),
      const SizedBox(height: 12),
      Center(
        child: SizedBox(
          width: 120,
          height: 120,
          child: FilledButton(
            style: FilledButton.styleFrom(
              shape: const CircleBorder(),
              backgroundColor: _listening
                  ? SectionColors.siyam
                  : SectionColors.hifz,
              foregroundColor: Colors.white,
            ),
            onPressed: _toggleSpeech,
            child: Icon(_listening ? Icons.stop : Icons.mic, size: 48),
          ),
        ),
      ),
      const SizedBox(height: 8),
      Text(
        l10n.tasmi3WordsFound(found, _words.length),
        textAlign: TextAlign.center,
        style: theme.textTheme.titleMedium,
      ),
      if (_speechError != null)
        Text(
          l10n.tasmi3SpeechError(_speechError!),
          textAlign: TextAlign.center,
          style: TextStyle(color: theme.colorScheme.error),
        ),
      const SizedBox(height: 12),
      _passageText(theme, matched),
    ];
  }

  /// Texte du passage. Avec [matched] : les mots reconnus en vert ; les
  /// autres restent cachés pendant l'écoute, puis s'affichent en rouge.
  Widget _passageText(ThemeData theme, List<bool>? matched) {
    final style = TextStyle(
      fontFamily: widget.riwaya.fontFamily,
      fontSize: 26 * appSettings.quranScale,
      height: 2,
      color: theme.colorScheme.onSurface,
    );
    final spans = <InlineSpan>[];
    var w = 0;
    for (final i in widget.indexes) {
      final v = widget.text.allVerses[i];
      for (final word in v.text.split(' ')) {
        final m = matched?[w];
        w++;
        final TextStyle s;
        if (m == null) {
          s = style;
        } else if (m) {
          s = style.copyWith(color: StyleColors.accentDark);
        } else if (_speechDone) {
          s = style.copyWith(color: theme.colorScheme.error);
        } else {
          s = style.copyWith(
            color: Colors.transparent,
            backgroundColor: theme.colorScheme.onSurface.withValues(
              alpha: 0.08,
            ),
          );
        }
        spans
          ..add(TextSpan(text: word, style: s))
          ..add(const TextSpan(text: ' '));
      }
      spans.add(TextSpan(text: '${v.endMarker} ', style: style));
    }
    return Text.rich(
      TextSpan(children: spans),
      textAlign: TextAlign.center,
      textDirection: TextDirection.rtl,
    );
  }

  String _fmt(Duration d) =>
      '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
}
