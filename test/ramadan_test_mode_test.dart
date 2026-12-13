import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/ramadan/ramadan_test_mode.dart';
import 'package:imtidad/src/ramadan/ramadan_wird.dart';
import 'package:imtidad/src/siyam/siyam_store.dart';

void main() {
  tearDown(() => hijriTestShiftDays = 0);

  test('le décalage tombe sur le jour demandé du prochain Ramadan', () {
    final today = DateTime(2026, 12, 13);
    for (final day in ramadanTestDays) {
      final shift = ramadanTestShift(day, today, (d) {
        final h = realHijriOf(d, 0);
        return (hMonth: h.hMonth, hDay: h.hDay);
      });
      expect(shift, isNotNull);
      hijriTestShiftDays = shift!;
      final period = ramadanPeriod(DateTime(2026, 12, 13, 10), 0);
      expect(period, isNotNull);
      expect(period!.day, day);
      expect(hijriOf(today, 0).hMonth, 9);
    }
  });

  test('sans test, rien ne change', () {
    final d = DateTime(2026, 12, 13);
    expect(hijriOf(d, 0).hDay, realHijriOf(d, 0).hDay);
    expect(ramadanPeriod(d, 0), isNull);
  });
}
