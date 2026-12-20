import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/settings.dart';
import '../shell/sections.dart';

/// « Mes sections » : les sections qui ont leur onglet en bas de l'écran.
/// Les autres restent dans « Plus », sans rappel.
class SectionsScreen extends StatelessWidget {
  const SectionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.mySections)),
      body: ListenableBuilder(
        listenable: appSettings,
        builder: (context, _) => ListView(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Text(
                l10n.mySectionsBody,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            for (final s in AppSection.values)
              SwitchListTile(
                secondary: Icon(
                  sectionIcon(s, selected: true),
                  color: sectionColor(s),
                ),
                title: Text(sectionLabel(l10n, s)),
                subtitle: Text(sectionDescription(l10n, s)),
                value: appSettings.shows(s),
                onChanged: (v) => setSectionShown(s, v),
              ),
          ],
        ),
      ),
    );
  }
}
