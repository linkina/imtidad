import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../home/home_screen.dart';
import 'theme.dart';

/// Langues du lancement : arabe, français, anglais.
/// L'arabe est affiché de droite à gauche automatiquement par Flutter,
/// grâce aux délégués de localisation ci-dessous.
const supportedAppLocales = [Locale('ar'), Locale('fr'), Locale('en')];

class ImtidadApp extends StatelessWidget {
  const ImtidadApp({super.key, this.locale});

  /// Langue forcée (tests, futur réglage). Par défaut : langue du téléphone.
  final Locale? locale;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      debugShowCheckedModeBanner: false,
      theme: buildLightTheme(),
      locale: locale,
      supportedLocales: supportedAppLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      // Langue du téléphone non prise en charge : anglais par défaut.
      localeResolutionCallback: (deviceLocale, supported) {
        if (deviceLocale != null) {
          for (final l in supported) {
            if (l.languageCode == deviceLocale.languageCode) return l;
          }
        }
        return const Locale('en');
      },
      home: const HomeScreen(),
    );
  }
}
