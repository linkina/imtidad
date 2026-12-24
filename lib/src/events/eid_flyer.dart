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
import '../app/soft_tones.dart';
import 'event_flyer.dart';
import 'event_flyer_art.dart';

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

/// Vœux de l'Aïd, dessin de la fête dans l'arche, « Aïd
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
        );
    final line = Divider(
      height: 1,
      indent: 60,
      endIndent: 60,
      color: EventFlyerColors.of(context).gold.withValues(alpha: 0.45),
    );
    return EventFlyer(
      scene: fitr ? EventScene.festive : EventScene.kaaba,
      tone: fitr ? SoftTone.lilac : SoftTone.sand,
      label: '${h.hDay} ${hijriMonthName(eid.month, lang)} ${h.hYear} · $greg',
      title: fitr ? l10n.eidFitrTitle : l10n.eidAdhaTitle,
      frame: FlyerPanel(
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
      bodyIcon: Icons.favorite_border,
      primary: EventFlyerAction(
        l10n.eidShare,
        onShare,
        icon: Icons.card_giftcard,
      ),
    );
  }
}
