import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_support.dart';

/// Empreintes : chaque fichier importé doit être identique, octet pour octet,
/// à ce qui a été téléchargé depuis la source officielle.
void main() {
  final sources =
      (readJson('tool/quran_import/sources.json')['sources'] as List)
          .cast<Map<String, dynamic>>();
  final manifest = (readJson('third_party/MANIFEST.json')['sources'] as List)
      .cast<Map<String, dynamic>>();

  test('le manifeste couvre toutes les sources', () {
    expect(
      manifest.map((e) => e['id']).toList(),
      sources.map((e) => e['id']).toList(),
    );
  });

  for (final src in sources) {
    final id = src['id'] as String;
    final entry = manifest.firstWhere((e) => e['id'] == id);

    test('$id : fichier téléchargé conforme au manifeste', () {
      final digest = sha256.convert(readBytes(src['dest'] as String));
      expect(digest.toString(), entry['sha256']);
      expect(entry['url'], src['url']);
    });

    final published = src['sha256'] as String?;
    if (published != null) {
      test('$id : empreinte identique à celle publiée par le Complexe', () {
        final digest = sha256.convert(readBytes(src['dest'] as String));
        expect(digest.toString(), published.toLowerCase());
      });
    }

    final install = (src['install'] as Map?)?.cast<String, String>();
    if (install != null) {
      test('$id : fichiers de l\'app identiques à ceux de l\'archive', () {
        final archive = ZipDecoder().decodeBytes(
          readBytes(src['dest'] as String),
        );
        final files = (entry['files'] as List).cast<Map<String, dynamic>>();
        expect(files.length, install.length);
        install.forEach((member, path) {
          final fromZip = sha256.convert(archive.findFile(member)!.content);
          final inApp = sha256.convert(readBytes(path));
          expect(inApp, fromZip, reason: path);
          final recorded = files.firstWhere((f) => f['path'] == path);
          expect(inApp.toString(), recorded['sha256'], reason: path);
        });
      });
    }
  }
}
