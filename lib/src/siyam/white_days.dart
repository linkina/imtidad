import 'package:hijri/hijri_calendar.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../adhkar/adhkar_data.dart' show dhikrFontFamily;
import '../adhkar/adhkar_store.dart' show adhkarDay;
import '../app/hijri_date.dart';
import '../app/settings.dart';
import '../challenges/challenge_control.dart';
import '../events/event_dialog.dart';
import '../events/event_texts.dart' show EventVerse;
import '../events/event_flyer.dart';
import '../events/event_flyer_art.dart';
import '../events/event_tones.dart';
import '../quran/kfgqpc_document.dart';
import '../quran/quran_repository.dart';
import 'siyam_store.dart';

/// Jour du mois hégirien (12 à 15) où la fenêtre des jours blancs
/// s'affiche, ou null. Le 12 annonce les jours blancs du lendemain ; ni en
/// Ramadan (on jeûne tout le mois) ni en Dhou al-Hijja (le 13 est un jour
/// de Tachriq, où l'on ne jeûne pas).
int? whiteDaysPopupDay(HijriCalendar h) {
  if (h.hMonth == 9 || h.hMonth == 12) return null;
  if (h.hDay < 12 || h.hDay > 15) return null;
  return h.hDay;
}

/// Dates grégoriennes des 13, 14 et 15 du mois hégirien de [today], qui
/// est le [hDay] de ce mois.
List<DateTime> whiteDaysDates(DateTime today, int hDay) => [
  for (final d in const [13, 14, 15])
    DateTime(today.year, today.month, today.day + d - hDay),
];

/// Jour (aaaa-mm-jj) où la fenêtre doit s'afficher à [now], ou null : hors
/// des jours 12 à 15, désactivée dans les réglages, ou déjà vue ce jour.
String? whiteDaysPopupKey(
  DateTime now,
  int hijriAdjust, {
  required bool enabled,
  required String? shownDay,
}) {
  if (!enabled) return null;
  final day = adhkarDay(now);
  if (whiteDaysPopupDay(hijriOf(day, hijriAdjust)) == null) return null;
  final key = SiyamStore.dayKey(day);
  return key == shownDay ? null : key;
}

/// Hadith d'Abou Dharr, Jami' at-Tirmidhi 761 (hasan), copié depuis
/// https://sunnah.com/tirmidhi:761 le 19 déc. 2026 : seules les paroles du
/// Prophète ﷺ, sans la chaîne. À valider par la propriétaire du projet
/// avant publication.
const whiteDaysHadith =
    'يَا أَبَا ذَرٍّ إِذَا صُمْتَ مِنَ الشَّهْرِ ثَلاَثَةَ أَيَّامٍ فَصُمْ ثَلاَثَ عَشْرَةَ وَأَرْبَعَ عَشْرَةَ وَخَمْسَ عَشْرَةَ';

/// Adh-Dhariyat 55 (même numéro dans les deux riwayat), lu dans le mushaf.
const whiteDaysVerse = EventVerse(51, 55, 55);

enum WhiteDaysAction { fasted, openSiyam }

bool _showing = false;

/// Montre la fenêtre des jours blancs à la première ouverture du jour, du
/// 12 au 15 du mois hégirien. [openSiyam] ouvre l'onglet Siyam. Renvoie
/// true si elle a été montrée (ou l'est déjà).
Future<bool> maybeShowWhiteDays(
  BuildContext context, {
  required VoidCallback openSiyam,
  DateTime? now,
}) async {
  if (_showing) return true;
  final at = now ?? DateTime.now();
  final key = whiteDaysPopupKey(
    at,
    appSettings.hijriAdjust,
    enabled:
        appSettings.whiteDaysPopup &&
        challengeControl.allows(ChallengeControl.whiteDaysId, at),
    shownDay: appSettings.whiteDaysShownDay,
  );
  if (key == null) return false;
  _showing = true;
  try {
    await appSettings.markWhiteDaysShown(key);
    if (!context.mounted) return true;
    await showWhiteDaysDialog(context, openSiyam: openSiyam, now: at);
    return true;
  } finally {
    _showing = false;
  }
}

/// Ouvre la fenêtre pour le jour de [now] (ou, pour l'aperçu des testeurs,
/// pour le jour [previewDay] du mois en cours).
Future<void> showWhiteDaysDialog(
  BuildContext context, {
  required VoidCallback openSiyam,
  DateTime? now,
  int? previewDay,
}) async {
  final adj = appSettings.hijriAdjust;
  var today = adhkarDay(now ?? DateTime.now());
  var h = hijriOf(today, adj);
  if (previewDay != null) {
    today = DateTime(today.year, today.month, today.day + previewDay - h.hDay);
    h = hijriOf(today, adj);
  }
  final riwaya = appSettings.riwaya;
  final action = await showDialog<WhiteDaysAction>(
    context: context,
    builder: (_) => ListenableBuilder(
      listenable: siyamStore,
      builder: (context, _) => WhiteDaysDialog(
        today: today,
        hijri: h,
        fasted: [
          for (final d in whiteDaysDates(today, h.hDay)) siyamStore.fasted(d),
        ],
        riwaya: riwaya,
        quran: quranRepository.load(riwaya),
        // L'aperçu ne note rien dans Siyam.
        canRecord: previewDay == null,
      ),
    ),
  );
  switch (action) {
    case WhiteDaysAction.fasted:
      await siyamStore.markFast(today, FastKind.bid);
    case WhiteDaysAction.openSiyam:
      openSiyam();
    case null:
      break;
  }
}

/// Fenêtre des jours blancs, livre ouvert et lanterne dans l'arche,
/// les trois dates (hégirienne et grégorienne), le hadith, le verset lu
/// dans le mushaf et les boutons.
class WhiteDaysDialog extends StatelessWidget {
  const WhiteDaysDialog({
    super.key,
    required this.today,
    required this.hijri,
    required this.fasted,
    this.riwaya = Riwaya.hafs,
    this.quran,
    this.canRecord = true,
  });

  final DateTime today;
  final HijriCalendar hijri;

  /// Jeûne déjà noté les 13, 14 et 15.
  final List<bool> fasted;
  final Riwaya riwaya;
  final Future<QuranText>? quran;
  final bool canRecord;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final day = hijri.hDay;
    final title = switch (day) {
      13 => l10n.whiteDaysTitle1,
      14 => l10n.whiteDaysTitle2,
      15 => l10n.whiteDaysTitle3,
      _ => l10n.whiteDaysTitleEve,
    };
    final month = hijriMonthName(hijri.hMonth, lang);
    final dates = whiteDaysDates(today, day);
    final isWhiteDay = day >= 13;
    final fastedToday = isWhiteDay && fasted[day - 13];
    return EventFlyer(
      scene: EventScene.book,
      tone: EventTone.lilac,
      label: '${l10n.whiteDaysLabel} · $month ${hijri.hYear}',
      title: title,
      rows: [
        for (var i = 0; i < 3; i++)
          EventFlyerRow(
            badge: '${13 + i}',
            title: DateFormat.EEEE(lang).format(dates[i]),
            subtitle:
                '${13 + i} $month · '
                '${latinDigits(DateFormat.MMMMd(lang).format(dates[i]))}',
            current: day == 13 + i,
            done: fasted[i],
          ),
      ],
      frame: EventTextFrame(
        text: whiteDaysHadith,
        fontFamily: dhikrFontFamily,
        source: l10n.whiteDaysHadithSource,
        fontSize: 22,
        framed: false,
      ),
      body: isWhiteDay ? l10n.whiteDaysBodyDay : l10n.whiteDaysBodyEve,
      primary: isWhiteDay && canRecord
          ? EventFlyerAction(
              fastedToday ? l10n.whiteDaysFastedDone : l10n.whiteDaysFasted,
              fastedToday
                  ? null
                  : () => Navigator.of(context).pop(WhiteDaysAction.fasted),
              icon: fastedToday ? Icons.check_circle : Icons.nightlight_round,
            )
          : null,
      secondary: EventFlyerAction(
        l10n.whiteDaysOpenSiyam,
        () => Navigator.of(context).pop(WhiteDaysAction.openSiyam),
      ),
      footer: _VerseLine(riwaya: riwaya, quran: quran),
    );
  }
}

/// Rappel discret en bas : « وذكّر فإن الذكرى تنفع المؤمنين », lu dans le
/// mushaf de la riwaya choisie, avec sa référence.
class _VerseLine extends StatelessWidget {
  const _VerseLine({required this.riwaya, required this.quran});

  final Riwaya riwaya;
  final Future<QuranText>? quran;

  @override
  Widget build(BuildContext context) => EventVerseFrame(
    verse: whiteDaysVerse,
    riwaya: riwaya,
    quran: quran,
    compact: true,
  );
}
