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
}
