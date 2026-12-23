import 'package:hijri/hijri_calendar.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../siyam/siyam_store.dart' show hijriOf;

/// Date hégirienne du jour : date officielle du pays quand elle est connue
/// (niveau 2, voir official_hijri.dart), sinon calendrier Umm al-Qura
/// calculé avec le décalage manuel choisi dans les réglages (niveaux 1 et 3).
String hijriDateLabel(DateTime now, String languageCode, int adjustDays) {
  final HijriCalendar h = hijriOf(now, adjustDays);
  switch (languageCode) {
    case 'ar':
      return '${h.hDay} ${_monthsAr[h.hMonth - 1]} ${h.hYear} هـ';
    case 'fr':
      return '${h.hDay} ${_monthsFr[h.hMonth - 1]} ${h.hYear} H';
    default:
      return '${h.hDay} ${_monthsEn[h.hMonth - 1]} ${h.hYear} AH';
  }
}

/// Nom du mois hégirien [month] (1 à 12) dans la langue [languageCode].
String hijriMonthName(int month, String languageCode) => switch (languageCode) {
  'ar' => _monthsAr[month - 1],
  'fr' => _monthsFr[month - 1],
  _ => _monthsEn[month - 1],
};

const _monthsAr = [
  'محرم',
  'صفر',
  'ربيع الأول',
  'ربيع الآخر',
  'جمادى الأولى',
  'جمادى الآخرة',
  'رجب',
  'شعبان',
  'رمضان',
  'شوال',
  'ذو القعدة',
  'ذو الحجة',
];

const _monthsFr = [
  'Mouharram',
  'Safar',
  'Rabi al-awwal',
  'Rabi ath-thani',
  'Joumada al-oula',
  'Joumada ath-thania',
  'Rajab',
  'Chaabane',
  'Ramadan',
  'Chawwal',
  'Dhou al-qi\'da',
  'Dhou al-hijja',
];

const _monthsEn = [
  'Muharram',
  'Safar',
  'Rabi al-Awwal',
  'Rabi al-Thani',
  'Jumada al-Ula',
  'Jumada al-Akhirah',
  'Rajab',
  'Sha\'ban',
  'Ramadan',
  'Shawwal',
  'Dhu al-Qa\'dah',
  'Dhu al-Hijjah',
];

/// Toute l'app écrit les nombres en chiffres arabes (0-9), même en arabe,
/// jamais en chiffres indiens (U+0660 à U+0669). Seuls les numéros de verset du
/// mushaf, qui viennent des fichiers officiels, restent tels quels.
///
/// À appeler au démarrage : règle les dates de l'app et celles des fenêtres de
/// Flutter (choix d'une date ou d'une heure).
void useArabicDigitsInDates() =>
    DateFormat.useNativeDigitsByDefaultFor('ar', false);

/// [s] avec des chiffres 0-9 à la place des chiffres indiens.
String latinDigits(String s) => s.replaceAllMapped(
  RegExp('[\u0660-\u0669\u06F0-\u06F9]'),
  (m) {
    final c = m[0]!.codeUnitAt(0);
    return String.fromCharCode(0x30 + (c >= 0x06F0 ? c - 0x06F0 : c - 0x0660));
  },
);
