import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/quran/quran_repository.dart';
import 'package:imtidad/src/review/review_progress.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('sourates validées et position, séparées par riwaya', () async {
    SharedPreferences.setMockInitialValues({});
    final p = await ReviewProgress.open();
    expect(p.validated(Riwaya.hafs), isEmpty);
    expect(p.position(Riwaya.hafs), isNull);

    await p.setValidated(Riwaya.hafs, 1, true);
    await p.setValidated(Riwaya.hafs, 2, true);
    await p.setPosition(Riwaya.hafs, 3, 15);
    await p.setValidated(Riwaya.hafs, 2, false);

    expect(p.validated(Riwaya.hafs), {1});
    expect(p.position(Riwaya.hafs)?.sura, 3);
    expect(p.position(Riwaya.hafs)?.verse, 15);
    expect(p.validated(Riwaya.warsh), isEmpty);

    // Les données restent après réouverture.
    final again = await ReviewProgress.open();
    expect(again.isValidated(Riwaya.hafs, 1), isTrue);
  });

  test('partie testeur cachée par défaut, gardée une fois accordée', () async {
    SharedPreferences.setMockInitialValues({});
    final p = await ReviewProgress.open();
    expect(p.isTester, isFalse);
    var notified = 0;
    p.addListener(() => notified++);
    await p.setTester(true);
    await p.setTester(true);
    expect(notified, 1);
    expect((await ReviewProgress.open()).isTester, isTrue);
    await p.setTester(false);
    expect(p.isTester, isFalse);
  });
}
