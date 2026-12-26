import '../adhkar/adhkar_store.dart';
import 'challenge_control.dart';
import 'dhikr_challenges.dart';
import '../hifz/hifz_store.dart';
import '../prayer/prayer_settings.dart';
import '../prayer/prayer_times.dart';
import '../quran/kfgqpc_document.dart';
import '../quran/quran_repository.dart';
import '../siyam/siyam_store.dart';
import '../wird/wird_store.dart';
import 'dhul_hijja.dart';
import 'laylat_qadr.dart';

/// Onglet auquel appartient un défi.
enum ChallengeTab { wird, hifz, adhkar, siyam }

/// Défis prévus au cahier des charges. Ceux qui ne sont pas encore
/// [ChallengeId.active] sont annoncés « bientôt ».
enum ChallengeId {
  kahf(ChallengeTab.wird, sura: 18),
  mulk(ChallengeTab.wird, sura: 67),
  ramadanKhatma(ChallengeTab.wird, ramadan: true),
  laylatQadr(ChallengeTab.wird, qadr: true),
  hifzWeek(ChallengeTab.hifz, hifz: true),
  hifzDay(ChallengeTab.hifz, hifz: true),
  adhkarWeek(ChallengeTab.adhkar, adhkar: true),
  salawat(ChallengeTab.adhkar, dhikr: true),
  kursi(ChallengeTab.adhkar, dhikr: true),
  dhulHijja(ChallengeTab.adhkar, firstTen: true),
  sacredTasbih(ChallengeTab.adhkar, monthTasbih: true),
  shawwal(ChallengeTab.siyam, fasting: true),
  arafa(ChallengeTab.siyam, fasting: true),
  ashura(ChallengeTab.siyam, fasting: true);

  const ChallengeId(
    this.tab, {
    this.sura,
    this.fasting = false,
    this.hifz = false,
    this.adhkar = false,
    this.dhikr = false,
    this.ramadan = false,
    this.qadr = false,
    this.firstTen = false,
    this.monthTasbih = false,
  });

  final ChallengeTab tab;

  /// Défi de lecture : sourate à lire.
  final int? sura;

  /// Défi de jeûne : suivi dans l'onglet Siyam.
  final bool fasting;

  /// Défi de hifz : suivi dans l'onglet Hifz, toujours en cours.
  final bool hifz;

  /// Défi d'adhkar : suivi dans l'onglet Adhkar, toujours en cours.
  final bool adhkar;

  /// Défi d'adhkar avec son propre écran (Ayat al-Kursi, salawat).
  final bool dhikr;

  /// Défi de lecture sur tout le mois de Ramadan (khatma).
  final bool ramadan;

  /// Défi des dix dernières nuits de Ramadan (Laylat al-Qadr).
  final bool qadr;

  /// Défi des dix premiers jours de Dhul-Hijja (dhikr renforcé).
  final bool firstTen;

  /// Tasbih libre pendant les quatre mois sacrés : plusieurs formules,
  /// sans nombre cible, total gardé jusqu'à la remise à zéro.
  final bool monthTasbih;

  /// Suivi dans un onglet, toujours en cours.
  bool get ongoing => hifz || adhkar;

  bool get active =>
      sura != null ||
      fasting ||
      ongoing ||
      dhikr ||
      ramadan ||
      qadr ||
      firstTen ||
      monthTasbih;
}

/// Heure à partir de laquelle commence le jeudi soir (Al-Kahf, salawat).
const eveningHour = 16;

/// Avant cette heure, la nuit de la veille continue (Laylat al-Qadr).
const morningHour = 4;

/// Al-Mulk se lit avant de dormir : le défi paraît chaque soir
/// [mulkMinutesAfterIsha] après l'Isha, en même temps que son rappel (à
/// [mulkHour] sans ville), et disparaît à [mulkEndHour]. La lecture d'après
/// minuit compte encore pour la soirée.
const mulkMinutesAfterIsha = 30;
const mulkHour = 20;
const mulkEndHour = 2;

/// L'été, au nord, l'Isha est très tardive : le défi paraît au plus tard à
/// cette heure.
const mulkLatestHour = 23;

/// Heure d'ouverture du défi Al-Mulk ce jour-là, en minutes.
int mulkOpening(PrayerSettings prayers, DateTime now) {
  final city = prayers.city;
  if (city == null) return mulkHour * 60;
  final isha = computeWithSettings(
    city,
    DateTime(now.year, now.month, now.day),
    prayers,
  )[PrayerName.isha];
  final m = isha.hour * 60 + isha.minute + mulkMinutesAfterIsha;
  const latest = mulkLatestHour * 60;
  // Isha après minuit : au plus tard aussi.
  return isha.day != now.day || m > latest ? latest : m;
}

/// Jours dont les lectures comptent pour [id] à l'instant [now], ou null
/// si le défi n'est pas en cours (il n'apparaît pas sur l'Accueil).
/// [mulkFrom] : ouverture d'Al-Mulk en minutes (voir [mulkOpening]).
List<DateTime>? challengeDays(
  ChallengeId id,
  DateTime now, {
  int mulkFrom = mulkHour * 60,
}) {
  final today = DateTime(now.year, now.month, now.day);
  final yesterday = today.subtract(const Duration(days: 1));
  switch (id) {
    case ChallengeId.kahf:
    case ChallengeId.salawat:
      // Du jeudi soir au vendredi soir.
      if (now.weekday == DateTime.thursday && now.hour >= eveningHour) {
        return [today];
      }
      if (now.weekday == DateTime.friday) return [yesterday, today];
      return null;
    case ChallengeId.mulk:
      if (now.hour * 60 + now.minute >= mulkFrom) return [today];
      if (now.hour < mulkEndHour) return [yesterday, today];
      return null;
    case ChallengeId.kursi:
      return [today];
    default:
      return null;
  }
}

/// Avancement d'un défi de lecture : versets de la sourate lus.
class ChallengeProgress {
  const ChallengeProgress(this.read, this.total);

  final int read;
  final int total;

  double get ratio => total == 0 ? 0 : read / total;
  bool get done => total > 0 && read >= total;
}

/// Versets lus de la sourate du défi pendant [days], dans [riwaya].
ChallengeProgress challengeProgress(
  ChallengeId id,
  WirdStore store,
  Riwaya riwaya,
  QuranText text,
  List<DateTime> days,
) {
  final sura = text.suras[id.sura! - 1];
  final first = text.indexOf(sura.number, sura.verses.first.number);
  final last = first + sura.verses.length;
  final read = <int>{};
  for (final d in days) {
    for (final i in store.day(d)?.read[riwaya] ?? const <int>{}) {
      if (i >= first && i < last) read.add(i);
    }
  }
  return ChallengeProgress(read.length, sura.verses.length);
}

/// Jours de Ramadan écoulés jusqu'à [now] inclus (dates hégiriennes du
/// pays si elles sont connues, sinon calculées avec le décalage des
/// réglages), ou null en dehors de Ramadan.
List<DateTime>? ramadanDays(DateTime now, int hijriAdjust) {
  final h = hijriOf(now, hijriAdjust);
  if (h.hMonth != 9) return null;
  final today = DateTime(now.year, now.month, now.day);
  return [
    for (var i = h.hDay - 1; i >= 0; i--)
      DateTime(today.year, today.month, today.day - i),
  ];
}

/// Khatma pendant Ramadan : versets différents lus pendant [days], sur le
/// total des versets de la riwaya.
ChallengeProgress ramadanKhatmaProgress(
  WirdStore store,
  Riwaya riwaya,
  QuranText text,
  List<DateTime> days,
) {
  final total = text.verseCount;
  final read = <int>{};
  for (final d in days) {
    for (final i in store.day(d)?.read[riwaya] ?? const <int>{}) {
      if (i >= 0 && i < total) read.add(i);
    }
  }
  return ChallengeProgress(read.length, total);
}

/// Le défi [id] est-il en cours à [now] ? La console Firebase peut aussi
/// le couper ou le limiter à des dates (voir [ChallengeControl]).
bool challengeOpen(
  ChallengeId id,
  DateTime now,
  int hijriAdjust, {
  int mulkFrom = mulkHour * 60,
}) =>
    challengeControl.allows(id.name, now) &&
    _calendarOpen(id, now, hijriAdjust, mulkFrom);

bool _calendarOpen(
  ChallengeId id,
  DateTime now,
  int hijriAdjust,
  int mulkFrom,
) =>
    challengeDays(id, now, mulkFrom: mulkFrom) != null ||
    (id.fasting && fastingChallengeOpen(id, now, hijriAdjust)) ||
    (id.ramadan && ramadanDays(now, hijriAdjust) != null) ||
    (id.qadr && qadrNight(now, hijriAdjust) != null) ||
    (id.firstTen && dhulHijjaDates(adhkarDay(now), hijriAdjust) != null) ||
    (id.monthTasbih && monthTasbihOpen(now, hijriAdjust)) ||
    id.ongoing;

/// Les quatre mois sacrés (At-Tawba 36) : Muharram, Rajab, Dhul-Qa'da et
/// Dhul-Hijja.
const sacredHijriMonths = {1, 7, 11, 12};

/// Le tasbih des mois sacrés est-il ouvert à [now] ?
bool monthTasbihOpen(DateTime now, int hijriAdjust) =>
    sacredHijriMonths.contains(hijriOf(now, hijriAdjust).hMonth);

/// Période du tasbih en cours : Rajab seul, ou Dhul-Qa'da, Dhul-Hijja et
/// Muharram qui se suivent (Muharram ouvre l'année suivante). Les comptes
/// sont gardés pour toute la période, jusqu'à la remise à zéro.
String monthTasbihPeriod(DateTime now, int hijriAdjust) {
  final h = hijriOf(now, hijriAdjust);
  if (h.hMonth == 7) return '${h.hYear}-7';
  return '${h.hMonth == 1 ? h.hYear - 1 : h.hYear}-11';
}

/// Le défi de jeûne [id] est-il en cours à [now] (dates hégiriennes avec
/// le décalage des réglages) ?
bool fastingChallengeOpen(ChallengeId id, DateTime now, int hijriAdjust) {
  final h = hijriOf(now, hijriAdjust);
  return switch (id) {
    // Les 6 jours se jeûnent après le jour de l'Aïd.
    ChallengeId.shawwal => h.hMonth == 10 && h.hDay >= 2,
    // La veille et le jour de Arafa.
    ChallengeId.arafa => h.hMonth == 12 && (h.hDay == 8 || h.hDay == 9),
    // De la veille du 9 au 10 Muharram.
    ChallengeId.ashura => h.hMonth == 1 && h.hDay >= 8 && h.hDay <= 10,
    _ => false,
  };
}

/// Jours jeûnés pour un défi de jeûne, sur le nombre de jours visés.
ChallengeProgress fastingChallengeProgress(
  ChallengeId id,
  SiyamStore store,
  DateTime now,
  int hijriAdjust,
) {
  final h = hijriOf(now, hijriAdjust);
  int count(int month, int from, int to) =>
      store.fastsInHijri(h.hYear, month, hijriAdjust, fromDay: from, toDay: to);
  return switch (id) {
    ChallengeId.shawwal => ChallengeProgress(count(10, 2, 30).clamp(0, 6), 6),
    ChallengeId.arafa => ChallengeProgress(count(12, 9, 9), 1),
    ChallengeId.ashura => ChallengeProgress(count(1, 9, 10), 2),
    _ => const ChallengeProgress(0, 0),
  };
}

/// Objectifs des défis de hifz.
const hifzWeekGoal = 5;
const hifzDayGoalPages = 2;

/// Défis de hifz : nouveaux versets appris depuis lundi, ou pages révisées
/// « bien su » aujourd'hui.
ChallengeProgress hifzChallengeProgress(ChallengeId id, HifzStore store) {
  final today = store.today;
  return switch (id) {
    ChallengeId.hifzWeek => ChallengeProgress(
      store
          .learnedBetween(
            today.subtract(Duration(days: today.weekday - 1)),
            today,
          )
          .clamp(0, hifzWeekGoal),
      hifzWeekGoal,
    ),
    ChallengeId.hifzDay => ChallengeProgress(
      ((store.day(today)?.goodPages ?? 0) + 1e-9).floor().clamp(
        0,
        hifzDayGoalPages,
      ),
      hifzDayGoalPages,
    ),
    _ => const ChallengeProgress(0, 0),
  };
}

/// Jours de suite pour le défi des adhkar.
const adhkarWeekGoal = 7;

/// Jours de suite avec les adhkar du matin et du soir.
ChallengeProgress adhkarChallengeProgress(AdhkarStore store) =>
    ChallengeProgress(
      store.fullStreak.clamp(0, adhkarWeekGoal),
      adhkarWeekGoal,
    );

/// Ayat al-Kursi : prières faites aujourd'hui sur 5. Salawat : compteur du
/// vendredi en cours sur 100.
ChallengeProgress dhikrChallengeProgress(
  ChallengeId id,
  DhikrChallengeStore store,
  DateTime now,
) {
  final today = DateTime(now.year, now.month, now.day);
  return switch (id) {
    ChallengeId.kursi => ChallengeProgress(
      store.kursiOn(today).length,
      kursiPrayers.length,
    ),
    ChallengeId.salawat => ChallengeProgress(
      store
          .salawatOn(DhikrChallengeStore.fridayOf(today))
          .clamp(0, salawatGoal),
      salawatGoal,
    ),
    _ => const ChallengeProgress(0, 0),
  };
}

/// Défis à afficher sur l'Accueil, le plus important d'abord. Les défis de
/// hifz n'y paraissent qu'une fois le hifz configuré ([withHifz]).
List<ChallengeId> currentChallenges(
  DateTime now, {
  int hijriAdjust = 0,
  bool withHifz = false,
  bool withAdhkar = false,
  int mulkFrom = mulkHour * 60,
}) => [
  for (final id in ChallengeId.values)
    // Ayat al-Kursi revient chaque jour : sur l'Accueil seulement pour
    // ceux qui suivent leurs adhkar.
    if (challengeControl.allows(id.name, now) &&
        ((challengeDays(id, now, mulkFrom: mulkFrom) != null &&
                (id != ChallengeId.kursi || withAdhkar)) ||
            (id.fasting && fastingChallengeOpen(id, now, hijriAdjust)) ||
            (id.ramadan && ramadanDays(now, hijriAdjust) != null) ||
            (id.qadr && qadrNight(now, hijriAdjust) != null) ||
            (id.firstTen &&
                dhulHijjaDates(adhkarDay(now), hijriAdjust) != null) ||
            (id.monthTasbih && monthTasbihOpen(now, hijriAdjust)) ||
            (id.hifz && withHifz) ||
            (id.adhkar && withAdhkar)))
      id,
];
