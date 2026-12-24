import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/settings.dart';
import '../app/popup.dart';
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
import '../adhkar/adhkar_store.dart' show adhkarDay;
import '../app/official_hijri.dart';
import '../app/share.dart';
import '../prayer/prayer_settings.dart';
import '../siyam/siyam_store.dart' show hijriOf;
import 'announcement_dialog.dart';
import 'eid_flyer.dart';
import 'eid_watch.dart';
import 'event_announce.dart';
import 'event_texts.dart';
import 'ramadan_flyer.dart';
import 'sacred_months.dart';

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
/// annoncé cette année. Notée vue dès qu'elle s'affiche. Renvoie true si
/// une fenêtre a été montrée (ou l'est déjà).
Future<bool> maybeShowEvent(BuildContext context, {DateTime? now}) async {
  if (_showing) return true;
  final at = now ?? DateTime.now();
  final adj = appSettings.hijriAdjust;
  if (await _maybeShowEid(context, at)) return true;
  if (!context.mounted) return false;
  final event = eventToAnnounce(at, adj, appSettings.seenEvents);
  if (event == null) return _maybeShowCustom(context, at);
  _showing = true;
  try {
    await appSettings.markEventsSeen(seenKeysFor(event, at, adj));
    if (!context.mounted) return true;
    final riwaya = appSettings.riwaya;
    final open = await showDialog<bool>(
      context: context,
      builder: (_) => switch (event) {
        AppEvent.sacredMonths => SacredMonthsDialog(
          today: adhkarDay(at),
          hijriAdjust: adj,
          riwaya: riwaya,
          quran: quranRepository.load(riwaya),
        ),
        AppEvent.ramadan => RamadanDialog(
          today: adhkarDay(at),
          hijriAdjust: adj,
          riwaya: riwaya,
          quran: quranRepository.load(riwaya),
        ),
        _ => EventDialog(
          event: event,
          riwaya: riwaya,
          quran: quranRepository.load(riwaya),
        ),
      },
    );
    if (open == true && context.mounted) {
      await openChallenge(context, event.challenge);
    }
    return true;
  } finally {
    _showing = false;
  }
}

/// Vœux de l'Aïd : une fois, dès le Maghrib de la veille quand l'admin a fixé
/// la date du pays, sinon le jour de la fête.
Future<bool> _maybeShowEid(BuildContext context, DateTime at) async {
  final adj = appSettings.hijriAdjust;
  var eid = eidOn(at, adj);
  var day = DateTime(at.year, at.month, at.day);
  if (eid == null) {
    final country = hijriCountry(prayerSettings.city?.country);
    final n = country == null
        ? null
        : eidNotice(officialHijri.monthsFor(country), prayerSettings, adj, at);
    if (n == null || n.from.isAfter(at)) return false;
    eid = n.eid;
    day = n.day;
  }
  if (appSettings.seenEvents.contains(
    eidSeenKey(eid, hijriOf(day, adj).hYear),
  )) {
    return false;
  }
  await showEid(context, eid, day: day);
  return true;
}

bool _showingEid = false;

/// Ouvre les vœux de [eid] et les note comme vus. [preview] : aperçu pour
/// les testeurs, sans rien noter.
Future<void> showEid(
  BuildContext context,
  Eid eid, {
  DateTime? day,
  bool preview = false,
}) async {
  if (_showingEid) return;
  _showingEid = true;
  _showing = true;
  try {
    final adj = appSettings.hijriAdjust;
    final d = day ?? nextEidDay(eid, DateTime.now(), adj);
    if (!preview) {
      await appSettings.markEventsSeen([
        eidSeenKey(eid, hijriOf(d, adj).hYear),
        // Les dix jours s'achèvent : on ne les annonce plus après la fête.
        if (eid == Eid.adha) eventSeenKey(AppEvent.dhulHijja, d, adj),
      ]);
    }
    if (!context.mounted) return;
    final riwaya = appSettings.riwaya;
    await showDialog<void>(
      context: context,
      builder: (dialog) => EidDialog(
        eid: eid,
        today: d,
        hijriAdjust: adj,
        riwaya: riwaya,
        quran: quranRepository.load(riwaya),
        onShare: () =>
            sendShare(context, eidShareText(AppLocalizations.of(context), eid)),
      ),
    );
  } finally {
    _showingEid = false;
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

Future<bool> _maybeShowCustom(BuildContext context, DateTime at) async {
  final c = customToAnnounce(at, appSettings.seenEvents);
  if (c == null) return false;
  _showing = true;
  try {
    await appSettings.markEventsSeen([customSeenKey(c)]);
    if (!context.mounted) return true;
    final open = await showDialog<bool>(
      context: context,
      builder: (_) => EventDialog(custom: c),
    );
    if (open == true && context.mounted) {
      await openCustomChallenge(context, c);
    }
    return true;
  } finally {
    _showing = false;
  }
}

/// Fenêtre d'annonce d'un événement ou d'un défi de la console : titre,
/// verset lu dans le mushaf de l'app (ou hadith) avec sa référence, court
/// texte, bouton vers le défi et croix pour fermer.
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

  /// Texte du mushaf, pour le verset.
  final Future<QuranText>? quran;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final event = this.event;
    final id = event?.challenge ?? ChallengeId.sacredTasbih;
    final verse = event == null ? null : eventVerse(event, riwaya);
    final title = event == null
        ? CustomChallenge.pick(custom!.title, lang)
        : eventTitle(l10n, event);
    final when = event == null ? title : challengeWhen(l10n, id);
    final hadith = event == null ? null : eventHadith(event);
    return AnnouncementDialog(
      icon: event == null ? Icons.auto_awesome : Icons.nightlight_round,
      color: challengeColors(id).last,
      label: when == title ? null : when,
      title: title,
      frame: verse != null
          ? EventVerseFrame(verse: verse, riwaya: riwaya, quran: quran)
          : hadith != null
          ? EventTextFrame(
              text: hadith,
              fontFamily: dhikrFontFamily,
              source: l10n.eventHadithMuslim,
            )
          : null,
      body: event == null
          ? CustomChallenge.pick(custom!.body, lang)
          : eventBody(l10n, event),
      primary: AnnouncementAction(
        l10n.eventOpenChallenge,
        () => Navigator.of(context).pop(true),
        icon: Icons.auto_awesome,
      ),
      onClose: () => Navigator.of(context).pop(false),
    );
  }
}

/// Fond doré très clair d'un verset ou d'un hadith.
BoxDecoration eventFrameDecoration(BuildContext context) => BoxDecoration(
  color: ImtidadColors.gold.withValues(alpha: 0.09),
  borderRadius: BorderRadius.circular(18),
);

/// Cadre doré du verset, lu dans le mushaf de la riwaya choisie, avec sa
/// référence.
class EventVerseFrame extends StatelessWidget {
  const EventVerseFrame({
    super.key,
    required this.verse,
    required this.riwaya,
    required this.quran,
    this.compact = false,
    this.fontSize,
  });

  final EventVerse verse;
  final Riwaya riwaya;
  final Future<QuranText>? quran;

  /// Petit rappel sans cadre, en bas d'une fenêtre.
  final bool compact;

  /// Taille du texte, si autre que celle par défaut.
  final double? fontSize;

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
        return EventTextFrame(
          text: [for (final v in verses) '${v.text}${v.endMarker}'].join(' '),
          fontFamily: riwaya.fontFamily,
          // Sans la marque LRM de suraName, utile seulement dans une phrase
          // française.
          source: '${suraName(verse.sura).replaceAll('\u200E', '')} · $ref',
          fontSize: fontSize ?? (compact ? 20 : 23),
          framed: !compact,
        );
      },
    );
  }
}

/// Cadre doré d'un texte (verset ou hadith) avec sa source dessous.
class EventTextFrame extends StatelessWidget {
  const EventTextFrame({
    super.key,
    required this.text,
    required this.fontFamily,
    required this.source,
    this.fontSize = 23,
    this.framed = true,
  });

  final String text;
  final String fontFamily;
  final String source;
  final double fontSize;

  /// Cadre doré autour du texte.
  final bool framed;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
      decoration: framed ? eventFrameDecoration(context) : null,
      child: Column(
        children: [
          Text(
            text,
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            style: TextStyle(
              fontFamily: fontFamily,
              fontSize: fontSize,
              height: 1.8,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            source,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: popupGold(Theme.of(context).brightness),
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}
