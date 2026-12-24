import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/popup.dart';
import '../firebase/review_sync.dart';
import 'review_progress.dart';

/// Saisie du code testeur donné par l'admin (dans Réglages).
Future<void> enterTesterCode(BuildContext context) async {
  final sync = ReviewSync.instance;
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final code = await _askCode(
    context,
    l10n.testerCodeEnter,
    l10n.testerCodeHint,
  );
  if (code == null || code.trim().isEmpty) return;
  final ok = sync != null && await sync.redeemTesterCode(reviewProgress, code);
  messenger.showSnackBar(
    SnackBar(content: Text(ok ? l10n.testerCodeOk : l10n.testerCodeWrong)),
  );
}

/// Choix du code testeur par l'admin (écran de suivi).
Future<void> editTesterCode(BuildContext context) async {
  final sync = ReviewSync.instance;
  if (sync == null) return;
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  String? current;
  try {
    current = await sync.testerCode();
  } catch (_) {}
  if (!context.mounted) return;
  final code = await _askCode(
    context,
    l10n.adminTesterCode,
    l10n.testerCodeHint,
    help: l10n.adminTesterCodeHelp,
    initial: current,
  );
  if (code == null || code.trim().isEmpty || code.trim() == current) return;
  try {
    await sync.setTesterCode(code);
    messenger.showSnackBar(SnackBar(content: Text(l10n.adminTesterCodeSaved)));
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text('$e')));
  }
}

Future<String?> _askCode(
  BuildContext context,
  String title,
  String hint, {
  String? help,
  String? initial,
}) {
  final l10n = AppLocalizations.of(context);
  final controller = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (context) => PopupDialog(
      icon: Icons.key_outlined,
      title: Text(title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (help != null) ...[
            Text(help, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 12),
          ],
          TextField(
            controller: controller,
            autofocus: true,
            maxLength: 40,
            decoration: InputDecoration(hintText: hint),
            onSubmitted: (v) => Navigator.of(context).pop(v),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(controller.text),
          child: Text(l10n.ok),
        ),
      ],
    ),
  );
}
