import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/audio/tasmi3.dart';

void main() {
  // Mots de test sans voyelles (ce ne sont pas des versets).
  final words = ['قل', 'هو', 'الله', 'احد'];

  test('avance mot par mot', () {
    final t = Tasmi3Tracker(words)..feed(['قل', 'هو']);
    expect(t.cursor, 2);
    expect(t.errors, isEmpty);
  });

  test('ignore ce qui précède le premier mot', () {
    final t = Tasmi3Tracker(words)..feed(['بسم', 'قل', 'هو']);
    expect(t.cursor, 2);
    expect(t.errors, isEmpty);
  });

  test('mot faux : erreur sans avancer', () {
    final t = Tasmi3Tracker(words)..feed(['قل', 'ما']);
    expect(t.cursor, 1);
    expect(t.errors, {1});
    t.feed(['هو', 'الله', 'احد']);
    expect(t.done, isTrue);
    expect(t.correct, 3);
  });

  test('mot sauté', () {
    final t = Tasmi3Tracker(words)..feed(['قل', 'الله']);
    expect(t.cursor, 3);
    expect(t.errors, {1});
    expect(t.skipped, {1});
  });

  test('orthographe proche acceptée', () {
    expect(sameWord('الصلوه', 'الصلاه'), isTrue);
    expect(sameWord('قل', 'هو'), isFalse);
  });

  test('copie indépendante', () {
    final t = Tasmi3Tracker(words)..feed(['قل']);
    final c = t.copy()..feed(['هو']);
    expect(t.cursor, 1);
    expect(c.cursor, 2);
  });

  // Mots ordinaires (pas un verset) pour la reprise et l'arrêt sur faute.
  final more = ['كتاب', 'قلم', 'باب', 'شمس', 'قمر', 'نجم', 'بحر'];

  test('redire quelques mots en arrière n\'est pas une faute', () {
    final t = Tasmi3Tracker(more)..feed(['كتاب', 'قلم', 'باب', 'شمس']);
    t.feed(['باب', 'شمس', 'قمر']);
    expect(t.cursor, 5);
    expect(t.errors, isEmpty);
  });

  test('faute montrée : le mot reste en faute et on reprend après', () {
    final t = Tasmi3Tracker(more)..feed(['كتاب', 'قلم', 'جبل']);
    expect(t.errors, {2});
    expect(t.cursor, 2);
    t.reveal({2});
    expect(t.cursor, 3);
    expect(t.errors, {2});
    // L'élève redit le mot montré, puis continue.
    t.feed(['باب', 'شمس', 'قمر']);
    expect(t.cursor, 5);
    expect(t.errors, {2});
  });

  test('mot sauté montré : il n\'est plus caché', () {
    final t = Tasmi3Tracker(more)..feed(['كتاب', 'باب']);
    expect(t.skipped, {1});
    t.reveal({1});
    expect(t.skipped, isEmpty);
    expect(t.errors, {1});
    expect(t.cursor, 3);
  });

  group('comparaison à la pause (mode sans IA)', () {
    // Mots ordinaires, pas un texte coranique.
    final text = ['كتاب', 'قلم', 'باب', 'شمس', 'قمر', 'نجم', 'بحر'];

    test('morceau juste : tout est vert, on avance', () {
      final t = Tasmi3Tracker(text);
      expect(t.judge(['كتاب', 'قلم', 'باب']), isEmpty);
      expect(t.cursor, 3);
      expect(t.errors, isEmpty);
    });

    test('mot faux au milieu : rouge, et la suite est juste', () {
      final t = Tasmi3Tracker(text);
      expect(t.judge(['كتاب', 'ورق', 'باب', 'شمس']), {1});
      expect(t.cursor, 4);
    });

    test('mot oublié : rouge et montré', () {
      final t = Tasmi3Tracker(text);
      expect(t.judge(['كتاب', 'باب']), {1});
      expect(t.cursor, 3);
      expect(t.skipped, isEmpty);
    });

    test('ce qui précède et les mots en trop sont ignorés', () {
      final t = Tasmi3Tracker(text);
      expect(t.judge(['سلام', 'عليكم', 'كتاب', 'قلم', 'قلم', 'باب']), isEmpty);
      expect(t.cursor, 3);
    });

    test('mot faux à la fin du morceau : pas encore jugé', () {
      final t = Tasmi3Tracker(text);
      expect(t.judge(['كتاب', 'قلم', 'ورق']), isEmpty);
      expect(t.cursor, 2);
      // L'élève se reprend au morceau suivant.
      expect(t.judge(['باب', 'شمس']), isEmpty);
      expect(t.cursor, 4);
    });

    test('reprise de mots déjà récités au début du morceau', () {
      final t = Tasmi3Tracker(text)..judge(['كتاب', 'قلم', 'باب']);
      expect(t.judge(['قلم', 'باب', 'شمس', 'قمر']), isEmpty);
      expect(t.cursor, 5);
    });

    test('mot coupé en deux ou deux mots collés', () {
      final t = Tasmi3Tracker(text);
      expect(t.judge(['كت', 'اب', 'قلمباب', 'شمس']), isEmpty);
      expect(t.cursor, 4);
    });

    test('rien de reconnu : rien ne change', () {
      final t = Tasmi3Tracker(text);
      expect(t.judge(['ورق', 'حبر']), isEmpty);
      expect(t.cursor, 0);
      expect(t.started, isFalse);
    });

    test('fin du texte', () {
      final t = Tasmi3Tracker(text);
      t.judge(text);
      expect(t.done, isTrue);
      expect(t.errors, isEmpty);
    });
  });
}
