import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/challenges/challenge_art.dart';
import 'package:imtidad/src/challenges/challenges.dart';
import 'package:imtidad/src/challenges/challenges_screen.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('défis terminés à la fin, ordre gardé', () {
    final ids = [
      ChallengeId.kahf,
      ChallengeId.mulk,
      ChallengeId.salawat,
      ChallengeId.kursi,
    ];
    final done = {ChallengeId.kahf, ChallengeId.salawat};
    expect(doneLast(ids, done.contains), [
      ChallengeId.mulk,
      ChallengeId.kursi,
      ChallengeId.kahf,
      ChallengeId.salawat,
    ]);
  });

  test('chaque défi a une illustration et un fond doux', () {
    for (final id in ChallengeId.values) {
      challengeArt(id);
      final c = challengeColors(id);
      expect(c, hasLength(2));
      // Assez foncé pour du texte blanc.
      expect(c[0].computeLuminance(), lessThan(0.25));
    }
  });

  testWidgets('les illustrations se dessinent', (tester) async {
    for (final art in ChallengeArt.values) {
      for (final rtl in [false, true]) {
        await tester.pumpWidget(
          Center(
            child: SizedBox(
              width: 260,
              height: 150,
              child: CustomPaint(painter: ChallengeArtPainter(art, rtl: rtl)),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
      }
    }
  });
}
