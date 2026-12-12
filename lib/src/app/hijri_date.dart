import 'package:hijri/hijri_calendar.dart';

/// Date hégirienne du jour (calendrier Umm al-Qura calculé), avec le
/// décalage manuel choisi dans les réglages.
///
/// Niveau 1 du cahier des charges. Les niveaux 2 (annonces officielles par
/// pays pour Ramadan, Shawwal, Dhul-Hijja) viendront avec le lot Siyam.
String hijriDateLabel(DateTime now, String languageCode, int adjustDays) {
  final h = HijriCalendar.fromDate(now.add(Duration(days: adjustDays)));
  switch (languageCode) {
    case 'ar':
      return '${_arabicDigits(h.hDay)} ${_monthsAr[h.hMonth - 1]} '
          '${_arabicDigits(h.hYear)} هـ';
    case 'fr':
      return '${h.hDay} ${_monthsFr[h.hMonth - 1]} ${h.hYear} H';
    default:
      return '${h.hDay} ${_monthsEn[h.hMonth - 1]} ${h.hYear} AH';
  }
}

String _arabicDigits(int n) => n
    .toString()
    .split('')
    .map((d) => String.fromCharCode(0x0660 + int.parse(d)))
    .join();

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

/// Chiffres latins (0-9) pour les dates grégoriennes, même en arabe : seule
/// la date hégirienne garde les chiffres arabes-orientaux.
String latinDigits(String s) => s.replaceAllMapped(
  RegExp('[\u0660-\u0669\u06F0-\u06F9]'),
  (m) {
    final c = m[0]!.codeUnitAt(0);
    return String.fromCharCode(0x30 + (c >= 0x06F0 ? c - 0x06F0 : c - 0x0660));
  },
);
