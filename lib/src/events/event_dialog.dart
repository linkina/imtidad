import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/settings.dart';
import '../app/theme.dart';
import '../challenges/challenge_art.dart';
import '../challenges/challenge_control.dart';
import '../challenges/challenges.dart' show ChallengeId;
import '../challenges/challenges_screen.dart'
    show challengeWhen, openChallenge, openCustomChallenge;
import '../quran/kfgqpc_document.dart';
import '../quran/quran_repository.dart';
import '../quran/sura_names.dart';
import '../adhkar/adhkar_data.dart' show dhikrFontFamily;
import 'event_announce.dart';
import 'event_texts.dart';

String eventTitle(AppLocalizations l10n, AppEvent e) => switch (e) {
  AppEvent.ramadan => l10n.eventRamadanTitle,
  AppEvent.lastTen => l10n.eventLastTenTitle,
  AppEvent.dhulHijja => l10n.eventDhulHijjaTitle,
  AppEvent.arafa => l10n.eventArafaTitle,
  AppEvent.shawwal => l10n.eventShawwalTitle,
  AppEvent.ashura => l10n.eventAshuraTitle,
  AppEvent.sacredMonths => l10n.eventSacredTitle,
};

String eventBody(AppLocalizations l10n, AppEvent e) => switch (e) {
  AppEvent.ramadan => l10n.eventRamadanBody,
  AppEvent.lastTen => l10n.eventLastTenBody,
  AppEvent.dhulHijja => l10n.eventDhulHijjaBody,
  AppEvent.arafa => l10n.eventArafaBody,
  AppEvent.shawwal => l10n.eventShawwalBody,
  AppEvent.ashura => l10n.eventAshuraBody,
  AppEvent.sacredMonths => l10n.eventSacredBody,
};

bool _showing = false;

/// Montre la fenêtre de l'événement en cours s'il n'a pas encore été
/// annoncé cette année. Notée vue dès qu'elle s'affiche.
Future<void> maybeShowEvent(BuildContext context, {DateTime? now}) async {
  if (_showing) return;
  final at = now ?? DateTime.now();
  final adj = appSettings.hijriAdjust;
  final event = eventToAnnounce(at, adj, appSettings.seenEvents);
  if (event == null) {
    await _maybeShowCustom(context, at);
    return;
  }
  _showing = true;
  try {
    await appSettings.markEventsSeen(seenKeysFor(event, at, adj));
    if (!context.mounted) return;
    final riwaya = appSettings.riwaya;
    final open = await showDialog<bool>(
      context: context,
      builder: (_) => EventDialog(
        event: event,
        riwaya: riwaya,
        quran: quranRepository.load(riwaya),
      ),
    );
    if (open == true && context.mounted) {
      await openChallenge(context, event.challenge);
    }
  } finally {
    _showing = false;
  }
}

/// Défi de la console à annoncer à [now] : ouvert, avec fenêtre, pas encore
/// vu.
CustomChallenge? customToAnnounce(DateTime now, Set<String> seen) {
  for (final c in challengeControl.openCustom(now)) {
    if (c.popup && !seen.contains(customSeenKey(c))) return c;
  }
  return null;
}

Future<void> _maybeShowCustom(BuildContext context, DateTime at) async {
  final c = customToAnnounce(at, appSettings.seenEvents);
  if (c == null) return;
  _showing = true;
  try {
    await appSettings.markEventsSeen([customSeenKey(c)]);
    if (!context.mounted) return;
    final open = await showDialog<bool>(
      context: context,
      builder: (_) => EventDialog(custom: c),
    );
    if (open == true && context.mounted) {
      await openCustomChallenge(context, c);
    }
  } finally {
    _showing = false;
  }
}

/// Fenêtre d'annonce façon flyer, sur toute la largeur : illustration du
/// défi en fond, titre, verset lu dans le mushaf de l'app avec sa
/// référence, court texte, bouton vers le défi et croix pour fermer.
class EventDialog extends StatelessWidget {
  const EventDialog({
    super.key,
    this.event,
    this.custom,
    this.riwaya = Riwaya.hafs,
    this.quran,
  }) : assert(event != null || custom != null);

  /// Événement de l'app, ou défi de la console ([custom]).
  final AppEvent? event;
  final CustomChallenge? custom;
  final Riwaya riwaya;

  /// Texte du mushaf, pour le verset du flyer.
  final Future<QuranText>? quran;

  static const _ink = Colors.white;
  static const _gold = ImtidadColors.lightGold;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final event = this.event;
    final id = event?.challenge ?? ChallengeId.sacredTasbih;
    final colors = challengeColors(id);
    final verse = event == null ? null : eventVerse(event, riwaya);
    final title = event == null
        ? CustomChallenge.pick(custom!.title, lang)
        : eventTitle(l10n, event);
    final when = event == null ? title : challengeWhen(l10n, id);
    final body = event == null
        ? CustomChallenge.pick(custom!.body, lang)
        : eventBody(l10n, event);
    final hadith = event == null ? null : eventHadith(event);
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(vertical: 24),
      child: SizedBox(
        width: double.infinity,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: _gold.withValues(alpha: 0.6), width: 1.5),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [colors.first, colors.last, Colors.black87],
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(27),
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: ChallengeArtPainter(
                      event == null ? ChallengeArt.moon : challengeArt(id),
                      rtl: Directionality.of(context) == TextDirection.rtl,
                    ),
                  ),
                ),
                SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                  child: Column(
                    children: [
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: IconButton(
                          tooltip: MaterialLocalizations.of(context)
                              .closeButtonTooltip,
                          icon: const Icon(Icons.close, color: _ink),
                          onPressed: () => Navigator.of(context).pop(false),
                        ),
                      ),
                      if (when != title) ...[
                        Text(
                          when,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: _gold,
                            fontSize: 13,
                            letterSpacing: 1.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: _ink,
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (verse != null) ...[
                        const SizedBox(height: 20),
                        _VerseFrame(verse: verse, riwaya: riwaya, quran: quran),
                      ] else if (hadith != null) ...[
                        const SizedBox(height: 20),
                        _TextFrame(
                          text: hadith,
                          fontFamily: dhikrFontFamily,
                          source: l10n.eventHadithMuslim,
                        ),
                      ],
                      if (body.isNotEmpty) const SizedBox(height: 20),
                      Text(
                        body,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: _ink.withValues(alpha: 0.88),
                          fontSize: 16,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: ImtidadColors.deepGold,
                            foregroundColor: Colors.white,
                            textStyle: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: () => Navigator.of(context).pop(true),
                          child: Text(l10n.eventOpenChallenge),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Cadre doré du verset, lu dans le mushaf de la riwaya choisie, avec sa
/// référence.
class _VerseFrame extends StatelessWidget {
  const _VerseFrame({
    required this.verse,
    required this.riwaya,
    required this.quran,
  });

  final EventVerse verse;
  final Riwaya riwaya;
  final Future<QuranText>? quran;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<QuranText>(
      future: quran,
      builder: (context, snap) {
        final text = snap.data;
        if (text == null) return const SizedBox.shrink();
        final verses = [
          for (final v in text.suras[verse.sura - 1].verses)
            if (v.number >= verse.from && v.number <= verse.to) v,
        ];
        if (verses.isEmpty) return const SizedBox.shrink();
        final ref = verse.from == verse.to
            ? '${verse.from}'
            : '${verse.from}-${verse.to}';
        return _TextFrame(
          text: [for (final v in verses) '${v.text}${v.endMarker}'].join(' '),
          fontFamily: riwaya.fontFamily,
          // Sans la marque LRM de suraName, utile seulement dans une phrase
          // française.
          source: '${suraName(verse.sura).replaceAll('\u200E', '')} · $ref',
        );
      },
    );
  }
}

/// Cadre doré d'un texte (verset ou hadith) avec sa source dessous.
class _TextFrame extends StatelessWidget {
  const _TextFrame({
    required this.text,
    required this.fontFamily,
    required this.source,
  });

  final String text;
  final String fontFamily;
  final String source;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: EventDialog._gold, width: 1.2),
      ),
      child: Column(
        children: [
          Text(
            text,
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            style: TextStyle(
              fontFamily: fontFamily,
              fontSize: 26,
              height: 1.8,
              color: EventDialog._ink,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            source,
            textAlign: TextAlign.center,
            style: const TextStyle(color: EventDialog._gold, fontSize: 14),
          ),
        ],
      ),
    );
  }
}
