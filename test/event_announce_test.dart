import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/l10n/gen/app_localizations.dart';
import 'package:imtidad/src/events/event_dialog.dart';
import 'package:material_ui/material_ui.dart';
import 'package:imtidad/src/events/event_announce.dart';
import 'package:imtidad/src/siyam/siyam_store.dart';

/// Premier jour (midi) du mois hégirien [month], jour [day], après [from].
DateTime hijriDay(int month, int day, {DateTime? from}) {
  final f = from ?? DateTime(2027, 1, 1);
  for (var i = 0; i < 400; i++) {
    final d = DateTime(f.year, f.month, f.day + i, 12);
    final h = hijriOf(d, 0);
    if (h.hMonth == month && h.hDay == day) return d;
  }
  throw StateError('introuvable');
}

void main() {
  test('rien à annoncer hors des grands événements', () {
    expect(eventToAnnounce(hijriDay(8, 13), 0, {}), isNull);
    expect(eventToAnnounce(hijriDay(10, 1), 0, {}), isNull);
  });

  test('mois sacrés : une fenêtre pour Rajab, une pour Dhul-Qa\'da', () {
    final rajab = hijriDay(7, 2);
    expect(eventToAnnounce(rajab, 0, {}), AppEvent.sacredMonths);
    final seen = seenKeysFor(AppEvent.sacredMonths, rajab, 0).toSet();
    expect(eventToAnnounce(hijriDay(7, 20), 0, seen), isNull);
    final qada = hijriDay(11, 2);
    expect(eventToAnnounce(qada, 0, seen), AppEvent.sacredMonths);
    seen.addAll(seenKeysFor(AppEvent.sacredMonths, qada, 0));
    // Dhul-Hijja annonce encore son propre défi, puis plus rien.
    final dh = hijriDay(12, 2);
    expect(eventToAnnounce(dh, 0, seen), AppEvent.dhulHijja);
    seen.addAll(seenKeysFor(AppEvent.dhulHijja, dh, 0));
    expect(eventToAnnounce(dh, 0, seen), isNull);
    expect(eventToAnnounce(hijriDay(1, 20, from: qada), 0, seen), isNull);
  });

  test('chaque événement a sa fenêtre', () {
    expect(eventToAnnounce(hijriDay(9, 3), 0, {}), AppEvent.ramadan);
    expect(eventToAnnounce(hijriDay(9, 23), 0, {}), AppEvent.lastTen);
    expect(eventToAnnounce(hijriDay(12, 2), 0, {}), AppEvent.dhulHijja);
    expect(eventToAnnounce(hijriDay(12, 9), 0, {}), AppEvent.arafa);
    expect(eventToAnnounce(hijriDay(10, 5), 0, {}), AppEvent.shawwal);
    expect(eventToAnnounce(hijriDay(1, 9), 0, {}), AppEvent.ashura);
  });

  test('une seule fois par an, et la plus précise couvre la plus large', () {
    final ramadan3 = hijriDay(9, 3);
    final seen = seenKeysFor(AppEvent.ramadan, ramadan3, 0).toSet();
    expect(eventToAnnounce(ramadan3, 0, seen), isNull);
    final night = hijriDay(9, 23);
    expect(eventToAnnounce(night, 0, seen), AppEvent.lastTen);
    seen.addAll(seenKeysFor(AppEvent.lastTen, night, 0));
    expect(eventToAnnounce(night, 0, seen), isNull);

    // Premier jour vu : Arafa. Les dix jours ne reviennent pas après.
    final arafa = hijriDay(12, 8);
    final keys = seenKeysFor(AppEvent.arafa, arafa, 0).toSet();
    // (le tasbih des mois sacrés a sa propre fenêtre, déjà vue ici)
    keys.add(eventSeenKey(AppEvent.sacredMonths, arafa, 0));
    expect(eventToAnnounce(arafa, 0, keys), isNull);
    expect(keys, contains(eventSeenKey(AppEvent.dhulHijja, arafa, 0)));

    // L'année suivante, Ramadan est annoncé de nouveau.
    final next = hijriDay(9, 3, from: ramadan3.add(const Duration(days: 60)));
    expect(eventToAnnounce(next, 0, seen), AppEvent.ramadan);
  });

  testWidgets('la fenêtre montre le titre, le bouton et se ferme', (
    tester,
  ) async {
    bool? result;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await showDialog<bool>(
              context: context,
              builder: (_) => const EventDialog(event: AppEvent.dhulHijja),
            ),
            child: const Text('go'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(find.text('العشر الأوائل من ذي الحجة'), findsOneWidget);
    expect(find.text('عرض التحدي'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(result, isNot(isTrue));
    expect(find.byType(EventDialog), findsNothing);
  });
}
