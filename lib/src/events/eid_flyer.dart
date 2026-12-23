import 'dart:math' as math;

import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../adhkar/adhkar_data.dart' show dhikrFontFamily;
import '../app/hijri_date.dart';
import '../app/share.dart';
import '../quran/kfgqpc_document.dart';
import '../quran/quran_repository.dart';
import '../quran/sura_names.dart';
import '../siyam/siyam_store.dart' show hijriOf;
import 'event_dialog.dart' show EventTextFrame;
import 'event_texts.dart' show EventVerse;
import 'night_flyer.dart';

/// Les deux fêtes : 1 Chawwal et 10 Dhou al-Hijja.
enum Eid {
  fitr(10, 1),
  adha(12, 10);

  const Eid(this.month, this.day);

  final int month;
  final int day;
}

/// Fête du jour [today], ou null.
Eid? eidOn(DateTime today, int hijriAdjust) {
  final h = hijriOf(today, hijriAdjust);
  for (final e in Eid.values) {
    if (h.hMonth == e.month && h.hDay == e.day) return e;
  }
  return null;
}

/// Clé « déjà vu » des vœux de [e] pour l'année hégirienne [hYear].
String eidSeenKey(Eid e, int hYear) =>
    'eid${e == Eid.fitr ? 'Fitr' : 'Adha'}-$hYear';

/// Jour de la fête [e] le plus proche : celui des trois derniers jours,
/// sinon le prochain.
DateTime nextEidDay(Eid e, DateTime now, int hijriAdjust) {
  for (var i = -3; ; i++) {
    final d = DateTime(now.year, now.month, now.day + i);
    if (eidOn(d, hijriAdjust) == e) return d;
    // Une année hégirienne a 355 jours au plus.
    if (i > 400) throw StateError('Aïd introuvable');
  }
}

/// Message à envoyer à ses proches.
String eidShareText(AppLocalizations l10n, Eid e) => [
  e == Eid.fitr ? l10n.eidFitrTitle : l10n.eidAdhaTitle,
  eidTakbir,
  eidDua,
  '${l10n.appTitle} : $appShareUrl',
].join('\n\n');

/// Takbir d'Ibn Mas'oud, chaîne authentique selon al-Albani, Irwa al-Ghalil
/// 3/125. Copié tel quel de https://dorar.net/hadith/sharh/216076
const eidTakbir =
    'اللهُ أكبرُ اللهُ أكبرُ لا إلهَ إلا اللهُ واللهُ أكبرُ اللهُ أكبرُ وللهِ الحمدُ';

/// Ce que les Compagnons se disaient le jour de l'Aïd (Joubayr ibn Noufayr),
/// chaîne authentique selon al-Albani, Tamam al-Minna 354. Copié tel quel de
/// https://dorar.net/hadith/sharh/209178
const eidDua = 'تَقَبَّلَ اللهُ مِنَّا ومنكَ';

/// Verset de la fête, dans la numérotation de [riwaya].
EventVerse eidVerse(Eid e, Riwaya riwaya) => switch (e) {
  // Fin du verset du Ramadan (Al-Baqara 185, 184 en Warsh).
  Eid.fitr =>
    riwaya == Riwaya.warsh
        ? const EventVerse(2, 184, 184)
        : const EventVerse(2, 185, 185),
  // Al-Kawthar en entier.
  Eid.adha => const EventVerse(108, 1, 3),
};

/// Nombre de mots gardés à la fin du verset de l'Aïd al-Fitr : du
/// parachèvement du nombre de jours jusqu'à la fin.
const _fitrLastWords = 9;

/// Texte du verset de [e], portion exacte du mushaf [quran].
String eidVerseText(Eid e, Riwaya riwaya, QuranText quran) {
  final ref = eidVerse(e, riwaya);
  final verses = [
    for (final v in quran.suras[ref.sura - 1].verses)
      if (v.number >= ref.from && v.number <= ref.to) v,
  ];
  if (e == Eid.fitr) {
    final v = verses.single;
    final words = v.text.trim().split(' ');
    return '${words.sublist(words.length - _fitrLastWords).join(' ')}'
        '${v.endMarker}';
  }
  return [for (final v in verses) '${v.text}${v.endMarker}'].join(' ');
}

final _fitrStyle = NightFlyerStyle(
  gradient: const LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF8A3A5C), Color(0xFF5A2145), Color(0xFF230C22)],
  ),
  accent: const Color(0xFFF6CF8B),
  button: const Color(0xFFB9783A),
  badgeInk: const Color(0xFF5A2145),
  art: (rtl) => EidFitrPainter(rtl: rtl),
);

final _adhaStyle = NightFlyerStyle(
  gradient: const LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF9A5B34), Color(0xFF5B3222), Color(0xFF1F100C)],
  ),
  accent: const Color(0xFFF3CE8E),
  button: const Color(0xFFB27A2E),
  badgeInk: const Color(0xFF5B3222),
  art: (rtl) => EidAdhaPainter(rtl: rtl),
);

/// Vœux de l'Aïd, façon flyer de nuit : dessin de la fête, « Aïd
/// moubarak », verset du mushaf, takbir, doua des Compagnons, et bouton pour
/// envoyer ses vœux aux proches.
class EidDialog extends StatelessWidget {
  const EidDialog({
    super.key,
    required this.eid,
    required this.today,
    this.hijriAdjust = 0,
    this.riwaya = Riwaya.hafs,
    this.quran,
    this.onShare,
  });

  final Eid eid;
  final DateTime today;
  final int hijriAdjust;
  final Riwaya riwaya;
  final Future<QuranText>? quran;
  final VoidCallback? onShare;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final fitr = eid == Eid.fitr;
    final style = fitr ? _fitrStyle : _adhaStyle;
    final h = hijriOf(today, hijriAdjust);
    final greg = latinDigits(DateFormat.MMMMEEEEd(lang).format(today));
    final ref = eidVerse(eid, riwaya);
    final name = suraName(ref.sura).replaceAll('\u200E', '');
    final num = ref.from == ref.to ? '${ref.from}' : '${ref.from}-${ref.to}';
    Widget text(String t, String source, {double size = 22, String? font}) =>
        EventTextFrame(
          text: t,
          fontFamily: font ?? dhikrFontFamily,
          source: source,
          fontSize: size,
          framed: false,
          accent: style.accent,
        );
    final line = Divider(
      height: 1,
      indent: 60,
      endIndent: 60,
      color: style.accent.withValues(alpha: 0.35),
    );
    return NightFlyer(
      style: style,
      artHeight: 120,
      label: '${h.hDay} ${hijriMonthName(eid.month, lang)} ${h.hYear} · $greg',
      title: fitr ? l10n.eidFitrTitle : l10n.eidAdhaTitle,
      frame: DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.22),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: style.accent, width: 1.2),
        ),
        child: Column(
          children: [
            FutureBuilder<QuranText>(
              future: quran,
              builder: (context, snap) => snap.data == null
                  ? const SizedBox.shrink()
                  : text(
                      eidVerseText(eid, riwaya, snap.data!),
                      '$name · $num',
                      font: riwaya.fontFamily,
                    ),
            ),
            line,
            text(eidTakbir, l10n.eidTakbirSource),
            line,
            text(eidDua, l10n.eidDuaSource, size: 24),
          ],
        ),
      ),
      body: l10n.eidWish,
      primary: NightFlyerAction(
        l10n.eidShare,
        onShare,
        icon: Icons.card_giftcard,
      ),
    );
  }
}

void _sparkles(Canvas canvas, Size size, int seed, Color color) {
  final rnd = math.Random(seed);
  for (var i = 0; i < 34; i++) {
    canvas.drawCircle(
      Offset(
        rnd.nextDouble() * size.width,
        rnd.nextDouble() * size.height * 0.5,
      ),
      0.6 + rnd.nextDouble() * 1.1,
      Paint()..color = color.withValues(alpha: 0.15 + rnd.nextDouble() * 0.4),
    );
  }
}

/// Aïd al-Fitr : grand croissant au centre et guirlande d'étoiles
/// suspendues.
class EidFitrPainter extends CustomPainter {
  const EidFitrPainter({this.rtl = false});

  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    const warm = Color(0xFFFFDFA3);
    final w = size.width;
    _sparkles(canvas, size, 21, warm);
    final r = w * 0.13;
    final c = Offset(w / 2, r * 1.45);
    for (final (k, a) in const [(2.4, 0.05), (1.8, 0.06), (1.35, 0.08)]) {
      canvas.drawCircle(c, r * k, Paint()..color = warm.withValues(alpha: a));
    }
    final dir = rtl ? -1.0 : 1.0;
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addOval(Rect.fromCircle(center: c, radius: r)),
        Path()..addOval(
          Rect.fromCircle(
            center: c + Offset(dir * r * 0.4, -r * 0.16),
            radius: r * 0.84,
          ),
        ),
      ),
      Paint()..color = warm.withValues(alpha: 0.92),
    );
    canvas.drawPath(
      SacredArtPainter.star8(c + Offset(dir * r * 0.42, -r * 0.1), r * 0.3),
      Paint()..color = warm.withValues(alpha: 0.92),
    );
    // Étoiles suspendues, plus basses vers les bords ; la croix de
    // fermeture garde son coin libre.
    for (final (fx, len, s) in const [
      (0.08, 0.27, 0.036),
      (0.18, 0.17, 0.028),
      (0.28, 0.08, 0.022),
      (0.72, 0.08, 0.022),
      (0.79, 0.24, 0.030),
      (0.93, 0.31, 0.034),
    ]) {
      final x = rtl ? w - w * fx : w * fx;
      final y = w * len;
      if (fx < 0.9) {
        canvas.drawLine(
          Offset(x, 0),
          Offset(x, y - w * s),
          Paint()
            ..color = warm.withValues(alpha: 0.4)
            ..strokeWidth = 1,
        );
      }
      canvas.drawCircle(
        Offset(x, y),
        w * s * 1.9,
        Paint()..color = warm.withValues(alpha: 0.08),
      );
      canvas.drawPath(
        SacredArtPainter.star8(Offset(x, y), w * s),
        Paint()..color = warm.withValues(alpha: 0.75),
      );
    }
  }

  @override
  bool shouldRepaint(EidFitrPainter old) => old.rtl != rtl;
}

/// Aïd al-Adha : la Kaaba au crépuscule, ses bandes dorées, entre deux
/// minarets, devant les collines.
class EidAdhaPainter extends CustomPainter {
  const EidAdhaPainter({this.rtl = false});

  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    const gold = Color(0xFFF3CE8E);
    final w = size.width;
    final base = w * 0.36;
    final cx = w / 2;
    _sparkles(canvas, size, 10, gold);
    for (final (k, a) in const [(0.34, 0.06), (0.26, 0.07), (0.19, 0.09)]) {
      canvas.drawCircle(
        Offset(cx, base - w * 0.12),
        w * k,
        Paint()..color = gold.withValues(alpha: a),
      );
    }
    // Collines, fondues vers le bas.
    final hills = Path()
      ..moveTo(0, base - w * 0.05)
      ..quadraticBezierTo(w * 0.16, base - w * 0.16, w * 0.34, base - w * 0.04)
      ..quadraticBezierTo(w * 0.5, base - w * 0.1, w * 0.66, base - w * 0.04)
      ..quadraticBezierTo(w * 0.84, base - w * 0.17, w, base - w * 0.05)
      ..lineTo(w, base + w * 0.12)
      ..lineTo(0, base + w * 0.12)
      ..close();
    canvas.drawPath(
      hills,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x552A140D), Color(0x002A140D)],
        ).createShader(Rect.fromLTRB(0, base - w * 0.17, w, base + w * 0.12)),
    );
    // Minarets.
    for (final x in [cx - w * 0.23, cx + w * 0.23]) {
      final p = Paint()..color = gold.withValues(alpha: 0.5);
      final top = base - w * 0.24;
      canvas.drawRect(Rect.fromLTRB(x - 3.5, top + 14, x + 3.5, base), p);
      canvas.drawRect(Rect.fromLTRB(x - 6, top + 30, x + 6, top + 33), p);
      canvas.drawRect(Rect.fromLTRB(x - 6, top + 54, x + 6, top + 57), p);
      canvas.drawPath(
        Path()
          ..moveTo(x - 4.5, top + 14)
          ..lineTo(x, top)
          ..lineTo(x + 4.5, top + 14)
          ..close(),
        p,
      );
    }
    // Kaaba de face : voile noir, ceinture et porte dorées.
    final k = Rect.fromLTRB(
      cx - w * 0.11,
      base - w * 0.21,
      cx + w * 0.11,
      base,
    );
    canvas.drawRect(k, Paint()..color = const Color(0xFF17100E));
    final band = Paint()..color = gold.withValues(alpha: 0.95);
    canvas.drawRect(
      Rect.fromLTWH(k.left, k.top + k.height * 0.2, k.width, k.height * 0.09),
      band,
    );
    canvas.drawRect(
      Rect.fromLTWH(k.left, k.top + k.height * 0.33, k.width, 1),
      band,
    );
    final doorX = rtl ? k.left + k.width * 0.2 : k.right - k.width * 0.4;
    canvas.drawRect(
      Rect.fromLTRB(
        doorX,
        k.top + k.height * 0.5,
        doorX + k.width * 0.2,
        k.bottom - k.height * 0.1,
      ),
      band,
    );
    canvas.drawLine(
      Offset(w * 0.12, base),
      Offset(w * 0.88, base),
      Paint()
        ..color = gold.withValues(alpha: 0.45)
        ..strokeWidth = 1.2,
    );
  }

  @override
  bool shouldRepaint(EidAdhaPainter old) => old.rtl != rtl;
}
