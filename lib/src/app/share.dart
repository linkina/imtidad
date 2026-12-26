import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../legal/legal_links.dart';

/// Partage d'un texte : d'abord WhatsApp (ou WhatsApp Business), sinon le
/// menu de partage du téléphone (toujours lui sur iPhone). Ailleurs (web,
/// tests), le texte est copié.
/// Renvoie false quand il a seulement été copié.
Future<bool> shareText(String text) async {
  if (!kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS)) {
    try {
      await const MethodChannel('imtidad/device').invokeMethod<bool>('share', {
        'text': text,
        'packages': const ['com.whatsapp', 'com.whatsapp.w4b'],
      });
      return true;
    } on MissingPluginException {
      // Tests : pas de côté natif.
    } on PlatformException {
      // Repli : copie.
    }
  }
  await Clipboard.setData(ClipboardData(text: text));
  return false;
}

const _playStoreUrl =
    'https://play.google.com/store/apps/details?id=com.imtidad.app';

/// Numéro de l'app sur l'App Store (« Apple ID » dans App Store Connect).
/// Vide tant que la fiche n'existe pas.
const appStoreId = '';

bool get _iPhone => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

/// Page de l'app dans le magasin de ce téléphone, ou null si elle n'existe
/// pas encore.
String? get appStoreUrl => !_iPhone
    ? _playStoreUrl
    : appStoreId.isEmpty
    ? null
    : 'https://apps.apple.com/app/id$appStoreId';

/// Adresse de l'app à partager : le magasin, sinon le site. Apple refuse
/// les liens vers Google Play dans une app iPhone.
String get appShareUrl => appStoreUrl ?? siteUrl;

/// Partage depuis un écran : quand le texte n'a pu être que copié, un
/// message le dit.
Future<void> sendShare(BuildContext context, String text) async {
  final l10n = AppLocalizations.of(context);
  final sent = await shareText(text);
  if (sent || !context.mounted) return;
  ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(l10n.shareCopied)));
}
