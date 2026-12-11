import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/settings.dart';
import '../app/theme.dart';
import '../quran/sura_list_screen.dart';

/// Accueil provisoire : la prochaine prière et le résumé du jour arrivent
/// avec le lot « Accueil + prières ».
class HomeTab extends StatelessWidget {
  const HomeTab({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          l10n.homeWelcome,
          style: theme.textTheme.headlineMedium?.copyWith(
            color: ImtidadColors.emerald,
          ),
        ),
        Text(l10n.homeSubtitle, style: theme.textTheme.titleMedium),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(l10n.comingSoon),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.auto_stories),
            title: Text(l10n.fullQuran),
            subtitle: Text(l10n.readQuranHint),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => SuraListScreen(riwaya: appSettings.riwaya),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
