import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/audio/recitation.dart';
import 'package:imtidad/src/quran/quran_repository.dart';

void main() {
  test('ordre de lecture avec répétitions', () {
    const plan = PlaybackPlan(from: 10, to: 12, verseRepeat: 2, rangeRepeat: 2);
    expect(plan.sequence, [10, 10, 11, 11, 12, 12, 10, 10, 11, 11, 12, 12]);
    expect(const PlaybackPlan(from: 5, to: 5).sequence, [5]);
  });

  test('adresse d\'un verset', () {
    const r = Reciter(
      id: 't',
      nameAr: '',
      nameLatin: '',
      riwaya: Riwaya.hafs,
      urlPattern: 'https://exemple.org/{sss}{vvv}.mp3',
      credit: '',
    );
    expect(r.verseUrl(2, 255).toString(), 'https://exemple.org/002255.mp3');
  });
}
