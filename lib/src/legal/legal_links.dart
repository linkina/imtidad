import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// Adresse du site (Firebase Hosting). À changer ici le jour où
/// app.imtidad.com sera branché.
const siteUrl = 'https://imtidad-e7f1e.web.app';

/// Politique de confidentialité, dans la langue de l'app.
String privacyUrl(String lang) =>
    '$siteUrl/privacy/${lang == 'ar' || lang == 'en' ? '$lang.html' : ''}';

/// Page web de suppression du compte (demandée par Google Play).
String deleteAccountUrl(String lang) =>
    '$siteUrl/delete-account/${lang == 'ar' || lang == 'en' ? '$lang.html' : ''}';

/// Ouvre un lien dans le navigateur ; false si impossible.
Future<bool> openLink(String url) => launchUrl(
  Uri.parse(url),
  mode: LaunchMode.externalApplication,
).catchError((_) => false);

String langOf(BuildContext context) =>
    Localizations.localeOf(context).languageCode;
