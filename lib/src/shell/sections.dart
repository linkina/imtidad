import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../adhkar/adhkar_store.dart';
import '../adhkar/adhkar_tab.dart';
import '../app/settings.dart';
import '../app/theme.dart';
import '../app/usage_stats.dart';
import '../hifz/hifz_store.dart';
import '../hifz/hifz_tab.dart';
import '../reader/mushaf_reader_screen.dart';
import '../reader/quran_tab.dart';
import '../siyam/siyam_store.dart';
import '../siyam/siyam_tab.dart';
import '../wird/wird_store.dart';
import '../wird/wird_tab.dart';

/// Nom de la section, comme sur son onglet.
String sectionLabel(AppLocalizations l10n, AppSection s) => switch (s) {
  AppSection.quran => l10n.fullQuran,
  AppSection.wird => l10n.tabWird,
  AppSection.hifz => l10n.tabHifz,
  AppSection.adhkar => l10n.tabAdhkar,
  AppSection.siyam => l10n.tabSiyam,
};

/// Courte description, pour le choix des sections.
String sectionDescription(AppLocalizations l10n, AppSection s) => switch (s) {
  AppSection.quran => l10n.sectionQuranSub,
  AppSection.wird => l10n.sectionWirdSub,
  AppSection.hifz => l10n.sectionHifzSub,
  AppSection.adhkar => l10n.sectionAdhkarSub,
  AppSection.siyam => l10n.sectionSiyamSub,
};

Color sectionColor(AppSection s) => switch (s) {
  AppSection.quran => SectionColors.coran,
  AppSection.wird => SectionColors.wird,
  AppSection.hifz => SectionColors.hifz,
  AppSection.adhkar => SectionColors.adhkar,
  AppSection.siyam => SectionColors.siyam,
};

IconData sectionIcon(AppSection s, {bool selected = false}) => switch (s) {
  AppSection.quran =>
    selected ? Icons.auto_stories : Icons.auto_stories_outlined,
  AppSection.wird => selected ? Icons.menu_book : Icons.menu_book_outlined,
  AppSection.hifz => selected ? Icons.psychology : Icons.psychology_outlined,
  AppSection.adhkar =>
    selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
  AppSection.siyam => selected ? Icons.nightlight : Icons.nightlight_outlined,
};

/// Nom de la section dans les statistiques d'utilisation.
UsageScreen sectionUsage(AppSection s) => switch (s) {
  AppSection.quran => UsageScreen.quran,
  AppSection.wird => UsageScreen.wird,
  AppSection.hifz => UsageScreen.hifz,
  AppSection.adhkar => UsageScreen.adhkar,
  AppSection.siyam => UsageScreen.siyam,
};

/// Contenu de l'onglet de la section.
Widget sectionBody(AppSection s) => switch (s) {
  AppSection.quran => const QuranTab(),
  AppSection.wird => const WirdTab(),
  AppSection.hifz => const HifzTab(),
  AppSection.adhkar => const AdhkarTab(),
  AppSection.siyam => const SiyamTab(),
};

/// Ouvre une section en page (quand elle n'a pas d'onglet).
Future<void> openSectionPage(BuildContext context, AppSection s) {
  final l10n = AppLocalizations.of(context);
  // Le Coran a déjà sa propre barre (sourate, recherche, marque-pages).
  if (s == AppSection.quran) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MushafReaderScreen(
          riwaya: appSettings.riwaya,
          mode: ReaderMode.free,
        ),
      ),
    );
  }
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        appBar: AppBar(title: Text(sectionLabel(l10n, s))),
        body: UsageTracked(sectionUsage(s), child: sectionBody(s)),
      ),
    ),
  );
}

/// Affiche ou masque une section. Une section masquée n'envoie plus aucun
/// rappel : ses rappels sont éteints, et restent éteints si on la remet
/// (on les rallume dans Plus → Notifications).
Future<void> setSectionShown(AppSection s, bool shown) async {
  final next = {...appSettings.sections};
  shown ? next.add(s) : next.remove(s);
  await appSettings.setSections(next);
  if (!shown) await turnOffSectionReminders(s);
}

Future<void> turnOffSectionReminders(AppSection s) async {
  switch (s) {
    case AppSection.quran:
      return; // Pas de rappel propre au Coran.
    case AppSection.wird:
      if (wirdStore.remind || wirdStore.remindStreak) {
        await wirdStore.setReminders(remind: false, remindStreak: false);
      }
    case AppSection.hifz:
      if (hifzStore.reminder) await hifzStore.setReminder(on: false);
    case AppSection.adhkar:
      if (adhkarStore.remindMorning || adhkarStore.remindEvening) {
        await adhkarStore.setReminders(morning: false, evening: false);
      }
    case AppSection.siyam:
      if (siyamStore.remindMondayThursday || siyamStore.remindWhiteDays) {
        await siyamStore.setReminders(mondayThursday: false, whiteDays: false);
      }
  }
}
