import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';

/// Partage d'un texte : d'abord WhatsApp (ou WhatsApp Business), sinon le
/// menu de partage d'Android. Sans Android (web, tests), le texte est copié.
/// Renvoie false quand il a seulement été copié.
Future<bool> shareText(String text) async {
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    try {
      await const MethodChannel('imtidad/device').invokeMethod<bool>('share', {
        'text': text,
        'packages': const ['com.whatsapp', 'com.whatsapp.w4b'],
      });
      return true;
    } on MissingPluginException {
      // Tests : pas de côté Android.
    } on PlatformException {
      // Repli : copie.
    }
  }
  await Clipboard.setData(ClipboardData(text: text));
  return false;
}

/// Adresse de l'app à partager. À confirmer par Sarah avant la sortie.
const appShareUrl =
    'https://play.google.com/store/apps/details?id=com.imtidad.app';

/// Partage depuis un écran : quand le texte n'a pu être que copié, un
/// message le dit.
Future<void> sendShare(BuildContext context, String text) async {
  final l10n = AppLocalizations.of(context);
  final sent = await shareText(text);
  if (sent || !context.mounted) return;
  ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(l10n.shareCopied)));
}
