import '../adhkar/adhkar_data.dart' show AdhkarMoment;
import '../adhkar/adhkar_store.dart';
import '../siyam/siyam_store.dart' show hijriOf;
import 'challenges.dart' show ChallengeProgress;

/// Nombre de jours du défi : les dix premiers jours de Dhul-Hijja.
const dhulHijjaDays = 10;

/// Dates (jours des adhkar) des jours 1 à 10 de Dhul-Hijja quand [today]
/// en fait partie, ou null en dehors. Le défi ne garde rien à lui : il lit
/// les séances et le tasbih déjà enregistrés pour ces dates.
List<DateTime>? dhulHijjaDates(DateTime today, int hijriAdjust) {
  final h = hijriOf(today, hijriAdjust);
  if (h.hMonth != 12 || h.hDay < 1 || h.hDay > dhulHijjaDays) return null;
  return [
    for (var i = 1; i <= dhulHijjaDays; i++)
      DateTime(today.year, today.month, today.day + i - h.hDay),
  ];
}

/// Un des dix jours : adhkar du matin, du soir, et du dhikr en plus
/// (tasbih ou un de « Mes adkar » sans moment).
class DhulHijjaDay {
  const DhulHijjaDay({
    required this.date,
    required this.morning,
    required this.evening,
    required this.more,
  });

  final DateTime date;
  final bool morning;
  final bool evening;
  final bool more;

  bool get done => morning && evening && more;
}

DhulHijjaDay dhulHijjaDay(AdhkarStore store, DateTime date) => DhulHijjaDay(
  date: date,
  morning: store.done(date, AdhkarMoment.morning),
  evening: store.done(date, AdhkarMoment.evening),
  more: store.tasbihOn(date) > 0 || store.myFreeOn(date),
);

/// Jours complets sur les dix.
ChallengeProgress dhulHijjaProgress(AdhkarStore store, List<DateTime> dates) =>
    ChallengeProgress(
      dates.where((d) => dhulHijjaDay(store, d).done).length,
      dhulHijjaDays,
    );
