import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:imtidad/l10n/gen/app_localizations.dart';
import 'package:imtidad/src/audio/audio_downloads.dart';
import 'package:imtidad/src/audio/listen_flow.dart';
import 'package:imtidad/src/audio/recitation.dart';
import 'package:imtidad/src/audio/recitation_player.dart';
import 'package:imtidad/src/quran/quran_repository.dart';
import 'package:material_ui/material_ui.dart';

import 'quran/test_support.dart';

void main() {
  final text = loadQuran(hafsDocx);
  const reciter = Reciter(
    id: 't',
    nameAr: '',
    nameLatin: '',
    riwaya: Riwaya.hafs,
    urlPattern: 'https://exemple.org/{sss}{vvv}.mp3',
    credit: '',
  );
  late Directory dir;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('audio');
    AudioDownloads.instance.rootForTest = dir;
  });
  tearDown(() => dir.deleteSync(recursive: true));

  test('un fichier MP3 est reconnu, une page d\'erreur non', () {
    expect(AudioDownloads.looksLikeMp3([0x49, 0x44, 0x33, 4]), isTrue);
    expect(AudioDownloads.looksLikeMp3([0xFF, 0xFB, 0x90, 0]), isTrue);
    expect(AudioDownloads.looksLikeMp3('<!DO'.codeUnits), isFalse);
    expect(AudioDownloads.looksLikeMp3([]), isFalse);
    // Fichiers Warsh d'Al-Dosary (Al-Baqara) : 417 zéros avant la 1re trame.
    expect(
      AudioDownloads.looksLikeMp3([...List.filled(417, 0), 0xFF, 0xFB, 0x90]),
      isTrue,
    );
    expect(AudioDownloads.looksLikeMp3(List.filled(4096, 0)), isFalse);
  });

  test(
    'silence entre deux versets : un WAV valide de la bonne durée',
    () async {
      final wav = AudioDownloads.silenceWav(1000);
      expect(String.fromCharCodes(wav.sublist(0, 4)), 'RIFF');
      expect(String.fromCharCodes(wav.sublist(8, 12)), 'WAVE');
      expect(wav.length, 44 + 16000 * 2);
      expect(wav.skip(44).every((b) => b == 0), isTrue);
      final f = await AudioDownloads.instance.silenceFile(
        const Duration(seconds: 2),
      );
      expect(f.lengthSync(), 44 + 2 * 16000 * 2);
    },
  );

  test('raison courte d\'un échec de lecture', () {
    expect(
      RecitationPlayer.errorReason(PlayerException(0, 'Source error', null)),
      'code 0 : Source error',
    );
  });

  test('raison courte d\'un échec de téléchargement', () {
    expect(
      AudioDownloads.errorReason(const HttpException('HTTP 403')),
      'HTTP 403',
    );
    expect(
      AudioDownloads.errorReason(const FormatException('x')),
      'fichier invalide',
    );
    expect(AudioDownloads.userAgent, startsWith('Mozilla/5.0'));
  });

  test('sourates à télécharger avant d\'écouter', () async {
    final balad = text.suras[89];
    final from = text.indexOf(90, 3);
    final idx = [from, from + 1, from + 2];
    expect(
      (await AudioDownloads.instance.missingSuras(
        reciter,
        text,
        idx,
      )).map((s) => s.number),
      [90],
    );
    for (final v in balad.verses) {
      final f = await AudioDownloads.instance.fileFor(reciter, 90, v.number);
      await f.create(recursive: true);
    }
    expect(await AudioDownloads.instance.missingSuras(reciter, text, idx), []);
  });

  for (final locale in const [Locale('fr'), Locale('ar')]) {
    testWidgets('sans téléchargement, on propose de télécharger '
        '(${locale.languageCode})', (t) async {
      bool? started;
      final from = text.indexOf(90, 3);
      await t.pumpWidget(
        MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async => started = await startRecitation(
                  context,
                  PlaybackPlan(from: from, to: from + 2),
                  reciter,
                  text,
                ),
                child: const Text('play'),
              ),
            ),
          ),
        ),
      );
      await t.runAsync(() async {
        await t.tap(find.text('play'));
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await t.pumpAndSettle();
      final l10n = await AppLocalizations.delegate.load(locale);
      expect(find.text(l10n.audioNeedDownloadTitle), findsOneWidget);
      expect(find.text(l10n.audioDownloadAction), findsOneWidget);
      expect(find.text(l10n.audioDownloadQuran), findsOneWidget);
      await t.tap(find.text(l10n.cancel));
      await t.pumpAndSettle();
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await t.pump();
      expect(started, isFalse);
      expect(RecitationPlayer.instance.active, isFalse);
    });
  }
}
