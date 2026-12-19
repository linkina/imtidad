import 'dart:math' as math;

import 'package:hijri/hijri_calendar.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../adhkar/adhkar_data.dart' show dhikrFontFamily;
import '../adhkar/adhkar_store.dart' show adhkarDay;
import '../app/hijri_date.dart';
import '../app/settings.dart';
import '../app/theme.dart';
import '../events/event_dialog.dart';
import '../events/event_texts.dart' show EventVerse;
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
/// 12 au 15 du mois hégirien. [openSiyam] ouvre l'onglet Siyam.
Future<void> maybeShowWhiteDays(
  BuildContext context, {
  required VoidCallback openSiyam,
  DateTime? now,
}) async {
  if (_showing) return;
  final at = now ?? DateTime.now();
  final key = whiteDaysPopupKey(
    at,
    appSettings.hijriAdjust,
    enabled: appSettings.whiteDaysPopup,
    shownDay: appSettings.whiteDaysShownDay,
  );
  if (key == null) return;
  _showing = true;
  try {
    await appSettings.markWhiteDaysShown(key);
    if (!context.mounted) return;
    await showWhiteDaysDialog(context, openSiyam: openSiyam, now: at);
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

/// Fenêtre des jours blancs, façon flyer de nuit : pleine lune en fond,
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

  static const _ink = Colors.white;
  static const _gold = ImtidadColors.lightGold;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final day = hijri.hDay;
    final title = switch (day) {
      13 => l10n.whiteDaysTitle1,
      14 => l10n.whiteDaysTitle2,
      15 => l10n.whiteDaysTitle3,
      _ => l10n.whiteDaysTitleEve,
    };
    final month = hijriMonthName(hijri.hMonth, lang);
    final year = lang == 'ar' ? arabicDigits(hijri.hYear) : '${hijri.hYear}';
    final dates = whiteDaysDates(today, day);
    final isWhiteDay = day >= 13;
    final fastedToday = isWhiteDay && fasted[day - 13];
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(vertical: 24),
      child: SizedBox(
        width: double.infinity,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: _gold.withValues(alpha: 0.6), width: 1.5),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF233A66), Color(0xFF15254A), Color(0xFF0B1328)],
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(27),
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(painter: FullMoonPainter(rtl: rtl)),
                ),
                SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(22, 16, 22, 22),
                  child: Column(
                    children: [
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: IconButton(
                          tooltip: MaterialLocalizations.of(context)
                              .closeButtonTooltip,
                          icon: const Icon(Icons.close, color: _ink),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ),
                      Text(
                        '${l10n.whiteDaysLabel} · $month $year',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: _gold,
                          fontSize: 13,
                          letterSpacing: 1.2,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: _ink,
                          fontSize: 27,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 18),
                      for (var i = 0; i < 3; i++)
                        _DateRow(
                          hDay: 13 + i,
                          date: dates[i],
                          month: month,
                          lang: lang,
                          isToday: day == 13 + i,
                          fasted: fasted[i],
                        ),
                      const SizedBox(height: 14),
                      EventTextFrame(
                        text: whiteDaysHadith,
                        fontFamily: dhikrFontFamily,
                        source: l10n.whiteDaysHadithSource,
                        fontSize: 22,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        isWhiteDay
                            ? l10n.whiteDaysBodyDay
                            : l10n.whiteDaysBodyEve,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: _ink.withValues(alpha: 0.88),
                          fontSize: 16,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 20),
                      if (isWhiteDay && canRecord)
                        SizedBox(
                          width: double.infinity,
                          height: 52,
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: ImtidadColors.deepGold,
                              foregroundColor: Colors.white,
                              disabledBackgroundColor: Colors.white.withValues(
                                alpha: 0.12,
                              ),
                              disabledForegroundColor: _gold,
                              textStyle: TextStyle(
                                fontFamily: Theme.of(context)
                                    .textTheme
                                    .labelLarge
                                    ?.fontFamily,
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            icon: Icon(
                              fastedToday
                                  ? Icons.check_circle
                                  : Icons.nightlight_round,
                            ),
                            label: Text(
                              fastedToday
                                  ? l10n.whiteDaysFastedDone
                                  : l10n.whiteDaysFasted,
                            ),
                            onPressed: fastedToday
                                ? null
                                : () =>
                                      Navigator.of(context)
                                          .pop(WhiteDaysAction.fasted),
                          ),
                        ),
                      const SizedBox(height: 6),
                      TextButton(
                        style: TextButton.styleFrom(foregroundColor: _gold),
                        onPressed: () =>
                            Navigator.of(context)
                                .pop(WhiteDaysAction.openSiyam),
                        child: Text(l10n.whiteDaysOpenSiyam),
                      ),
                      const SizedBox(height: 8),
                      _VerseLine(riwaya: riwaya, quran: quran),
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

/// Une des trois dates : rond avec le jour hégirien (doré pour
/// aujourd'hui), jour de la semaine et date grégorienne, coche si jeûné.
class _DateRow extends StatelessWidget {
  const _DateRow({
    required this.hDay,
    required this.date,
    required this.month,
    required this.lang,
    required this.isToday,
    required this.fasted,
  });

  final int hDay;
  final DateTime date;
  final String month;
  final String lang;
  final bool isToday;
  final bool fasted;

  @override
  Widget build(BuildContext context) {
    const gold = WhiteDaysDialog._gold;
    final hijriText = lang == 'ar'
        ? '${arabicDigits(hDay)} $month'
        : '$hDay $month';
    final weekday = DateFormat.EEEE(lang).format(date);
    final greg = latinDigits(DateFormat.MMMMd(lang).format(date));
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isToday
            ? gold.withValues(alpha: 0.16)
            : Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isToday ? gold : Colors.white.withValues(alpha: 0.14),
          width: isToday ? 1.4 : 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isToday ? gold : Colors.white.withValues(alpha: 0.85),
              boxShadow: [
                BoxShadow(
                  color: Colors.white.withValues(alpha: isToday ? 0.35 : 0.15),
                  blurRadius: 12,
                ),
              ],
            ),
            child: Text(
              lang == 'ar' ? arabicDigits(hDay) : '$hDay',
              style: const TextStyle(
                color: Color(0xFF15254A),
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  weekday,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  '$hijriText · $greg',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.75),
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          if (fasted) const Icon(Icons.check_circle, color: gold, size: 22),
        ],
      ),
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

/// Pleine lune lumineuse et petites étoiles, en haut côté début de ligne.
class FullMoonPainter extends CustomPainter {
  const FullMoonPainter({this.rtl = false});

  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width * 0.11;
    // Côté début de ligne, à l'opposé de la croix.
    final c = Offset(rtl ? size.width - r * 1.25 : r * 1.25, r * 1.25);
    // Halo.
    for (final (k, a) in const [(2.6, 0.04), (1.9, 0.06), (1.4, 0.09)]) {
      canvas.drawCircle(
        c,
        r * k,
        Paint()..color = const Color(0xFFFFF4D6).withValues(alpha: a),
      );
    }
    // Disque de la lune, éclairé un peu de biais.
    final rect = Rect.fromCircle(center: c, radius: r);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.3, -0.3),
          colors: [
            const Color(0xFFFFF8E7).withValues(alpha: 0.55),
            const Color(0xFFE9D9A6).withValues(alpha: 0.30),
          ],
        ).createShader(rect),
    );
    // Quelques « mers » à peine visibles.
    final sea = Paint()..color = Colors.white.withValues(alpha: 0.08);
    canvas.drawCircle(c + Offset(-r * 0.3, -r * 0.2), r * 0.22, sea);
    canvas.drawCircle(c + Offset(r * 0.25, r * 0.3), r * 0.16, sea);
    canvas.drawCircle(c + Offset(r * 0.35, -r * 0.35), r * 0.1, sea);
    // Étoiles, toujours aux mêmes places.
    final rnd = math.Random(13);
    final star = Paint()..color = Colors.white;
    for (var i = 0; i < 28; i++) {
      final p = Offset(
        rnd.nextDouble() * size.width,
        rnd.nextDouble() * size.height * 0.55,
      );
      if ((p - c).distance < r * 2.2) continue;
      canvas.drawCircle(
        p,
        0.6 + rnd.nextDouble() * 1.2,
        star
          ..color = Colors.white.withValues(
            alpha: 0.2 + rnd.nextDouble() * 0.4,
          ),
      );
    }
  }

  @override
  bool shouldRepaint(FullMoonPainter old) => old.rtl != rtl;
}
