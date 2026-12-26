import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/l10n/gen/app_localizations.dart';
import 'package:imtidad/src/app/device.dart';
import 'package:imtidad/src/prayer/prayer_notifications.dart';
import 'package:imtidad/src/reminders/notification_health.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final late = DateTime.fromMillisecondsSinceEpoch(1000);

  (NotificationIssue, String)? issue({
    bool? exact = true,
    int pending = 5,
    DateTime? lastLate,
    Set<String> dismissed = const {},
  }) => notificationIssue(
    exact: exact,
    pending: pending,
    lastLate: lastLate,
    dismissed: dismissed,
  );

  test('avertit seulement quand un réglage bloque ou après un retard', () {
    expect(issue(), isNull);
    expect(issue(exact: null), isNull);
    expect(issue(exact: false)?.$1, NotificationIssue.inexact);
    expect(issue(exact: false, pending: 0), isNull);
    expect(issue(lastLate: late)?.$1, NotificationIssue.late);
  });

  test('fermé, il ne revient que pour un nouveau retard', () {
    expect(issue(lastLate: late, dismissed: {'late:1000'}), isNull);
    expect(
      issue(
        lastLate: late.add(const Duration(days: 1)),
        dismissed: {'late:1000'},
      )?.$1,
      NotificationIssue.late,
    );
    expect(
      issue(exact: false, lastLate: late, dismissed: {'late:1000', 'inexact'}),
      isNull,
    );
  });

  testWidgets('l\'avertissement tient sur un petit écran, et se ferme', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(340, 640);
    addTearDown(tester.view.reset);
    for (final lang in ['fr', 'en', 'ar']) {
      var closed = 0;
      var opened = 0;
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(lang),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final i in NotificationIssue.values)
                  NotificationHealthBanner(
                    issue: i,
                    onOpen: () => opened++,
                    onClose: () => closed++,
                  ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.byIcon(Icons.close).first);
      expect((opened, closed), (0, 1));
      await tester.tap(find.byType(NotificationHealthBanner).last);
      expect((opened, closed), (1, 1));
    }
  });

  test('réglage « Lancement » : Honor et Huawei seulement', () {
    expect(Device.isAppLaunchBrand('HONOR'), true);
    expect(Device.isAppLaunchBrand('HUAWEI'), true);
    expect(Device.isAppLaunchBrand('samsung'), false);
    expect(Device.isAppLaunchBrand(null), false);
  });

  group('notification envoyée à Android', () {
    Map<String, Object> prayer(String? raw, {bool silent = false}) =>
        PrayerNotifications.prayerEntry(
          id: 3,
          at: late,
          raw: raw,
          silent: silent,
          title: 't',
          body: 'b',
          stopLabel: 'Arrêter',
        );

    test('un adhan est joué par l\'app', () {
      final e = prayer('adhan_zahrani');
      expect(e['notice'], isNull);
      expect(e['raw'], 'adhan_zahrani');
      expect(e['at'], 1000);
    });

    test('les autres prières gardent le canal de leur son', () {
      expect(prayer('rappel_bip')['notice'], true);
      expect(prayer('rappel_bip')['channel'], 'prayer_rappel_bip');
      expect(prayer(null)['channel'], 'prayer_system');
      final silent = prayer('adhan_zahrani', silent: true);
      expect(silent['notice'], true);
      expect(silent['silent'], true);
      expect(silent['channel'], 'prayer_silent');
    });

    test('tout passe par le canal de messages sans type inconnu', () {
      const codec = StandardMethodCodec();
      for (final e in [prayer('adhan_zahrani'), prayer(null)]) {
        expect(
          codec
              .decodeMethodCall(
                codec.encodeMethodCall(MethodCall('replace', e)),
              )
              .arguments,
          e,
        );
      }
    });
  });
}
