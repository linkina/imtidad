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

  test('les mots permis avant une nouvelle sourate ne sont pas des fautes', () {
    final two = ['كتاب', 'قلم', 'باب', 'شمس'];
    final heard = ['كتاب', 'قلم', 'بحر', 'نجم', 'باب', 'شمس'];
    final t = Tasmi3Tracker(
      two,
      allowedBefore: {
        2: ['بحر', 'نجم'],
      },
    )..feed(heard);
    expect(t.errors, isEmpty);
    expect(t.done, isTrue);
    // Ailleurs, ces mots restent des fautes.
    final u = Tasmi3Tracker(two)..feed(heard);
    expect(u.errors, isNotEmpty);
    // Sans les dire, rien ne change.
    final v = Tasmi3Tracker(
      two,
      allowedBefore: {
        2: ['بحر', 'نجم'],
      },
    )..feed(two);
    expect(v.errors, isEmpty);
  });

  test('mot faux puis bien redit : il redevient juste', () {
    final t = Tasmi3Tracker(more)..feed(['كتاب', 'قلم', 'جبل']);
    expect(t.errors, {2});
    t.retry.add(2);
    // Un nouvel essai raté ne fait pas une faute de plus.
    t.feed(['جبل', 'باب', 'شمس']);
    expect(t.errors, isEmpty);
    expect(t.cursor, 4);
    expect(t.correct, 4);
  });

  test('mot sauté puis redit, avec les mots qui suivent', () {
    final t = Tasmi3Tracker(more)..feed(['كتاب', 'باب']);
    t.retry.add(1);
    t.feed(['قلم', 'باب', 'شمس']);
    expect(t.errors, isEmpty);
    expect(t.skipped, isEmpty);
    expect(t.cursor, 4);
  });

  test('mot redit après avoir été montré : compté comme aidé', () {
    final t = Tasmi3Tracker(more)..feed(['كتاب', 'قلم', 'جبل']);
    t.retry.add(2);
    t.reveal({2});
    t.feed(['باب', 'شمس']);
    expect(t.errors, isEmpty);
    expect(t.hints, {2});
    expect(t.correct, 3);
  });

  test('tasmi3 IA : mot signalé oublié puis reconnu', () {
    final t = Tasmi3Tracker(more)
      ..heard(0)
      ..missed(1)
      ..heard(2);
    expect(t.errors, {1});
    t.heard(1);
    expect(t.errors, isEmpty);
    expect(t.skipped, isEmpty);
    expect(t.cursor, 3);
  });
}
