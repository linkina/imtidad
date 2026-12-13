import 'package:flutter_test/flutter_test.dart';
import 'package:imtidad/src/audio/speech_locale.dart';

void main() {
  test("l'arabe est demandé même s'il manque à la liste du téléphone", () {
    // Android 13+ : liste des seules langues hors ligne, ou liste vide.
    expect(pickArabicLocale(const []), 'ar-SA');
    expect(pickArabicLocale(const ['fr-FR', 'en-US']), 'ar-SA');
  });

  test("variante d'arabe choisie dans la liste", () {
    expect(pickArabicLocale(const ['fr-FR', 'ar-MA', 'ar-SA']), 'ar-SA');
    expect(pickArabicLocale(const ['ar_SA']), 'ar_SA');
    expect(pickArabicLocale(const ['fr-FR', 'ar-MA']), 'ar-MA');
    expect(pickArabicLocale(const ['AR-EG']), 'AR-EG');
  });

  test('seules les erreurs de langue arrêtent la détection', () {
    expect(isLanguageError('error_language_not_supported'), isTrue);
    expect(isLanguageError('error_language_unavailable'), isTrue);
    expect(isLanguageError('error_no_match'), isFalse);
    expect(isLanguageError('error_network'), isFalse);
  });
}
