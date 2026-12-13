import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../onboarding/onboarding_screen.dart';
import '../ramadan/ramadan_decor.dart';
import '../shell/main_shell.dart';
import 'intro_splash.dart';
import 'settings.dart';
import 'theme.dart';

/// Langues du lancement : arabe, français, anglais.
/// L'arabe est affiché de droite à gauche automatiquement par Flutter,
/// grâce aux délégués de localisation ci-dessous.
const supportedAppLocales = [Locale('ar'), Locale('fr'), Locale('en')];

class ImtidadApp extends StatelessWidget {
  const ImtidadApp({super.key, this.locale});

  /// Langue forcée (tests). Sinon : réglage de l'app, puis langue du téléphone.
  final Locale? locale;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appSettings,
      builder: (context, _) => _build(context),
    );
  }

  Widget _build(BuildContext context) {
    final chosen = appSettings.localeCode;
    final ramadan = ramadanDecorOn();
    return MaterialApp(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      debugShowCheckedModeBanner: false,
      theme: ramadan
          ? withRamadanBackdrop(buildLightTheme())
          : buildLightTheme(),
      darkTheme: ramadan
          ? withRamadanBackdrop(buildDarkTheme())
          : buildDarkTheme(),
      themeMode: appSettings.themeMode,
      locale: locale ?? (chosen == null ? null : Locale(chosen)),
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
      builder: (context, child) => IntroSplash(
        child: RamadanDecor(child: child ?? const SizedBox.shrink()),
      ),
      home: appSettings.onboarded
          ? const MainShell()
          : const OnboardingScreen(),
    );
  }
}
