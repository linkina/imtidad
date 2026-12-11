import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/firebase/review_sync.dart';
import 'package:imtidad/src/quran/quran_repository.dart';

void main() {
  test('lecture d\'une fiche testeur', () {
    final t = TesterSummary.fromMap({
      'name': 'Amina',
      'hafs': {
        'validated': [1, 2, 114],
        'position': '3:12',
      },
    });
    expect(t.name, 'Amina');
    expect(t.validated[Riwaya.hafs], {1, 2, 114});
    expect(t.position[Riwaya.hafs], '3:12');
    expect(t.validated[Riwaya.warsh], isEmpty);
    expect(t.position[Riwaya.warsh], isNull);
  });
}
