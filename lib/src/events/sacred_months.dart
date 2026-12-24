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
import 'event_flyer.dart';
import 'event_flyer_art.dart';
import 'event_tones.dart';

/// Un mois hégirien et ses dates grégoriennes (premier et dernier jour).
typedef HijriMonthSpan = ({int month, int year, DateTime start, DateTime end});

DateTime _addDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

/// Premier jour grégorien du mois hégirien de [day].
DateTime hijriMonthStart(DateTime day, int hijriAdjust) {
  var d = DateTime(day.year, day.month, day.day);
  for (var i = 0; i < 31 && hijriOf(d, hijriAdjust).hDay != 1; i++) {
    d = _addDays(d, -1);
  }
  return d;
}

/// Mois de la période sacrée en cours à [today] : Rajab seul, ou
/// Dhou al-Qi'da, Dhou al-Hijja et Mouharram ; vide hors des mois sacrés.
List<HijriMonthSpan> sacredPeriodMonths(DateTime today, int hijriAdjust) {
  final month = hijriOf(today, hijriAdjust).hMonth;
  final back = switch (month) {
    7 || 11 => 0,
    12 => 1,
    1 => 2,
    _ => -1,
  };
  if (back < 0) return const [];
  var start = hijriMonthStart(today, hijriAdjust);
  for (var i = 0; i < back; i++) {
    start = hijriMonthStart(_addDays(start, -1), hijriAdjust);
  }
  final spans = <HijriMonthSpan>[];
  for (var i = 0; i < (month == 7 ? 1 : 3); i++) {
    final h = hijriOf(start, hijriAdjust);
    // Le mois a 29 jours si le 30e jour est déjà le 1er du suivant.
    final next = hijriOf(_addDays(start, 29), hijriAdjust).hDay == 1
        ? _addDays(start, 29)
        : _addDays(start, 30);
    spans.add((
      month: h.hMonth,
      year: h.hYear,
      start: start,
      end: _addDays(next, -1),
    ));
    start = next;
  }
  return spans;
}

/// Annonce des mois sacrés, palmier et croissant dans l'arche, les mois de
/// la période avec leurs dates, At-Tawba 36 lu dans le mushaf et le
/// bouton vers le défi du tasbih.
class SacredMonthsDialog extends StatelessWidget {
  const SacredMonthsDialog({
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
    String greg(DateTime d) => latinDigits(DateFormat.MMMd(lang).format(d));
    final h = hijriOf(today, hijriAdjust);
    final months = sacredPeriodMonths(today, hijriAdjust);
    return EventFlyer(
      scene: EventScene.palms,
      tone: EventTone.green,
      labelIcon: Icons.nightlight_outlined,
      label: l10n.challengeSacredTasbih,
      title: eventTitle(l10n, AppEvent.sacredMonths),
      rows: [
        for (final m in months)
          EventFlyerRow(
            icon: Icons.star_rounded,
            title: '${hijriMonthName(m.month, lang)} ${m.year}',
            subtitle: '${greg(m.start)} – ${greg(m.end)}',
            current: m.month == h.hMonth,
          ),
      ],
      frame: EventVerseFrame(
        verse: eventVerse(AppEvent.sacredMonths, riwaya)!,
        riwaya: riwaya,
        quran: quran,
        fontSize: 21,
      ),
      body: eventBody(l10n, AppEvent.sacredMonths),
      primary: EventFlyerAction(
        l10n.eventOpenChallenge,
        () => Navigator.of(context).pop(true),
        icon: Icons.auto_awesome,
      ),
    );
  }
}
