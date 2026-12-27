import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/app/app_review.dart';
import 'package:imtidad/src/app/share.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('imtidad/review-test');
  final start = DateTime(2027, 1, 1);
  var asks = 0;
  var fails = false;
  late AppReview review;

  setUp(() {
    asks = 0;
    fails = false;
    SharedPreferences.setMockInitialValues({});
    review = AppReview(
      channel: channel,
      supported: true,
      open: (_) async => true,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (fails) throw PlatformException(code: 'review');
          asks++;
          return null;
        });
  });

  Future<int> open({int khatmas = 0, int days = 0, int after = 0}) async {
    await review.maybeAsk(
      khatmas: khatmas,
      activeDays: days,
      now: start.add(Duration(days: after)),
    );
    return asks;
  }

  test('30 jours actifs : une seule demande', () async {
    expect(await open(days: 29), 0);
    expect(await open(days: 30, after: 1), 1);
    expect(await open(days: 31, after: 2), 1);
    expect(await open(days: 200, after: 300), 1);
  });

  test('après une khatma, mais pas pour celles finies avant', () async {
    expect(await open(khatmas: 3), 0);
    expect(await open(khatmas: 4, after: 1), 1);
    expect(await open(khatmas: 4, after: 200), 1);
  });

  test('quatre mois au moins entre deux demandes', () async {
    await open();
    expect(await open(khatmas: 1), 1);
    // Khatma et 30 jours trop tôt : rien, et la khatma n'est pas gardée.
    expect(await open(khatmas: 2, after: 60), 1);
    expect(await open(khatmas: 2, after: 130), 1);
    expect(await open(khatmas: 3, after: 131), 2);
    // Les 30 jours, eux, attendent la fin du délai.
    expect(await open(khatmas: 3, days: 30, after: 140), 2);
    expect(await open(khatmas: 3, days: 40, after: 252), 3);
  });

  test('échec de Google Play : redemandé à la prochaine ouverture', () async {
    await open();
    fails = true;
    expect(await open(khatmas: 1), 0);
    fails = false;
    expect(await open(khatmas: 1, after: 1), 1);
  });

  test('« Noter l\'app » ouvre Google Play et arrête les demandes', () async {
    String? url;
    review = AppReview(
      channel: channel,
      supported: true,
      open: (u) async {
        url = u;
        return true;
      },
    );
    await review.openStore();
    expect(url, appShareUrl);
    expect(await open(days: 30), 0);
  });

  test('page Google Play pas ouverte : on pourra encore demander', () async {
    review = AppReview(
      channel: channel,
      supported: true,
      open: (_) async => false,
    );
    await review.openStore();
    expect(await open(days: 30), 1);
  });

  test('rien hors d\'Android', () async {
    review = AppReview(channel: channel, supported: false);
    expect(await open(days: 30), 0);
  });
}
