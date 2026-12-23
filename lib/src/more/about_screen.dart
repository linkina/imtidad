import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../legal/legal_links.dart';
import '../review/review_progress.dart';
import '../review/tester_code_dialog.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        // Accès discret des testeurs : appui long sur le titre pour saisir
        // le code donné par l'admin (rien n'est affiché aux autres).
        title: GestureDetector(
          onLongPress: reviewProgress.isTester
              ? null
              : () => enterTesterCode(context),
          child: Text(l10n.aboutSources),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(l10n.aboutText),
          const SizedBox(height: 12),
          const SelectableText('https://qurancomplex.gov.sa'),
          const SizedBox(height: 16),
          Text(l10n.aboutTanzil),
          const SizedBox(height: 12),
          Text(l10n.aboutGeo),
          const SizedBox(height: 12),
          const SelectableText('https://tanzil.net'),
          const SizedBox(height: 16),
          Text(l10n.aboutSimilar),
          const SizedBox(height: 12),
          const SelectableText(
            'https://github.com/Waqar144/Quran_Mutashabihat_Data',
          ),
          const SizedBox(height: 16),
          Text(l10n.aboutTafsir),
          const SizedBox(height: 12),
          const SelectableText('https://tafsir.net'),
          const SelectableText('https://quranenc.com'),
          const SelectableText('https://creativecommons.org/licenses/by/4.0/'),
          const SizedBox(height: 16),
          Text(l10n.aboutAudio),
          const SizedBox(height: 16),
          Text(l10n.aboutTasmi3Ai),
          const SizedBox(height: 12),
          const SelectableText('https://github.com/Iam-Muslim/ReciteQuran'),
          const SizedBox(height: 16),
          Text(l10n.aboutAdhkar),
          const SizedBox(height: 12),
          const SelectableText(
            'https://github.com/Seen-Arabic/Morning-And-Evening-Adhkar-DB',
          ),
          const Divider(height: 32),
          Text(l10n.aboutPrivacy),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () => openLink(privacyUrl(langOf(context))),
              icon: const Icon(Icons.privacy_tip_outlined),
              label: Text(l10n.privacyPolicy),
            ),
          ),
        ],
      ),
    );
  }
}
