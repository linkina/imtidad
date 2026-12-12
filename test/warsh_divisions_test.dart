import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/quran/divisions.dart';
import 'package:imtidad/src/quran/quran_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'Warsh : 480 huitièmes, positions vérifiées sur le mushaf imprimé',
    () async {
      final text = await QuranRepository().load(Riwaya.warsh);
      final d = (await QuranDivisions.load(Riwaya.warsh, text))!;
      final e = d.eighthStarts!;
      expect(e.length, 480);
      expect(e.first, 0);
      for (var i = 1; i < 480; i++) {
        expect(e[i], greaterThan(e[i - 1]));
      }
      // Rang (0 à 7) du huitième dans son hizb, et numéro du hizb.
      (int, int) at(int sura, int verse) {
        final k = e.indexOf(text.indexOf(sura, verse));
        expect(k, isNot(-1), reason: '$sura:$verse');
        return (k ~/ 8 + 1, k % 8);
      }

      // Relevés de Sarah (12/12/2026).
      expect(at(75, 1), (58, 4)); // nisf du hizb 58
      expect(at(87, 1).$2, 0); // début de hizb
      expect(at(90, 1).$2 % 2, 0); // début de rubʿ
      expect(at(82, 1).$2, 4); // nisf
      expect(at(94, 1).$2, 4); // nisf
      for (final s in [76, 81, 92, 98, 106]) {
        expect(at(s, 1).$2 % 2, 1, reason: 'thumn $s'); // thumn seul
      }
      expect(at(2, 225), isNotNull);
      expect(e.contains(text.indexOf(2, 226)), isFalse);
      expect(e.contains(text.indexOf(7, 199)), isTrue);
      expect(e.contains(text.indexOf(7, 200)), isFalse);
      // Hizb et juz'.
      expect(d.hizbStarts.length, 60);
      expect(d.juzOf(text.indexOf(114, 1)), 30);
      expect(d.hizbOf(text.indexOf(1, 1)), 1);
    },
  );
}
