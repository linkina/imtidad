import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/l10n/gen/app_localizations.dart';
import 'package:imtidad/src/app/popup.dart';
import 'package:imtidad/src/app/theme.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(String lang, WidgetBuilder home) => MaterialApp(
  locale: Locale(lang),
  theme: buildLightTheme(),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: Builder(builder: home)),
);

void main() {
  test('la question devient le titre, le reste le texte', () {
    expect(splitQuestion('Quitter ce cercle ?'), ('Quitter ce cercle ?', null));
    expect(splitQuestion('Supprimer ? C\'est définitif.'), (
      'Supprimer ?',
      'C\'est définitif.',
    ));
    expect(splitQuestion('حذف؟ نهائي.'), ('حذف؟', 'نهائي.'));
    expect(splitQuestion('Sans question.'), (null, 'Sans question.'));
    final long = '${'a' * 80} ? b';
    expect(splitQuestion(long), (null, long));
  });

  testWidgets('confirmation : action, Annuler, ou fermée sans réponse', (
    tester,
  ) async {
    final answers = <bool>[];
    await tester.pumpWidget(
      _app(
        'fr',
        (context) => TextButton(
          onPressed: () async => answers.add(
            await showPopupConfirm(
              context,
              icon: Icons.delete_outline,
              danger: true,
              text: 'Supprimer ? C\'est définitif.',
              action: 'Supprimer',
            ),
          ),
          child: const Text('go'),
        ),
      ),
    );
    Future<void> open() async {
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
    }

    await open();
    // Le bouton principal est au-dessus d'Annuler.
    expect(
      tester.getCenter(find.text('Supprimer')).dy,
      lessThan(tester.getCenter(find.text('Annuler')).dy),
    );
    await tester.tap(find.text('Supprimer'));
    await tester.pumpAndSettle();
    await open();
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    await open();
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(answers, [true, false, false]);
  });

  for (final (size, keyboard) in const [
    (Size(320, 568), 260.0),
    (Size(640, 340), 0.0),
    (Size(393, 851), 0.0),
  ]) {
    testWidgets('un long contenu tient à l\'écran ($size, clavier $keyboard)', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _app(
          'ar',
          (_) => PopupDialog(
            icon: Icons.edit,
            title: const Text('عنوان'),
            content: Column(
              children: [for (var i = 0; i < 20; i++) const TextField()],
            ),
            actions: [
              TextButton(onPressed: () {}, child: const Text('إلغاء')),
              FilledButton(onPressed: () {}, child: const Text('موافق')),
            ],
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('موافق'));
      await tester.pump();
      expect(find.text('موافق').hitTestable(), findsOneWidget);
    });
  }

  testWidgets('la feuille du bas renvoie le choix', (tester) async {
    String? choice;
    await tester.pumpWidget(
      _app(
        'fr',
        (context) => TextButton(
          onPressed: () async => choice = await showPopupSheet<String>(
            context,
            icon: Icons.menu_book,
            title: 'Titre',
            builder: (context) => PopupGroup(
              children: [
                PopupAction(
                  icon: Icons.replay,
                  label: 'Refaire',
                  onTap: () => Navigator.pop(context, 'again'),
                ),
              ],
            ),
          ),
          child: const Text('go'),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(find.text('Titre'), findsOneWidget);
    await tester.tap(find.text('Refaire'));
    await tester.pumpAndSettle();
    expect(choice, 'again');
  });
}
