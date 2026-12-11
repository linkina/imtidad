import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/settings.dart';
import '../app/theme.dart';
import '../hifz/hifz_notifications.dart';
import '../wird/wird_notifications.dart';
import '../wird/wird_store.dart';
import '../hifz/hifz_store.dart';
import '../hifz/hifz_tab.dart';
import '../more/more_screen.dart';
import '../prayer/prayer_labels.dart';
import '../prayer/prayer_notifications.dart';
import '../prayer/prayer_settings.dart';
import '../siyam/siyam_notifications.dart';
import '../siyam/siyam_store.dart';
import '../siyam/siyam_tab.dart';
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
    siyamStore.addListener(_rescheduleFasting);
    appSettings.addListener(_rescheduleFasting);
    hifzStore.addListener(_rescheduleHifz);
    wirdStore.addListener(_rescheduleWird);
    WidgetsBinding.instance.addPostFrameCallback((_) => _reschedule());
  }

  @override
  void dispose() {
    prayerSettings.removeListener(_reschedule);
    siyamStore.removeListener(_rescheduleFasting);
    appSettings.removeListener(_rescheduleFasting);
    hifzStore.removeListener(_rescheduleHifz);
    wirdStore.removeListener(_rescheduleWird);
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
    await _rescheduleFasting();
    _hifzReminder = null;
    await _rescheduleHifz();
    _wirdReminder = null;
    await _rescheduleWird();
  }

  /// Réglages des rappels du wird déjà programmés, avec l'objectif du jour
  /// (le rappel « série en danger » du jour tombe une fois l'objectif
  /// atteint).
  Object? _wirdReminder;

  Future<void> _rescheduleWird() async {
    if (!mounted || !PrayerNotifications.supported) return;
    final now = DateTime.now();
    final current = (
      wirdStore.remind,
      wirdStore.remindMinutes,
      wirdStore.remindStreak,
      wirdStore.streakMinutes,
      wirdStore.reachedOn(now),
      now.day,
    );
    if (current == _wirdReminder) return;
    _wirdReminder = current;
    final l10n = AppLocalizations.of(context);
    try {
      await WirdNotifications.reschedule(
        wirdStore,
        prayerSettings,
        dailyTitle: l10n.wirdReminderTitle,
        dailyBody: l10n.wirdReminderBody,
        streakTitle: l10n.streakReminderTitle,
        streakBody: l10n.streakReminderBody,
      );
    } catch (_) {
      // Pas de rappel plutôt qu'un plantage.
    }
  }

  /// Réglage du rappel de hifz déjà programmé (pour ne reprogrammer que
  /// lorsqu'il change).
  (bool, int)? _hifzReminder;

  Future<void> _rescheduleHifz() async {
    if (!mounted || !PrayerNotifications.supported) return;
    final current = (hifzStore.reminder, hifzStore.reminderMinutes);
    if (current == _hifzReminder) return;
    _hifzReminder = current;
    final l10n = AppLocalizations.of(context);
    try {
      await HifzNotifications.reschedule(
        hifzStore,
        prayerSettings,
        title: l10n.hifzReminderTitle,
        body: l10n.hifzReminderBody,
      );
    } catch (_) {
      // Pas de rappel plutôt qu'un plantage.
    }
  }

  /// Reprogramme les rappels de jeûne (veille au soir, avant le Fajr).
  Future<void> _rescheduleFasting() async {
    if (!mounted || !PrayerNotifications.supported) return;
    final l10n = AppLocalizations.of(context);
    try {
      await SiyamNotifications.reschedule(
        siyamStore,
        prayerSettings,
        appSettings.hijriAdjust,
        (r) => r.eve
            ? l10n.fastEveTitle(fastKindLabel(l10n, r.kind))
            : l10n.fastSuhoorTitle(fastKindLabel(l10n, r.kind)),
        (r) => r.eve ? l10n.fastEveBody : l10n.fastSuhoorBody,
      );
    } catch (_) {
      // Pas de rappel plutôt qu'un plantage.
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
            const HifzTab(),
            SectionTab.adhkar(),
            const SiyamTab(),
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
              selectedIcon: const Icon(
                Icons.menu_book,
                color: SectionColors.wird,
              ),
              label: l10n.tabWird,
            ),
            NavigationDestination(
              icon: const Icon(Icons.psychology_outlined),
              selectedIcon: const Icon(
                Icons.psychology,
                color: SectionColors.hifz,
              ),
              label: l10n.tabHifz,
            ),
            NavigationDestination(
              icon: const Icon(Icons.radio_button_unchecked),
              selectedIcon: const Icon(
                Icons.radio_button_checked,
                color: SectionColors.adhkar,
              ),
              label: l10n.tabAdhkar,
            ),
            NavigationDestination(
              icon: const Icon(Icons.nightlight_outlined),
              selectedIcon: const Icon(
                Icons.nightlight,
                color: SectionColors.siyam,
              ),
              label: l10n.tabSiyam,
            ),
          ],
        ),
      ),
    );
  }
}
