import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/settings.dart';
import '../more/more_screen.dart';
import '../prayer/prayer_labels.dart';
import '../prayer/prayer_notifications.dart';
import '../prayer/prayer_settings.dart';
import '../tabs/home_tab.dart';
import '../tabs/section_tab.dart';
import '../wird/wird_tab.dart';
import 'top_bar.dart';

/// Navigation principale : Accueil · Wird · Hifz · Adhkar · Siyam,
/// et « Plus » depuis une icône en haut de l'accueil.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    prayerSettings.addListener(_reschedule);
    WidgetsBinding.instance.addPostFrameCallback((_) => _reschedule());
  }

  @override
  void dispose() {
    prayerSettings.removeListener(_reschedule);
    super.dispose();
  }

  /// Reprogramme les notifications de prière (7 jours) avec les textes
  /// dans la langue de l'app.
  Future<void> _reschedule() async {
    if (!mounted || !PrayerNotifications.supported) return;
    final l10n = AppLocalizations.of(context);
    try {
      await PrayerNotifications.reschedule(
        prayerSettings,
        (p, t) => '${prayerLabel(l10n, p)} · ${hhmm(t)}',
        l10n.prayerNotificationBody,
      );
    } catch (_) {
      // Pas de notification plutôt qu'un plantage.
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: appSettings,
      builder: (context, _) => Scaffold(
        appBar: buildTopBar(
          context,
          actions: [
            if (_index == 0)
              IconButton(
                icon: const Icon(Icons.menu),
                tooltip: l10n.more,
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const MoreScreen()),
                ),
              ),
          ],
        ),
        body: IndexedStack(
          index: _index,
          children: [
            const HomeTab(),
            const WirdTab(),
            SectionTab.hifz(),
            SectionTab.adhkar(),
            SectionTab.siyam(),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: (i) => setState(() => _index = i),
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.home_outlined),
              selectedIcon: const Icon(Icons.home),
              label: l10n.tabHome,
            ),
            NavigationDestination(
              icon: const Icon(Icons.menu_book_outlined),
              selectedIcon: const Icon(Icons.menu_book),
              label: l10n.tabWird,
            ),
            NavigationDestination(
              icon: const Icon(Icons.psychology_outlined),
              selectedIcon: const Icon(Icons.psychology),
              label: l10n.tabHifz,
            ),
            NavigationDestination(
              icon: const Icon(Icons.radio_button_unchecked),
              selectedIcon: const Icon(Icons.radio_button_checked),
              label: l10n.tabAdhkar,
            ),
            NavigationDestination(
              icon: const Icon(Icons.nightlight_outlined),
              selectedIcon: const Icon(Icons.nightlight),
              label: l10n.tabSiyam,
            ),
          ],
        ),
      ),
    );
  }
}
