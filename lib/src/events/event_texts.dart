import '../quran/quran_repository.dart' show Riwaya;
import 'event_announce.dart';

/// Verset d'un flyer, désigné par sa référence : le texte est lu dans le
/// mushaf officiel de l'app, jamais tapé ici.
class EventVerse {
  const EventVerse(this.sura, this.from, this.to);

  final int sura;
  final int from;
  final int to;
}

/// Verset du flyer de [e], dans la numérotation de [riwaya] (Warsh compte
/// un verset de moins avant le jeûne dans Al-Baqara), ou null pour les
/// événements sans verset.
EventVerse? eventVerse(AppEvent e, Riwaya riwaya) => switch (e) {
  // Al-Baqara : la prescription du jeûne.
  AppEvent.ramadan =>
    riwaya == Riwaya.warsh
        ? const EventVerse(2, 182, 182)
        : const EventVerse(2, 183, 183),
  // Al-Qadr, verset 3.
  AppEvent.lastTen => const EventVerse(97, 3, 3),
  // Al-Fajr, versets 1 et 2.
  AppEvent.dhulHijja => const EventVerse(89, 1, 2),
  // At-Tawba, verset 36 dans les deux riwayat : les quatre mois sacrés.
  AppEvent.sacredMonths => const EventVerse(9, 36, 36),
  _ => null,
};

/// Hadith d'une fenêtre d'annonce, rapporté par Muslim. Textes validés par
/// la propriétaire du projet le 13 déc. 2026 (exception à la règle du
/// README) :
/// - Arafa et Achoura : d'après Abou Qatada, Riyad as-Salihin 1250 et 1252
///   (https://sunnah.com/riyadussalihin/8/260 et /8/262) ;
/// - Shawwal : Muslim 1164, d'après Abou Ayyoub al-Ansari
///   (https://sunnah.com/muslim:1164).
String? eventHadith(AppEvent e) => switch (e) {
  AppEvent.arafa => 'يكفر السنة الماضية والباقية',
  AppEvent.ashura => 'يكفر السنة الماضية',
  AppEvent.shawwal => 'مَنْ صَامَ رَمَضَانَ ثُمَّ أَتْبَعَهُ سِتًّا مِنْ شَوَّالٍ كَانَ كَصِيَامِ الدَّهْرِ',
  _ => null,
};
