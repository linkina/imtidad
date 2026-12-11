import '../quran/kfgqpc_document.dart';
import '../quran/quran_repository.dart';
import '../wird/wird_store.dart';

/// Onglet auquel appartient un défi.
enum ChallengeTab { wird, hifz, adhkar, siyam }

/// Défis prévus au cahier des charges. Seuls ceux qui ont une [sura] sont
/// actifs pour l'instant ; les autres sont annoncés « bientôt ».
enum ChallengeId {
  kahf(ChallengeTab.wird, sura: 18),
  mulk(ChallengeTab.wird, sura: 67),
  ramadanKhatma(ChallengeTab.wird),
  hifzWeek(ChallengeTab.hifz),
  hifzDay(ChallengeTab.hifz),
  salawat(ChallengeTab.adhkar),
  kursi(ChallengeTab.adhkar),
  dhulHijja(ChallengeTab.adhkar),
  shawwal(ChallengeTab.siyam),
  arafa(ChallengeTab.siyam),
  ashura(ChallengeTab.siyam);

  const ChallengeId(this.tab, {this.sura});

  final ChallengeTab tab;
  final int? sura;

  bool get active => sura != null;
}

/// Heure à partir de laquelle commence « le soir » (jeudi soir pour
/// Al-Kahf, chaque soir pour Al-Mulk). La lecture d'après minuit et avant
/// [morningHour] compte encore pour la soirée.
const eveningHour = 16;
const morningHour = 4;

/// Jours dont les lectures comptent pour [id] à l'instant [now], ou null
/// si le défi n'est pas en cours (il n'apparaît pas sur l'Accueil).
List<DateTime>? challengeDays(ChallengeId id, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final yesterday = today.subtract(const Duration(days: 1));
  switch (id) {
    case ChallengeId.kahf:
      // Du jeudi soir au vendredi soir.
      if (now.weekday == DateTime.thursday && now.hour >= eveningHour) {
        return [today];
      }
      if (now.weekday == DateTime.friday) return [yesterday, today];
      return null;
    case ChallengeId.mulk:
      if (now.hour >= eveningHour) return [today];
      if (now.hour < morningHour) return [yesterday, today];
      return null;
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

/// Défis à afficher sur l'Accueil, le plus important d'abord.
List<ChallengeId> currentChallenges(DateTime now) => [
  for (final id in ChallengeId.values)
    if (challengeDays(id, now) != null) id,
];
