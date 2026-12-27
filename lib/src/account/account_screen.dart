import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/popup.dart';
import '../app/theme.dart';
import '../backup/backup_card.dart';
import '../backup/cloud_backup.dart';
import '../legal/legal_links.dart';
import 'account_service.dart';

/// Relie le compte invité à Google, avec les messages et la question
/// « passer sur ce compte » si besoin. Renvoie true une fois connecté.
Future<bool> connectGoogle(BuildContext context) =>
    _connect(context, account.linkGoogle);

/// Pareil avec Apple (iPhone).
Future<bool> connectApple(BuildContext context) =>
    _connect(context, account.linkApple);

Future<bool> _connect(
  BuildContext context,
  Future<LinkOutcome> Function() link,
) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  void say(String s) => messenger?.showSnackBar(SnackBar(content: Text(s)));
  switch (await link()) {
    case LinkOutcome.linked:
      say(l10n.accountLinkedDone);
      if (context.mounted) await offerRestore(context);
      return true;
    case LinkOutcome.cancelled:
      // Google renvoie aussi « annulé » quand il refuse la configuration
      // (empreinte, client OAuth) : on montre alors le détail.
      if (account.lastCancelLooksLikeError) {
        say('${l10n.accountError}\n(${account.lastError})');
      }
      return false;
    case LinkOutcome.unavailable:
      say(l10n.accountUnavailable);
      return false;
    case LinkOutcome.failed:
      final detail = account.lastError;
      say(
        detail == null ? l10n.accountError : '${l10n.accountError}\n($detail)',
      );
      return false;
    case LinkOutcome.alreadyUsed:
      if (!context.mounted) return false;
      final ok = await showPopupConfirm(
        context,
        icon: Icons.switch_account_outlined,
        text: l10n.accountAlreadyUsed,
        action: l10n.accountSwitch,
      );
      if (!ok) {
        account.dropPending();
        return false;
      }
      final switched = await account.switchToPending();
      if (!switched) say(l10n.accountError);
      if (switched && context.mounted) await offerRestore(context);
      return switched;
  }
}

/// Boutons « Continuer avec Google » et, sur iPhone, « Continuer avec
/// Apple ».
class AccountButtons extends StatefulWidget {
  const AccountButtons({super.key, this.onDone, this.style});

  final VoidCallback? onDone;
  final ButtonStyle? style;

  @override
  State<AccountButtons> createState() => _AccountButtonsState();
}

class _AccountButtonsState extends State<AccountButtons> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    Widget button(
      String label,
      IconData icon,
      Future<bool> Function(BuildContext context) connect,
    ) => OutlinedButton.icon(
      style: widget.style,
      onPressed: _busy
          ? null
          : () async {
              setState(() => _busy = true);
              final ok = await connect(context);
              if (mounted) setState(() => _busy = false);
              if (ok) widget.onDone?.call();
            },
      icon: _busy
          ? const SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Icon(icon),
      label: Text(label),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (account.appleAvailable) ...[
          button(l10n.setupApple, Icons.apple, connectApple),
          const SizedBox(height: 12),
        ],
        button(l10n.setupGoogle, Icons.login, connectGoogle),
      ],
    );
  }
}

/// Page « Compte » du menu.
class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  bool _deleting = false;

  @override
  void initState() {
    super.initState();
    account.start();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.accountTitle)),
      body: ListenableBuilder(
        listenable: account,
        builder: (context, _) {
          final linked = account.isLinked;
          final photo = account.photoUrl;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 26,
                            backgroundColor: SectionColors.groups.withValues(
                              alpha: 0.18,
                            ),
                            foregroundImage: linked && photo != null
                                ? NetworkImage(photo)
                                : null,
                            child: Icon(
                              linked
                                  ? Icons.verified_user
                                  : Icons.person_outline,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  linked
                                      ? (account.displayName ??
                                            l10n.accountLinkedTitle)
                                      : l10n.accountGuest,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                if (linked && account.email != null)
                                  Text(
                                    account.email!,
                                    textDirection: TextDirection.ltr,
                                  ),
                                if (linked)
                                  Text(
                                    l10n.accountLinkedTitle,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: SectionColors.wird,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      if (!linked) ...[
                        Text(l10n.accountGuestHelp),
                        const SizedBox(height: 16),
                        account.available
                            ? const AccountButtons()
                            : OutlinedButton.icon(
                                onPressed: null,
                                icon: const Icon(Icons.login),
                                label: Text(l10n.accountUnavailable),
                              ),
                      ] else
                        TextButton.icon(
                          onPressed: () => _signOut(context),
                          icon: const Icon(Icons.logout),
                          label: Text(l10n.accountSignOut),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const BackupCard(),
              const SizedBox(height: 12),
              Text(l10n.accountLocalNote, style: theme.textTheme.bodySmall),
              const SizedBox(height: 24),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.privacy_tip_outlined),
                title: Text(l10n.privacyPolicy),
                trailing: const Icon(Icons.open_in_new, size: 18),
                onTap: () => openLink(privacyUrl(langOf(context))),
              ),
              const Divider(),
              const SizedBox(height: 8),
              Text(
                l10n.accountDeleteTitle,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(l10n.accountDeleteHelp, style: theme.textTheme.bodySmall),
              const SizedBox(height: 8),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: theme.colorScheme.error,
                  ),
                  onPressed: _deleting ? null : () => _delete(context),
                  icon: _deleting
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.delete_forever_outlined),
                  label: Text(l10n.accountDeleteTitle),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _signOut(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showPopupConfirm(
      context,
      icon: Icons.logout_rounded,
      danger: true,
      text: l10n.accountSignOutConfirm,
      action: l10n.accountSignOut,
    );
    if (!ok) return;
    await cloudBackup?.forget();
    await account.signOut();
  }

  Future<void> _delete(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final linked = account.isLinked;
    final ok =
        await showDialog<bool>(
          context: context,
          builder: (context) => PopupDialog(
            icon: Icons.delete_outline,
            danger: true,
            title: Text(l10n.accountDeleteTitle),
            content: Text(
              linked
                  ? '${l10n.accountDeleteConfirm}\n\n${l10n.accountDeleteGoogleNote}'
                  : l10n.accountDeleteConfirm,
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(l10n.cancel),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.error,
                  foregroundColor: Theme.of(context).colorScheme.onError,
                ),
                onPressed: () => Navigator.pop(context, true),
                child: Text(l10n.accountDeleteAction),
              ),
            ],
          ),
        ) ??
        false;
    if (!ok) return;
    setState(() => _deleting = true);
    final outcome = await account.deleteAccount();
    if (mounted) setState(() => _deleting = false);
    switch (outcome) {
      case DeleteOutcome.deleted:
        await cloudBackup?.forget();
        messenger.showSnackBar(SnackBar(content: Text(l10n.accountDeleteDone)));
      case DeleteOutcome.cancelled:
        break;
      case DeleteOutcome.failed:
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.accountDeleteError)),
        );
    }
  }
}
