import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../account/account_service.dart';
import '../app/hijri_date.dart' show latinDigits;
import '../storage/local_stores.dart';
import '../wird/wird_store.dart';
import 'backup_service.dart';
import 'cloud_backup.dart';

String _when(BuildContext context, DateTime d) {
  final lang = Localizations.localeOf(context).languageCode;
  return latinDigits(DateFormat.yMMMd(lang).add_Hm().format(d.toLocal()));
}

/// Carte « Sauvegarde en ligne » de l'écran Compte.
class BackupCard extends StatefulWidget {
  const BackupCard({super.key});

  @override
  State<BackupCard> createState() => _BackupCardState();
}

class _BackupCardState extends State<BackupCard> {
  CloudBackup? _backup;
  String? _uid;
  bool _offline = false;

  @override
  void initState() {
    super.initState();
    account.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    account.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final backup = await ensureCloudBackup(localDatabase);
    if (!mounted) return;
    final uid = googleUid();
    setState(() {
      _backup = backup;
      _offline = backup == null;
      _uid = uid;
    });
    if (backup != null && uid != null) await backup.refresh(uid);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final backup = _backup;
    final uid = _uid;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: backup == null
            ? _Header(
                text: _offline ? l10n.backupOffline : l10n.backupGoogleNeeded,
              )
            : ListenableBuilder(
                listenable: backup,
                builder: (context, _) {
                  if (uid == null) {
                    return _Header(text: l10n.backupGoogleNeeded);
                  }
                  final info = backup.info;
                  final owner = backup.isOwner(uid);
                  final String status;
                  if (!backup.infoLoaded) {
                    status = l10n.backupChecking;
                  } else if (info == null) {
                    status = l10n.backupNone;
                  } else if (owner) {
                    status = l10n.backupLast(_when(context, info.savedAt));
                  } else {
                    status = l10n.backupExists(_when(context, info.savedAt));
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _Header(text: status),
                      const SizedBox(height: 4),
                      Text(
                        l10n.backupAutoNote,
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilledButton.tonalIcon(
                            onPressed: backup.busy
                                ? null
                                : () => _backupNow(context, backup, uid),
                            icon: backup.busy
                                ? const SizedBox.square(
                                    dimension: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.cloud_upload_outlined),
                            label: Text(l10n.backupNow),
                          ),
                          OutlinedButton.icon(
                            onPressed: backup.busy || info == null
                                ? null
                                : () => confirmRestore(context, backup, uid),
                            icon: const Icon(Icons.cloud_download_outlined),
                            label: Text(l10n.backupRestore),
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
      ),
    );
  }

  Future<void> _backupNow(
    BuildContext context,
    CloudBackup backup,
    String uid,
  ) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final info = backup.info;
    if (info != null && !backup.isOwner(uid)) {
      final ok = await _confirm(
        context,
        l10n.backupReplaceConfirm(_when(context, info.savedAt)),
        l10n.backupNow,
      );
      if (!ok) return;
    }
    final outcome = await backup.backupNow(uid);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          outcome == BackupOutcome.done ? l10n.backupDone : l10n.backupError,
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.cloud_outlined),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.backupTitle,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(text),
            ],
          ),
        ),
      ],
    );
  }
}

Future<bool> _confirm(BuildContext context, String text, String action) async {
  final l10n = AppLocalizations.of(context);
  return await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          content: Text(text),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;
}

/// Demande confirmation, restaure, puis reconstruit l'app avec les données
/// restaurées.
Future<void> confirmRestore(
  BuildContext context,
  CloudBackup backup,
  String uid,
) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final info = backup.info;
  if (info == null) return;
  final ok = await _confirm(
    context,
    l10n.backupRestoreConfirm(_when(context, info.savedAt)),
    l10n.backupRestore,
  );
  if (!ok) return;
  final outcome = await backup.restore(uid);
  if (outcome != RestoreOutcome.done) {
    messenger.showSnackBar(SnackBar(content: Text(l10n.backupRestoreError)));
    return;
  }
  if (context.mounted) {
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(l10n.backupRestoreDone),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.ok),
          ),
        ],
      ),
    );
  }
  await reloadLocalStores();
  await refreshKhatmaPlan().catchError((_) {});
}

/// Juste après la connexion Google : si ce compte a une sauvegarde en ligne
/// que ce téléphone n'a pas encore utilisée, proposer de la restaurer.
Future<void> offerRestore(BuildContext context) async {
  final backup = await ensureCloudBackup(localDatabase);
  final uid = googleUid();
  if (backup == null || uid == null || backup.isOwner(uid)) return;
  await backup.refresh(uid);
  if (backup.info == null || !context.mounted) return;
  await confirmRestore(context, backup, uid);
}
