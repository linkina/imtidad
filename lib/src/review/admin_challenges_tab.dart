import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../challenges/challenge_control.dart';
import '../challenges/challenges.dart';
import '../challenges/challenges_screen.dart' show challengeName, challengeWhen;

/// Onglet Défis de l'écran Admin : un interrupteur par défi de l'app, pour
/// la fenêtre des jours blancs et pour les défis créés dans la console.
/// Le réglage vaut pour tout le monde (document Firestore
/// `config/challenges`, écrit seulement par l'admin).
class AdminChallengesTab extends StatefulWidget {
  const AdminChallengesTab({
    super.key,
    this.save = ChallengeControl.setEnabled,
  });

  /// Enregistrement (remplacé dans les tests).
  final Future<void> Function(String id, bool enabled, {bool custom}) save;

  @override
  State<AdminChallengesTab> createState() => _AdminChallengesTabState();
}

class _AdminChallengesTabState extends State<AdminChallengesTab> {
  /// Interrupteurs en cours d'enregistrement.
  final _saving = <String>{};

  @override
  void initState() {
    super.initState();
    refreshChallengeControl().catchError((_) {});
  }

  Future<void> _set(String id, bool enabled, {bool custom = false}) async {
    final messenger = ScaffoldMessenger.of(context);
    final error = AppLocalizations.of(context).adminChallengesError;
    setState(() => _saving.add(id));
    try {
      await widget.save(id, enabled, custom: custom);
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(error)));
    } finally {
      if (mounted) setState(() => _saving.remove(id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: challengeControl,
      builder: (context, _) {
        final data = challengeControl.data;
        bool on(String id) => data.builtin[id]?.enabled ?? true;
        Widget tile(
          String id,
          String title,
          String? subtitle,
          bool value, {
          bool custom = false,
        }) => SwitchListTile(
          title: Text(title),
          subtitle: subtitle == null ? null : Text(subtitle),
          value: value,
          secondary: _saving.contains(id)
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : null,
          onChanged: _saving.contains(id)
              ? null
              : (v) => _set(id, v, custom: custom),
        );
        return ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Text(
                l10n.adminChallengesHelp,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            for (final id in ChallengeId.values)
              tile(
                id.name,
                challengeName(l10n, id),
                challengeWhen(l10n, id),
                on(id.name),
              ),
            tile(
              ChallengeControl.whiteDaysId,
              l10n.whiteDaysPopupSetting,
              l10n.whiteDaysPopupSettingSub,
              on(ChallengeControl.whiteDaysId),
            ),
            if (data.custom.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                child: Text(
                  l10n.adminCustomChallenges,
                  style: theme.textTheme.titleSmall,
                ),
              ),
              for (final c in data.custom)
                tile(
                  c.id,
                  CustomChallenge.pick(c.title, lang),
                  null,
                  c.enabled,
                  custom: true,
                ),
            ],
          ],
        );
      },
    );
  }
}
