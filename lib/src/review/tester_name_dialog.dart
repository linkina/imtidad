import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/popup.dart';
import 'review_progress.dart';

/// Demande le prénom du testeur s'il n'est pas encore connu.
/// Renvoie false si le testeur annule.
Future<bool> ensureTesterName(BuildContext context) async {
  if (reviewProgress.testerName?.isNotEmpty ?? false) return true;
  final l10n = AppLocalizations.of(context);
  final controller = TextEditingController();
  final name = await showDialog<String>(
    context: context,
    builder: (context) => PopupDialog(
      icon: Icons.person_outline,
      title: Text(l10n.testerNameTitle),
      content: TextField(
        controller: controller,
        autofocus: true,
        decoration: InputDecoration(hintText: l10n.testerNameHint),
        onSubmitted: (v) => Navigator.of(context).pop(v),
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
  if (name == null || name.trim().isEmpty) return false;
  await reviewProgress.setTesterName(name);
  return true;
}
