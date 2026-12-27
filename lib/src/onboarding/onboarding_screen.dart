import '../account/account_screen.dart';
import '../account/account_service.dart';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/hijri_date.dart';
import '../app/settings.dart';
import '../app/theme.dart';
import '../prayer/city_picker_screen.dart';
import '../prayer/prayer_notifications.dart';
import '../prayer/prayer_settings.dart';
import '../quran/quran_repository.dart';
import '../reader/mushaf_reader_screen.dart' show formatAmount, unitLabel;
import '../adhkar/adhkar_store.dart';
import '../groups/groups_store.dart';
import '../hifz/hifz_store.dart';
import '../shell/sections.dart';
import '../siyam/siyam_store.dart';
import '../wird/wird_store.dart';
import '../wird/wird_tab.dart'
    show chooseWirdStart, goalOptions, wirdPlaceLabel;

/// Couleurs de la présentation : émeraude foncé et or.
abstract final class _C {
  static const background = Color(0xFF052A22);
  static const card = Color(0xFF0B3B30);
  static const cardBorder = Color(0xFF1C5B4B);
  static const text = Color(0xFFF7F4EC);
  static const muted = Color(0xFFB9C9C2);
}

/// Présentation (7 écrans) puis configuration de la première ouverture.
/// Avec [replay], seule la présentation est montrée, puis l'écran se ferme.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, this.replay = false});

  final bool replay;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  int _index = 0;

  static const _slideCount = 7;

  /// Écrans de configuration : 10, ou 9 sans l'écran du wird quand la
  /// section Wird n'est pas choisie.
  int get _setupCount => appSettings.shows(AppSection.wird) ? 10 : 9;

  int get _count => widget.replay ? _slideCount : _slideCount + _setupCount;

  @override
  void initState() {
    super.initState();
    appSettings.addListener(_refresh);
    // Nouvelle installation : aucune notification tant que la personne
    // n'en choisit pas (les prières, les cercles et les événements sont
    // actifs par défaut). Une seule fois, pour ne pas effacer son choix si
    // elle revient à la configuration.
    if (!widget.replay && !appSettings.quietDefaultsApplied) {
      _quietDefaults();
    }
  }

  Future<void> _quietDefaults() async {
    for (final p in PrayerName.values) {
      if (p != PrayerName.sunrise) await prayerSettings.setNotifies(p, false);
    }
    await groupsStore.setRemind(false);
    await appSettings.setReminderPrefs(events: false);
    await appSettings.markQuietDefaultsApplied();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    appSettings.removeListener(_refresh);
    _controller.dispose();
    super.dispose();
  }

  void _go(int index) => _controller.animateToPage(
    index,
    duration: const Duration(milliseconds: 350),
    curve: Curves.easeOut,
  );

  Future<void> _finish() async {
    if (widget.replay) {
      Navigator.of(context).pop();
    } else {
      await appSettings.setOnboarded();
    }
  }

  void _next() => _index >= _count - 1 ? _finish() : _go(_index + 1);

  void _skip() {
    if (_index < _slideCount && !widget.replay) {
      _go(_slideCount);
    } else {
      _next();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final inSlides = _index < _slideCount;
    final last = _index == _count - 1;
    final pages = <Widget>[
      ..._slides(l10n),
      if (!widget.replay) ...[
        const _LanguageStep(),
        const _RiwayaStep(),
        _CityStep(onDone: _next),
        _AccountStep(onGuest: _next),
        const _HijriStep(),
        const _SectionsStep(),
        const _NotificationsStep(),
        if (appSettings.shows(AppSection.wird)) const _WirdStep(),
        const _DisplayStep(),
        const _ReadyStep(),
      ],
    ];
    return Theme(
      data: buildDarkTheme().copyWith(scaffoldBackgroundColor: _C.background),
      // Heure et batterie en blanc sur ce fond toujours sombre.
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          body: SafeArea(
            child: Column(
              children: [
                SizedBox(
                  height: 48,
                  child: Row(
                    children: [
                      if (!inSlides && !widget.replay)
                        TextButton.icon(
                          onPressed: () => _go(_index - 1),
                          icon: const BackButtonIcon(),
                          label: Text(l10n.onbBack),
                        ),
                      const Spacer(),
                      if (!last)
                        TextButton(
                          onPressed: _skip,
                          child: Text(
                            l10n.onbSkip,
                            style: const TextStyle(color: _C.muted),
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: PageView(
                    controller: _controller,
                    onPageChanged: (i) => setState(() => _index = i),
                    children: pages,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
                  child: Column(
                    children: [
                      _Dots(
                        count: inSlides ? _slideCount : _setupCount,
                        index: inSlides ? _index : _index - _slideCount,
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: ImtidadColors.deepGold,
                            foregroundColor: Colors.white,
                            textStyle: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: _next,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(last ? l10n.onbStart : l10n.onbNext),
                              const SizedBox(width: 8),
                              Icon(
                                Directionality.of(context) == TextDirection.rtl
                                    ? Icons.arrow_back
                                    : Icons.arrow_forward,
                                size: 20,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _slides(AppLocalizations l10n) => [
    _Slide(
      logo: true,
      title: l10n.onbWelcomeTitle,
      chips: [l10n.riwayaHafs, l10n.riwayaWarsh, l10n.onbWelcomeChip3],
      body: l10n.onbWelcomeBody,
    ),
    _Slide(
      icon: Icons.auto_stories,
      title: l10n.onbQuranTitle,
      chips: [l10n.onbQuranChip1, l10n.search, l10n.bookmarks],
      body: l10n.onbQuranBody,
    ),
    _Slide(
      icon: Icons.track_changes,
      title: l10n.onbWirdTitle,
      chips: [l10n.onbWirdChip1, l10n.onbWirdChip2, l10n.onbWirdChip3],
      body: l10n.onbWirdBody,
    ),
    _Slide(
      icon: Icons.psychology_alt_outlined,
      title: l10n.tabHifz,
      chips: [l10n.onbHifzChip1, l10n.onbHifzChip2],
      body: l10n.onbHifzBody,
    ),
    _Slide(
      icon: Icons.radio_button_checked,
      title: l10n.tabAdhkar,
      chips: [l10n.onbAdhkarChip1, l10n.onbAdhkarChip2],
      body: l10n.onbAdhkarBody,
    ),
    _Slide(
      icon: Icons.nightlight_outlined,
      title: l10n.tabSiyam,
      chips: [l10n.onbSiyamChip1, l10n.onbSiyamChip2, l10n.onbSiyamChip3],
      body: l10n.onbSiyamBody,
    ),
    _Slide(
      icon: Icons.emoji_events_outlined,
      title: l10n.onbChallengesTitle,
      chips: [l10n.onbChallengesChip1, l10n.onbChallengesChip2],
      body: l10n.onbChallengesBody,
    ),
  ];
}

class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.index});

  final int count;
  final int index;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      for (var i = 0; i < count; i++)
        AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          margin: const EdgeInsets.symmetric(horizontal: 3),
          width: i == index ? 22 : 7,
          height: 7,
          decoration: BoxDecoration(
            color: i == index ? ImtidadColors.gold : _C.cardBorder,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
    ],
  );
}

/// Pictogramme dans un cercle doré lumineux.
class _Emblem extends StatelessWidget {
  const _Emblem({this.icon, this.logo = false});

  final IconData? icon;
  final bool logo;

  @override
  Widget build(BuildContext context) => Container(
    width: 132,
    height: 132,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: _C.card,
      border: Border.all(color: ImtidadColors.gold, width: 2),
      boxShadow: const [
        BoxShadow(color: Color(0x66C9A227), blurRadius: 36, spreadRadius: 4),
      ],
    ),
    child: logo
        ? ClipOval(
            child: Image.asset('assets/images/logo.png', fit: BoxFit.cover),
          )
        : Icon(icon, size: 56, color: ImtidadColors.lightGold),
  );
}

class _Chip extends StatelessWidget {
  const _Chip(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: _C.card,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: _C.cardBorder),
    ),
    child: Text(label, style: const TextStyle(fontSize: 13, color: _C.text)),
  );
}

class _Slide extends StatelessWidget {
  const _Slide({
    this.icon,
    this.logo = false,
    required this.title,
    required this.chips,
    required this.body,
  });

  final IconData? icon;
  final bool logo;
  final String title;
  final List<String> chips;
  final String body;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
      child: Column(
        children: [
          const SizedBox(height: 32),
          _Emblem(icon: icon, logo: logo),
          const SizedBox(height: 36),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.bold,
              color: _C.text,
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [for (final c in chips) _Chip(c)],
          ),
          const SizedBox(height: 18),
          Text(
            body,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16, height: 1.5, color: _C.muted),
          ),
        ],
      ),
    );
  }
}

/// Mise en page commune des étapes de configuration.
class _Step extends StatelessWidget {
  const _Step({
    required this.icon,
    required this.title,
    this.body,
    required this.children,
  });

  final IconData icon;
  final String title;
  final String? body;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
    children: [
      Center(
        child: Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: _C.card,
            border: Border.all(color: ImtidadColors.gold, width: 1.5),
          ),
          child: Icon(icon, size: 34, color: ImtidadColors.lightGold),
        ),
      ),
      const SizedBox(height: 18),
      Text(
        title,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.bold,
          color: _C.text,
        ),
      ),
      if (body != null) ...[
        const SizedBox(height: 8),
        Text(
          body!,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 15, height: 1.4, color: _C.muted),
        ),
      ],
      const SizedBox(height: 20),
      ...children,
    ],
  );
}

/// Carte sélectionnable avec un bouton rond.
class _ChoiceCard extends StatelessWidget {
  const _ChoiceCard({
    required this.selected,
    required this.title,
    this.subtitle,
    this.leading,
    this.multi = false,
    required this.onTap,
  });

  /// Choix multiple : case à cocher au lieu du bouton rond.
  final bool multi;
  final bool selected;
  final String title;
  final String? subtitle;
  final Widget? leading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Material(
      color: selected ? const Color(0xFF124A3D) : _C.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: selected ? ImtidadColors.gold : _C.cardBorder,
          width: selected ? 2 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              if (leading != null) ...[leading!, const SizedBox(width: 14)],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: _C.text,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        subtitle!,
                        style: const TextStyle(fontSize: 14, color: _C.muted),
                      ),
                    ],
                  ],
                ),
              ),
              Icon(
                multi
                    ? (selected
                          ? Icons.check_box
                          : Icons.check_box_outline_blank)
                    : (selected
                          ? Icons.radio_button_checked
                          : Icons.radio_button_off),
                color: selected ? ImtidadColors.gold : _C.muted,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _LanguageStep extends StatelessWidget {
  const _LanguageStep();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final current = Localizations.localeOf(context).languageCode;
    return ListenableBuilder(
      listenable: appSettings,
      builder: (context, _) => _Step(
        icon: Icons.translate,
        title: l10n.setupLanguageTitle,
        body: l10n.setupLanguageBody,
        children: [
          for (final (code, name) in const [
            ('ar', 'العربية'),
            ('fr', 'Français'),
            ('en', 'English'),
          ])
            _ChoiceCard(
              selected: (appSettings.localeCode ?? current) == code,
              title: name,
              onTap: () => appSettings.setLocaleCode(code),
            ),
        ],
      ),
    );
  }
}

class _RiwayaStep extends StatelessWidget {
  const _RiwayaStep();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    Widget badge(String letter) => Container(
      width: 44,
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: _C.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _C.cardBorder),
      ),
      child: Text(
        letter,
        style: const TextStyle(fontSize: 20, color: ImtidadColors.lightGold),
      ),
    );
    return ListenableBuilder(
      listenable: appSettings,
      builder: (context, _) => _Step(
        icon: Icons.menu_book,
        title: l10n.setupRiwayaTitle,
        body: l10n.setupRiwayaBody,
        children: [
          _ChoiceCard(
            selected: appSettings.riwaya == Riwaya.hafs,
            leading: badge('ح'),
            title: l10n.setupHafsTitle,
            subtitle: l10n.setupHafsBody,
            onTap: () => appSettings.setRiwaya(Riwaya.hafs),
          ),
          _ChoiceCard(
            selected: appSettings.riwaya == Riwaya.warsh,
            leading: badge('و'),
            title: l10n.setupWarshTitle,
            subtitle: l10n.setupWarshBody,
            onTap: () => appSettings.setRiwaya(Riwaya.warsh),
          ),
        ],
      ),
    );
  }
}

class _CityStep extends StatelessWidget {
  const _CityStep({required this.onDone});

  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    return ListenableBuilder(
      listenable: prayerSettings,
      builder: (context, _) {
        final city = prayerSettings.city;
        return Theme(
          data: Theme.of(context).copyWith(
            filledButtonTheme: FilledButtonThemeData(
              style: FilledButton.styleFrom(
                backgroundColor: ImtidadColors.deepGold,
                foregroundColor: Colors.white,
              ),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
            child: Column(
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _C.card,
                    border: Border.all(color: ImtidadColors.gold, width: 1.5),
                  ),
                  child: const Icon(
                    Icons.location_on_outlined,
                    size: 34,
                    color: ImtidadColors.lightGold,
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  l10n.setupCityTitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: _C.text,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  city == null
                      ? l10n.setupCityBody
                      : l10n.setupCityChosen(city.label(lang)),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    color: city == null ? _C.muted : ImtidadColors.lightGold,
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: LocateButton(onDone: onDone),
                ),
                const SizedBox(height: 12),
                Expanded(
                  // L'autorisation des notifications n'est demandée que si
                  // la personne choisit un rappel (écran des notifications).
                  child: CitySearch(onChosen: () async {}),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _AccountStep extends StatelessWidget {
  const _AccountStep({required this.onGuest});

  final VoidCallback onGuest;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    Widget item(IconData icon, String text) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, color: ImtidadColors.lightGold, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Text(text, style: const TextStyle(color: _C.text)),
          ),
        ],
      ),
    );
    return _Step(
      icon: Icons.person_outline,
      title: l10n.setupAccountTitle,
      body: l10n.setupAccountBody,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _C.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _C.cardBorder),
          ),
          child: Column(
            children: [
              item(Icons.cloud_upload_outlined, l10n.setupAccountBackup),
              item(Icons.devices, l10n.setupAccountSync),
              item(Icons.groups_outlined, l10n.setupAccountGroups),
            ],
          ),
        ),
        const SizedBox(height: 20),
        if (account.available)
          AccountButtons(
            onDone: onGuest,
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 50)),
          )
        else
          OutlinedButton.icon(
            onPressed: null,
            icon: const Icon(Icons.login),
            label: Text('${l10n.setupGoogle} · ${l10n.onbSoon}'),
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 50)),
          ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: onGuest,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 50),
            foregroundColor: ImtidadColors.lightGold,
            side: const BorderSide(color: ImtidadColors.gold),
          ),
          child: Text(l10n.setupGuest),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.setupGuestNote,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13, color: _C.muted),
        ),
      ],
    );
  }
}

class _HijriStep extends StatelessWidget {
  const _HijriStep();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    return ListenableBuilder(
      listenable: appSettings,
      builder: (context, _) => _Step(
        icon: Icons.calendar_month,
        title: l10n.setupHijriTitle,
        body: l10n.hijriAdjustHelp,
        children: [
          Text(
            hijriDateLabel(DateTime.now(), lang, appSettings.hijriAdjust),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 24,
              color: ImtidadColors.lightGold,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 20),
          SegmentedButton<int>(
            segments: [
              for (final d in [-2, -1, 0, 1, 2])
                ButtonSegment(value: d, label: Text(d > 0 ? '+$d' : '$d')),
            ],
            selected: {appSettings.hijriAdjust},
            onSelectionChanged: (s) => appSettings.setHijriAdjust(s.first),
          ),
        ],
      ),
    );
  }
}

/// Sections qui auront leur onglet en bas de l'écran (toutes cochées au
/// départ). Les autres restent dans « Plus ».
class _SectionsStep extends StatelessWidget {
  const _SectionsStep();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: appSettings,
      builder: (context, _) => _Step(
        icon: Icons.dashboard_customize_outlined,
        title: l10n.setupSectionsTitle,
        body: l10n.setupSectionsBody,
        children: [
          for (final s in AppSection.values)
            _ChoiceCard(
              multi: true,
              selected: appSettings.shows(s),
              leading: Icon(
                sectionIcon(s, selected: true),
                color: sectionColor(s),
                size: 30,
              ),
              title: sectionLabel(l10n, s),
              subtitle: sectionDescription(l10n, s),
              onTap: () => setSectionShown(s, !appSettings.shows(s)),
            ),
        ],
      ),
    );
  }
}

/// Notifications à recevoir : toutes éteintes au départ, seulement celles
/// des sections choisies.
class _NotificationsStep extends StatelessWidget {
  const _NotificationsStep();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Allumer un rappel demande l'autorisation des notifications.
    Future<void> turn(bool on, Future<void> Function() apply) async {
      await apply();
      if (on) await PrayerNotifications.requestPermissions();
    }

    Widget header(String title, Color color) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 16, 4, 4),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
    Widget toggle(String title, bool value, Future<void> Function(bool) set) =>
        SwitchListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
          title: Text(title, style: const TextStyle(color: _C.text)),
          value: value,
          activeThumbColor: ImtidadColors.gold,
          // Interrupteur éteint bien visible sur le fond foncé.
          inactiveThumbColor: _C.muted,
          inactiveTrackColor: _C.card,
          trackOutlineColor: const WidgetStatePropertyAll(_C.cardBorder),
          onChanged: (v) => turn(v, () => set(v)),
        );
    final prayers = [
      for (final p in PrayerName.values)
        if (p != PrayerName.sunrise) p,
    ];
    return ListenableBuilder(
      listenable: Listenable.merge([
        appSettings,
        prayerSettings,
        wirdStore,
        hifzStore,
        adhkarStore,
        siyamStore,
        groupsStore,
      ]),
      builder: (context, _) => _Step(
        icon: Icons.notifications_none,
        title: l10n.setupNotifTitle,
        body: l10n.setupNotifBody,
        children: [
          if (!PrayerNotifications.supported)
            Text(
              l10n.notificationsAndroidOnly,
              textAlign: TextAlign.center,
              style: const TextStyle(color: ImtidadColors.lightGold),
            ),
          header(l10n.prayerSettings, SectionColors.prayers),
          if (prayerSettings.city == null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              child: Text(
                l10n.setupNotifNeedCity,
                style: const TextStyle(color: _C.muted),
              ),
            )
          else
            toggle(l10n.setupNotifAdhan, prayers.any(prayerSettings.notifies), (
              v,
            ) async {
              for (final p in prayers) {
                await prayerSettings.setNotifies(p, v);
              }
            }),
          if (appSettings.shows(AppSection.wird)) ...[
            header(l10n.tabWird, SectionColors.wird),
            toggle(
              l10n.wirdReminder,
              wirdStore.remind,
              (v) => wirdStore.setReminders(remind: v),
            ),
            toggle(
              l10n.streakReminder,
              wirdStore.remindStreak,
              (v) => wirdStore.setReminders(remindStreak: v),
            ),
          ] else
            header(l10n.challengesTitle, SectionColors.wird),
          toggle(
            l10n.kahfReminder,
            appSettings.remindKahf,
            (v) => appSettings.setReminderPrefs(kahf: v),
          ),
          toggle(
            l10n.mulkReminder,
            appSettings.remindMulk,
            (v) => appSettings.setReminderPrefs(mulk: v),
          ),
          if (appSettings.shows(AppSection.hifz)) ...[
            header(l10n.tabHifz, SectionColors.hifz),
            toggle(
              l10n.hifzReminder,
              hifzStore.reminder,
              (v) => hifzStore.setReminder(on: v),
            ),
          ],
          if (appSettings.shows(AppSection.adhkar)) ...[
            header(l10n.tabAdhkar, SectionColors.adhkar),
            toggle(
              l10n.adhkarMorning,
              adhkarStore.remindMorning,
              (v) => adhkarStore.setReminders(morning: v),
            ),
            toggle(
              l10n.adhkarEvening,
              adhkarStore.remindEvening,
              (v) => adhkarStore.setReminders(evening: v),
            ),
          ],
          if (appSettings.shows(AppSection.siyam)) ...[
            header(l10n.tabSiyam, SectionColors.siyam),
            toggle(
              l10n.siyamRemindMT,
              siyamStore.remindMondayThursday,
              (v) => siyamStore.setReminders(mondayThursday: v),
            ),
            toggle(
              l10n.siyamRemindBid,
              siyamStore.remindWhiteDays,
              (v) => siyamStore.setReminders(whiteDays: v),
            ),
          ],
          header(l10n.groupsTitle, SectionColors.groups),
          toggle(
            l10n.groupsRemindTitle,
            groupsStore.remind,
            groupsStore.setRemind,
          ),
          header(l10n.notificationsEvents, ImtidadColors.lightGold),
          toggle(
            l10n.notificationsEventsRemind,
            appSettings.remindEvents,
            (v) => appSettings.setReminderPrefs(events: v),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.setupNotifLater,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: _C.muted),
          ),
        ],
      ),
    );
  }
}

class _WirdStep extends StatelessWidget {
  const _WirdStep();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: wirdStore,
      builder: (context, _) {
        final unit = wirdStore.unit;
        final riwaya = appSettings.riwaya;
        final pos = wirdStore.position(riwaya);
        return _Step(
          icon: Icons.track_changes,
          title: l10n.setupWirdTitle,
          body: l10n.setupWirdBody,
          children: [
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final u in WirdUnit.values)
                  ChoiceChip(
                    label: Text(unitLabel(l10n, u)),
                    selected: u == unit,
                    onSelected: (_) => wirdStore.setGoal(u, goalOptions[u]![1]),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final a in goalOptions[unit]!)
                  ChoiceChip(
                    label: Text('${formatAmount(a)} ${unitLabel(l10n, unit)}'),
                    selected: a == wirdStore.amount,
                    onSelected: (_) => wirdStore.setGoal(unit, a),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            Text(
              l10n.wirdWhereTitle,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  label: Text(l10n.wirdFromStart),
                  selected: pos == 0,
                  onSelected: (_) => wirdStore.setPosition(riwaya, 0),
                ),
                ChoiceChip(
                  label: Text(l10n.wirdContinueFrom),
                  selected: pos > 0,
                  onSelected: (_) => chooseWirdStart(context, riwaya),
                ),
              ],
            ),
            if (pos > 0)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: FutureBuilder(
                  future: wirdPlaceLabel(l10n, riwaya, pos),
                  builder: (context, snap) => TextButton(
                    onPressed: () => chooseWirdStart(context, riwaya),
                    child: Text(
                      l10n.wirdStartPoint(snap.data ?? ''),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _DisplayStep extends StatelessWidget {
  const _DisplayStep();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: appSettings,
      builder: (context, _) => _Step(
        icon: Icons.text_fields,
        title: l10n.setupDisplayTitle,
        children: [
          Text(l10n.nightMode, style: const TextStyle(color: _C.text)),
          const SizedBox(height: 8),
          SegmentedButton<ThemeMode>(
            segments: [
              ButtonSegment(
                value: ThemeMode.system,
                label: Text(l10n.themeSystem),
              ),
              ButtonSegment(
                value: ThemeMode.light,
                label: Text(l10n.themeLight),
              ),
              ButtonSegment(value: ThemeMode.dark, label: Text(l10n.themeDark)),
            ],
            selected: {appSettings.themeMode},
            onSelectionChanged: (s) => appSettings.setThemeMode(s.first),
          ),
          const SizedBox(height: 20),
          Text(l10n.textSize, style: const TextStyle(color: _C.text)),
          Slider(
            min: 0.8,
            max: 2,
            divisions: 12,
            value: appSettings.quranScale,
            onChanged: appSettings.setQuranScale,
          ),
          _FatihaPreview(riwaya: appSettings.riwaya),
        ],
      ),
    );
  }
}

/// Aperçu : les deux premiers versets de la Fatiha, tirés du texte officiel.
class _FatihaPreview extends StatelessWidget {
  const _FatihaPreview({required this.riwaya});

  final Riwaya riwaya;

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: quranRepository.load(riwaya),
    builder: (context, snapshot) {
      final text = snapshot.data;
      if (text == null) return const SizedBox(height: 80);
      final verses = text.suras.first.verses.take(2);
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: ImtidadColors.ivory,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          [for (final v in verses) '${v.text}${v.endMarker}'].join(' '),
          textAlign: TextAlign.center,
          textDirection: TextDirection.rtl,
          style: TextStyle(
            fontFamily: riwaya.fontFamily,
            fontSize: 24 * appSettings.quranScale,
            height: 1.9,
            color: Colors.black87,
          ),
        ),
      );
    },
  );
}

class _ReadyStep extends StatelessWidget {
  const _ReadyStep();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _Step(
      icon: Icons.check,
      title: l10n.setupReadyTitle,
      body: l10n.setupReadyBody,
      children: const [
        SizedBox(height: 12),
        Center(child: _Emblem(logo: true)),
      ],
    );
  }
}
