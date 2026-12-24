import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/settings.dart';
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
import 'eid_flyer.dart';
import 'eid_watch.dart';
import 'event_announce.dart';
import 'event_flyer.dart';
import 'event_flyer_art.dart';
import 'event_tones.dart';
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

/// Annonce d'un événement ou d'un défi de la console : dessin, titre, verset
/// lu dans le mushaf de l'app avec sa référence (ou hadith), court texte et
/// bouton vers le défi.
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
    final body = event == null
        ? CustomChallenge.pick(custom!.body, lang)
        : eventBody(l10n, event);
    final hadith = event == null ? null : eventHadith(event);
    final (scene, tone) = switch (event) {
      AppEvent.lastTen => (EventScene.nightLanterns, EventTone.violet),
      AppEvent.arafa => (EventScene.mountain, EventTone.sky),
      AppEvent.dhulHijja => (EventScene.kaaba, EventTone.sand),
      AppEvent.shawwal => (EventScene.hangingStars, EventTone.lilac),
      AppEvent.ashura => (EventScene.sea, EventTone.aqua),
      AppEvent.ramadan => (EventScene.lanterns, EventTone.sand),
      AppEvent.sacredMonths => (EventScene.palms, EventTone.green),
      null => (EventScene.hangingStars, EventTone.teal),
    };
    return EventFlyer(
      scene: scene,
      tone: tone,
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
      body: body,
      primary: EventFlyerAction(
        l10n.eventOpenChallenge,
        () => Navigator.of(context).pop(true),
        icon: Icons.auto_awesome,
      ),
    );
  }
}

/// Cadre du verset, lu dans le mushaf de la riwaya choisie, avec sa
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
        final arabic = Localizations.localeOf(context).languageCode == 'ar';
        final ref = verse.from != verse.to
            ? '${verse.from}-${verse.to}'
            : arabic
            ? AppLocalizations.of(context).wirdVerseN(verse.from)
            : '${verse.from}';
        return EventTextFrame(
          text: [for (final v in verses) '${v.text}${v.endMarker}'].join(' '),
          fontFamily: riwaya.fontFamily,
          // Sans la marque LRM de suraName, utile seulement dans une phrase
          // française.
          source: '${suraName(verse.sura).replaceAll('\u200E', '')} · $ref',
          fontSize: fontSize ?? (compact ? 20 : 26),
          framed: !compact,
        );
      },
    );
  }
}

/// Cadre d'un texte (verset ou hadith) avec sa source dessous.
class EventTextFrame extends StatelessWidget {
  const EventTextFrame({
    super.key,
    required this.text,
    required this.fontFamily,
    required this.source,
    this.fontSize = 26,
    this.framed = true,
  });

  final String text;
  final String fontFamily;
  final String source;
  final double fontSize;

  /// Cadre autour du texte.
  final bool framed;

  @override
  Widget build(BuildContext context) {
    final c = EventFlyerColors.of(context);
    // Le numéro de verset du mushaf en or ; le texte reste tel quel.
    final spans = <InlineSpan>[];
    text.splitMapJoin(
      RegExp('[\u0660-\u0669]+'),
      onMatch: (m) {
        spans.add(
          TextSpan(
            text: m[0],
            style: TextStyle(color: c.pillInk),
          ),
        );
        return '';
      },
      onNonMatch: (t) {
        spans.add(TextSpan(text: t));
        return '';
      },
    );
    final content = Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      child: Column(
        children: [
          Text.rich(
            TextSpan(children: spans),
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            style: TextStyle(
              fontFamily: fontFamily,
              fontSize: fontSize,
              height: 1.8,
              color: c.panelInk,
            ),
          ),
          const SizedBox(height: 8),
          FlyerPill(source),
        ],
      ),
    );
    return framed ? FlyerPanel(child: content) : content;
  }
}
