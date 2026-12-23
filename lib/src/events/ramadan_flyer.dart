import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/hijri_date.dart';
import '../quran/kfgqpc_document.dart';
import '../quran/quran_repository.dart';
import '../siyam/siyam_store.dart' show hijriOf;
import 'event_announce.dart';
import 'event_dialog.dart';
import 'event_texts.dart';
import 'night_flyer.dart';
import 'sacred_months.dart' show hijriMonthStart;

/// Dates du Ramadan en cours à [today] : premier jour, début des dix
/// dernières nuits (veille du 21) et dernier jour estimé (29 ou 30 selon
/// le calendrier de l'app).
({DateTime start, DateTime lastTen, DateTime end}) ramadanDates(
  DateTime today,
  int hijriAdjust,
) {
  final start = hijriMonthStart(today, hijriAdjust);
  DateTime day(int n) => DateTime(start.year, start.month, start.day + n);
  final end = hijriOf(day(29), hijriAdjust).hDay == 1 ? day(28) : day(29);
  return (start: start, lastTen: day(20), end: end);
}

/// Annonce de Ramadan, façon flyer de nuit : lanternes et croissant,
/// « Ramadan moubarak », les dates clés du mois, le verset du jeûne lu dans
/// le mushaf et le bouton vers le défi.
class RamadanDialog extends StatelessWidget {
  const RamadanDialog({
    super.key,
    required this.today,
    this.hijriAdjust = 0,
    this.riwaya = Riwaya.hafs,
    this.quran,
  });

  final DateTime today;
  final int hijriAdjust;
  final Riwaya riwaya;
  final Future<QuranText>? quran;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    String num(int n) => lang == 'ar' ? arabicDigits(n) : '$n';
    String greg(DateTime d) =>
        latinDigits(DateFormat.MMMMEEEEd(lang).format(d));
    final h = hijriOf(today, hijriAdjust);
    final month = hijriMonthName(9, lang);
    final dates = ramadanDates(today, hijriAdjust);
    final endDay = hijriOf(dates.end, hijriAdjust).hDay;
    final style = NightFlyerStyle.indigo;
    NightFlyerRow row(int hDay, String title, DateTime d, bool current) =>
        NightFlyerRow(
          badge: num(hDay),
          title: title,
          subtitle: '${num(hDay)} $month · ${greg(d)}',
          current: current,
        );
    return NightFlyer(
      style: style,
      label: '$month ${num(h.hYear)}',
      title: l10n.ramadanMubarak,
      rows: [
        row(1, l10n.ramadanRowStart, dates.start, h.hDay < 21),
        row(21, l10n.ramadanRowLastTen, dates.lastTen, h.hDay >= 21),
        row(endDay, l10n.ramadanRowEnd, dates.end, false),
      ],
      frame: EventVerseFrame(
        verse: eventVerse(AppEvent.ramadan, riwaya)!,
        riwaya: riwaya,
        quran: quran,
        fontSize: 21,
        accent: style.accent,
      ),
      body: eventBody(l10n, AppEvent.ramadan),
      primary: NightFlyerAction(
        l10n.eventOpenChallenge,
        () => Navigator.of(context).pop(true),
        icon: Icons.auto_awesome,
      ),
    );
  }
}
