import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/app/hijri_date.dart';
import 'package:material_ui/material_ui.dart';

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

  test('date hégirienne en arabe : chiffres 0-9', () {
    final label = hijriDateLabel(DateTime(2026, 12, 11), 'ar', 0);
    expect(label, matches(RegExp(r'^[0-9]{1,2} .+ [0-9]{4} هـ$')));
  });

  test('aucun chiffre indien dans les textes traduits', () {
    for (final lang in ['ar', 'fr', 'en']) {
      final arb = File('lib/l10n/app_$lang.arb').readAsStringSync();
      expect(_indianDigits.hasMatch(arb), isFalse, reason: lang);
    }
  });

  testWidgets('choix de date et heure en arabe : chiffres 0-9', (t) async {
    useArabicDigitsInDates();
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Builder(
          builder: (context) => Column(
            children: [
              Text(const TimeOfDay(hour: 17, minute: 45).format(context)),
              Expanded(
                child: DatePickerDialog(
                  initialDate: DateTime(2026, 12, 23),
                  firstDate: DateTime(2026),
                  lastDate: DateTime(2027),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('23'), findsOneWidget);
    expect(find.textContaining('2026'), findsWidgets);
    expect(find.textContaining('45'), findsOneWidget);
    expect(find.textContaining(_indianDigits), findsNothing);
  });
}

final _indianDigits = RegExp('[\u0660-\u0669\u06F0-\u06F9]');
