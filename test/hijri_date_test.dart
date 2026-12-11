import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/app/hijri_date.dart';

void main() {
  test('date hégirienne dans les trois langues, avec ajustement', () {
    final d = DateTime(2026, 12, 11);
    final fr = hijriDateLabel(d, 'fr', 0);
    expect(fr, endsWith(' H'));
    expect(hijriDateLabel(d, 'en', 0), endsWith(' AH'));
    expect(hijriDateLabel(d, 'ar', 0), endsWith(' هـ'));
    // Un jour d'ajustement = la date du lendemain.
    expect(
      hijriDateLabel(d, 'fr', 1),
      hijriDateLabel(d.add(const Duration(days: 1)), 'fr', 0),
    );
  });
}
