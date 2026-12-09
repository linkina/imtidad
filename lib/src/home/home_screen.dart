import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/theme.dart';
import '../firebase/review_sync.dart';
import '../quran/quran_repository.dart';
import '../review/admin_screen.dart';
import '../quran/sura_list_screen.dart';

/// Écran d'accueil provisoire de l'étape 1.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        // Le nom « امتداد » s'affiche en or dans l'en-tête, quelle que soit la langue.
        title: const Text(
          'امتداد',
          textDirection: TextDirection.rtl,
          style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
        ),
        actions: [
          if (ReviewSync.instance != null)
            FutureBuilder<bool>(
              future: ReviewSync.instance!.isAdmin(),
              builder: (context, snap) => snap.data == true
                  ? IconButton(
                      icon: const Icon(Icons.admin_panel_settings),
                      tooltip: l10n.adminTitle,
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const AdminScreen(),
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
        ],
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsetsDirectional.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l10n.homeWelcome,
                style: Theme.of(context).textTheme.headlineMedium
                    ?.copyWith(color: ImtidadColors.emerald),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.homeSubtitle,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 24),
              Text(l10n.comingSoon, textAlign: TextAlign.center),
              const SizedBox(height: 32),
              Text(
                l10n.readQuranTitle,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(l10n.readQuranHint, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                children: [
                  for (final (riwaya, label) in [
                    (Riwaya.hafs, l10n.riwayaHafs),
                    (Riwaya.warsh, l10n.riwayaWarsh),
                  ])
                    FilledButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => SuraListScreen(riwaya: riwaya),
                        ),
                      ),
                      child: Text(label),
                    ),
                ],
              ),
              if (ReviewSync.instance != null) ...[
                const SizedBox(height: 32),
                SelectableText(
                  l10n.testerId(ReviewSync.instance!.uid),
                  style: Theme.of(context).textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
