import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/theme.dart';
import 'account_service.dart';

/// Relie le compte invité à Google, avec les messages et la question
/// « passer sur ce compte » si besoin. Renvoie true une fois connecté.
Future<bool> connectGoogle(BuildContext context) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  void say(String s) => messenger?.showSnackBar(SnackBar(content: Text(s)));
  switch (await account.linkGoogle()) {
    case LinkOutcome.linked:
      say(l10n.accountLinkedDone);
      return true;
    case LinkOutcome.cancelled:
      return false;
    case LinkOutcome.unavailable:
      say(l10n.accountUnavailable);
      return false;
    case LinkOutcome.failed:
      say(l10n.accountError);
      return false;
    case LinkOutcome.alreadyUsed:
      if (!context.mounted) return false;
      final ok =
          await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              content: Text(l10n.accountAlreadyUsed),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: Text(l10n.cancel),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: Text(l10n.accountSwitch),
                ),
              ],
            ),
          ) ??
          false;
      if (!ok) {
        account.dropPending();
        return false;
      }
      final switched = await account.switchToPending();
      if (!switched) say(l10n.accountError);
      return switched;
  }
}

/// Bouton « Continuer avec Google ».
class GoogleButton extends StatefulWidget {
  const GoogleButton({super.key, this.onDone, this.style});

  final VoidCallback? onDone;
  final ButtonStyle? style;

  @override
  State<GoogleButton> createState() => _GoogleButtonState();
}

class _GoogleButtonState extends State<GoogleButton> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return OutlinedButton.icon(
      style: widget.style,
      onPressed: _busy
          ? null
          : () async {
              setState(() => _busy = true);
              final ok = await connectGoogle(context);
              if (mounted) setState(() => _busy = false);
              if (ok) widget.onDone?.call();
            },
      icon: _busy
          ? const SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.login),
      label: Text(l10n.setupGoogle),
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
          final google = account.isGoogle;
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
                            foregroundImage: google && photo != null
                                ? NetworkImage(photo)
                                : null,
                            child: Icon(
                              google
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
                                  google
                                      ? (account.displayName ??
                                            l10n.accountLinkedTitle)
                                      : l10n.accountGuest,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                if (google && account.email != null)
                                  Text(
                                    account.email!,
                                    textDirection: TextDirection.ltr,
                                  ),
                                if (google)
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
                      if (!google) ...[
                        Text(l10n.accountGuestHelp),
                        const SizedBox(height: 16),
                        account.available
                            ? const GoogleButton()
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
              Text(l10n.accountLocalNote, style: theme.textTheme.bodySmall),
            ],
          );
        },
      ),
    );
  }

  Future<void> _signOut(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final ok =
        await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            content: Text(l10n.accountSignOutConfirm),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(l10n.cancel),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(l10n.accountSignOut),
              ),
            ],
          ),
        ) ??
        false;
    if (ok) await account.signOut();
  }
}
