import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../challenges/challenges.dart' show ChallengeId;
import '../challenges/challenge_control.dart';
import '../challenges/kahf_popup.dart';
import '../contact/contact_screen.dart';
import '../contact/inbox.dart';
import '../contact/inbox_screen.dart';
import '../challenges/challenges_screen.dart'
    show openChallenge, openCustomChallenge;
import '../groups/groups_screen.dart' show itemLabel, openGroups;
import '../groups/groups_store.dart';
import '../../l10n/gen/app_localizations.dart';
import '../adhkar/adhkar_data.dart';
import '../adhkar/adhkar_session_screen.dart';
import '../adhkar/adhkar_store.dart';
import '../app/app_review.dart';
import '../app/app_update.dart';
import '../app/hijri_date.dart';
import '../app/settings.dart';
import '../app/usage_stats.dart';
import '../audio/recitation_player.dart';
import '../wird/wird_store.dart';
import '../hifz/hifz_store.dart';
import '../more/more_screen.dart';
import '../prayer/prayer_labels.dart';
import '../prayer/prayer_notifications.dart';
import '../prayer/prayer_settings.dart';
import '../prayer/prayer_times.dart';
import '../progress/progress.dart' show activeDays;
import '../quran/quran_repository.dart' show Riwaya;
import '../reader/verse_reader_screen.dart' show openWird;
import '../reader/mushaf_reader_screen.dart'
    show ReaderMode, chooseReaderMode, formatRead, unitLabel;
import '../reminders/reminders.dart';
import '../siyam/siyam_store.dart';
import '../siyam/white_days.dart';
import '../tabs/home_tab.dart';
import '../widget/home_widget_sync.dart';
import '../events/eid_flyer.dart';
import '../events/eid_watch.dart';
import '../events/event_dialog.dart';
import '../adhkar/adhkar_tab.dart' show TasbihScreen, currentMoment;
import '../siyam/siyam_tab.dart' show fastKindLabel;
import 'sections.dart';
import 'top_bar.dart';

/// Navigation principale : Accueil · Coran · Wird · Hifz · Adhkar · Siyam,
/// et « Plus » depuis une icône en haut de l'accueil.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  /// Onglet affiché : null pour l'Accueil, sinon sa section.
  AppSection? _current;

  /// Le Coran n'est chargé qu'à la première ouverture de son onglet.
  bool _quranOpened = false;

  /// Onglet Mushaf : comme le raccourci de l'Accueil, on demande d'abord
  /// si la lecture compte dans le wird. « Continuer mon wird » ouvre le
  /// wird par-dessus l'onglet affiché ; « Lecture libre » montre l'onglet ;
  /// fenêtre fermée sans choix : on reste où l'on était.
  Future<void> _openMushaf() async {
    final mode = await chooseReaderMode(context);
    if (mode == null || !mounted) return;
    if (mode == ReaderMode.wird) {
      await openWird(context);
    } else {
      _select(AppSection.quran);
    }
  }

  /// Change d'onglet. En quittant le Coran, l'écoute de la page s'arrête
  /// (sa barre de lecture n'est visible que dans le Coran).
  void _select(AppSection? section) {
    if (_current == AppSection.quran && section != AppSection.quran) {
      unawaited(RecitationPlayer.instance.stop());
    }
    setState(() {
      _current = section;
      if (section == AppSection.quran) _quranOpened = true;
    });
  }

  @override
  void initState() {
    super.initState();
    prayerSettings.addListener(_reschedule);
    for (final l in _reminderSources) {
      l.addListener(_scheduleReminders);
    }
    appSettings.addListener(_settingsChanged);
    appUpdate.addListener(_showUpdate);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _reschedule();
      _announce(opening: true);
      _applyTasbihTaps();
      appUpdate.check();
      _refreshInbox();
    });
    _lifecycle = AppLifecycleListener(
      // Retour dans l'app restée ouverte (jeudi → vendredi, par exemple) :
      // une fenêtre peut être due, mais jamais par-dessus une autre page.
      onShow: () {
        if (_onTop) _announceLater(opening: true);
      },
      onResume: () {
        _applyTasbihTaps();
        // Téléchargement fini pendant que l'app était en arrière-plan.
        appUpdate.check();
        _refreshInbox();
      },
    );
    _launches = HomeWidgetSync.launches().listen(_openFromWidget);
    // Une notification touchée ouvre son propre contenu.
    _taps = PrayerNotifications.taps.listen(_openFromWidget);
    PrayerNotifications.launchUri().then((uri) {
      if (uri != null) _openFromWidget(uri);
    });
  }

  /// Admin : nombre de messages reçus et vérification en arrière-plan,
  /// avec la langue de l'app pour le texte des notifications.
  void _refreshInbox() {
    if (!mounted) return;
    contactInbox.refresh(lang: Localizations.localeOf(context).languageCode);
  }

  AppLifecycleListener? _lifecycle;
  StreamSubscription<Uri>? _launches;
  StreamSubscription<Uri>? _taps;

  /// Fenêtre d'annonce d'un grand événement (une fois par an), à
  /// l'ouverture ou quand le jour simulé du mode test change.
  /// Sinon, du 12 au 15 du mois hégirien, la fenêtre des jours blancs (une
  /// fois par jour) ; sinon, le vendredi, celle d'Al-Kahf : jamais deux
  /// fenêtres à la suite. Sans aucune fenêtre, et seulement à l'ouverture
  /// ([opening]), la question des statistiques (une seule fois), sinon la
  /// demande d'avis Google Play si c'est le bon moment.
  Future<void> _announce({bool opening = false}) async {
    if (!mounted) return;
    if (await maybeShowEvent(context)) return;
    if (!mounted) return;
    // Pas de fenêtre des jours blancs pour qui n'a pas choisi Siyam.
    if (appSettings.shows(AppSection.siyam) &&
        await maybeShowWhiteDays(
          context,
          openSiyam: () => _showTab(AppSection.siyam),
        )) {
      return;
    }
    if (!mounted) return;
    if (await maybeShowKahf(context, onTop: () => _onTop)) return;
    if (!opening || !mounted) return;
    if (await maybeAskUsageConsent(context, onTop: () => _onTop)) return;
    // Laisse le temps à la page d'une notification touchée de s'ouvrir.
    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (!_onTop) return;
    await appReview.maybeAsk(
      khatmas: Riwaya.values.fold(0, (n, r) => n + wirdStore.khatmas(r)),
      activeDays: activeDays(
        wirdStore,
        hifzStore,
        adhkarStore,
        siyamStore,
      ).length,
    );
  }

  /// L'écran principal est-il visible, sans page ni fenêtre par-dessus ?
  bool get _onTop => mounted && (ModalRoute.of(context)?.isCurrent ?? true);

  AppUpdateState? _updateShown;

  /// Bandeau de mise à jour : une fois quand une nouvelle version est sur
  /// le Play Store, puis quand elle est téléchargée (il reste jusqu'au
  /// redémarrage).
  void _showUpdate() {
    final state = appUpdate.state;
    if (!mounted || state == _updateShown) return;
    if (state != AppUpdateState.available &&
        state != AppUpdateState.downloaded) {
      return;
    }
    _updateShown = state;
    final l10n = AppLocalizations.of(context);
    final downloaded = state == AppUpdateState.downloaded;
    final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          downloaded ? l10n.updateDownloaded : l10n.updateAvailable,
        ),
        duration: downloaded
            ? const Duration(days: 1)
            : const Duration(seconds: 12),
        action: SnackBarAction(
          label: downloaded ? l10n.updateRestart : l10n.updateAction,
          onPressed: downloaded ? appUpdate.complete : appUpdate.start,
        ),
      ),
    );
  }

  void _settingsChanged() => _announceLater();

  void _announceLater({bool opening = false}) => WidgetsBinding.instance
      .addPostFrameCallback((_) => _announce(opening: opening));

  @override
  void dispose() {
    prayerSettings.removeListener(_reschedule);
    appSettings.removeListener(_settingsChanged);
    appUpdate.removeListener(_showUpdate);
    for (final l in _reminderSources) {
      l.removeListener(_scheduleReminders);
    }
    _reminderTimer?.cancel();
    _lifecycle?.dispose();
    _launches?.cancel();
    _taps?.cancel();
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
        stopLabel: l10n.soundStop,
      );
      PrayerNotifications.lastError = null;
    } catch (e) {
      // Pas de notification plutôt qu'un plantage, mais l'erreur est
      // affichée dans Notifications.
      PrayerNotifications.lastError = '$e';
    }
    // Un son a peut-être changé : on reprogramme même si les heures
    // n'ont pas bougé.
    await _rescheduleReminders(force: true);
  }

  List<Listenable> get _reminderSources => [
    siyamStore,
    appSettings,
    hifzStore,
    wirdStore,
    adhkarStore,
    groupsStore,
    challengeControl,
  ];

  Timer? _reminderTimer;

  /// Les stores changent souvent (chaque verset lu) : on attend un instant
  /// avant de recalculer les rappels.
  void _scheduleReminders() {
    _reminderTimer?.cancel();
    _reminderTimer = Timer(const Duration(seconds: 2), _rescheduleReminders);
  }

  /// Reprogramme tous les rappels (jeûne, hifz, wird, série, Al-Kahf,
  /// Al-Mulk), avec le mode calme.
  Future<void> _rescheduleReminders({bool force = false}) async {
    if (!mounted || !PrayerNotifications.supported) return;
    final l10n = AppLocalizations.of(context);
    try {
      await Reminders.apply(
        planReminders(
          app: appSettings,
          prayers: prayerSettings,
          wird: wirdStore,
          hifz: hifzStore,
          siyam: siyamStore,
          adhkar: adhkarStore,
          groups: groupsStore,
          partLabel: (p) => itemLabel(l10n, p.item),
          now: DateTime.now(),
          texts: ReminderTexts(
            fastTitle: (r) => r.eve
                ? l10n.fastEveTitle(fastKindLabel(l10n, r.kind))
                : l10n.fastSuhoorTitle(fastKindLabel(l10n, r.kind)),
            fastBody: (r) => r.eve ? l10n.fastEveBody : l10n.fastSuhoorBody,
            hifzTitle: l10n.hifzReminderTitle,
            hifzBody: l10n.hifzReminderBody,
            wirdTitle: l10n.wirdReminderTitle,
            wirdBody: l10n.wirdReminderBody,
            streakTitle: l10n.streakReminderTitle,
            streakBody: l10n.streakReminderBody,
            kahfTitle: l10n.kahfReminderTitle,
            kahfBody: l10n.kahfReminderBody,
            mulkTitle: l10n.mulkReminderTitle,
            mulkBody: l10n.mulkReminderBody,
            adhkarMorningTitle: l10n.adhkarMorningReminderTitle,
            adhkarEveningTitle: l10n.adhkarEveningReminderTitle,
            adhkarBody: l10n.adhkarReminderBody,
            groupTitle: l10n.groupsReminderTitle,
            groupBody: l10n.groupsReminderBody,
            eventTitle: (e) => eventTitle(l10n, e),
            eventBody: (e) => eventBody(l10n, e),
            lang: Localizations.localeOf(context).languageCode,
            recapTitle: l10n.circleRecapRemindTitle,
            recapBody: l10n.circleRecapRemindBody,
          ),
        ),
        force: force,
      );
    } catch (e) {
      // Pas de rappel plutôt qu'un plantage.
      PrayerNotifications.lastError = '$e';
    }
    try {
      if (mounted) {
        await EidWatch.apply(Localizations.localeOf(context).languageCode);
      }
    } catch (e) {
      debugPrint('Vœux de l\'Aïd non programmés : $e');
    }
    await _updateWidget();
  }

  /// Met à jour les widgets d'écran d'accueil (prières, wird, série,
  /// adhkar, compteur, objectifs).
  Future<void> _updateWidget() async {
    if (!mounted || !HomeWidgetSync.supported) return;
    final l10n = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final now = DateTime.now();
    final unit = wirdStore.unit;
    try {
      final data = await AdhkarData.load();
      final today = adhkarStore.today;
      AdhkarWidgetLine line(AdhkarMoment m) {
        final items = data.forMoment(m);
        final done = adhkarStore.done(today, m);
        final n = done ? items.length : adhkarStore.doneCount(m, items);
        return AdhkarWidgetLine(
          title: momentTitle(l10n, m),
          line: done
              ? l10n.adhkarCompleted
              : n == 0
              ? l10n.adhkarCount(items.length)
              : l10n.adhkarDoneOf(n, items.length),
          fresh: l10n.adhkarCount(items.length),
          percent: items.isEmpty ? 0 : (n * 100 ~/ items.length).clamp(0, 100),
        );
      }

      final item = adhkarStore.tasbihItem;
      final tasbihLabel = switch (item) {
        null => l10n.tasbihFree,
        TasbihItem(addedByMe: true) => item.label ?? '',
        _ => data.byKey(item.dhikrKey ?? '')?.ar ?? l10n.tasbihTitle,
      };
      final city = prayerSettings.city;
      if (!mounted) return;
      await HomeWidgetSync.update(
        WidgetData(
          hijri: hijriDateLabel(now, lang, appSettings.hijriAdjust),
          prayers: [
            for (final (t, p) in widgetPrayers(prayerSettings, now))
              (t, prayerLabel(l10n, p), hhmm(t)),
          ],
          noPrayer: l10n.cityNone,
          wird: l10n.wirdReadToday(
            '${formatRead(wirdStore.todayAmount, unit)} '
            '${unitLabel(l10n, unit)}',
          ),
          wirdPercent: (wirdStore.todayRatio * 100).floor().clamp(0, 100),
          streak: wirdStore.streak,
          options: {
            for (final o in ['hijri', 'today', 'streak'])
              o: appSettings.widgetOption(o),
          },
          adhkar: {for (final m in AdhkarMoment.values) m: line(m)},
          adhkarSlots: adhkarSlots(now, (day) {
            if (city == null) return null;
            try {
              return computeWithSettings(
                city,
                day,
                prayerSettings,
              )[PrayerName.asr];
            } catch (_) {
              return null;
            }
          }),
          day: widgetDay(now),
          tasbihLabel: tasbihLabel,
          tasbihCount: adhkarStore.tasbihCount,
          tasbihGoal: adhkarStore.tasbihGoal,
          goalsTitle: l10n.widgetGoalsName,
          goalsEmpty: l10n.widgetGoalsEmpty,
          goals: [
            if (appSettings.widgetOption('goalWird'))
              WidgetGoal(
                id: 'wird',
                label: l10n.wirdTodayTitle,
                auto: true,
                done: wirdStore.todayRatio >= 1,
                link: 'imtidad://wird',
              ),
            for (final (m, option) in [
              (AdhkarMoment.morning, 'goalMorning'),
              (AdhkarMoment.evening, 'goalEvening'),
            ])
              if (appSettings.widgetOption(option))
                WidgetGoal(
                  id: m.name,
                  label: momentTitle(l10n, m),
                  auto: true,
                  done: adhkarStore.done(today, m),
                  link: 'imtidad://adhkar?m=${m.name}',
                ),
            for (final (id, label) in appSettings.widgetGoals)
              WidgetGoal(id: id, label: label),
          ],
        ),
        now: now,
      );
    } catch (_) {
      // Les widgets sont facultatifs.
    }
  }

  /// Ajoute au tasbih les appuis faits sur le widget du compteur.
  Future<void> _applyTasbihTaps() async {
    try {
      final n = await HomeWidgetSync.takeTasbihPending();
      for (var i = 0; i < n; i++) {
        await adhkarStore.tasbihTap();
      }
      if (n > 0) await _updateWidget();
    } catch (_) {
      // Le compteur du widget est facultatif.
    }
  }

  /// Ouvre la page demandée par un widget.
  /// Ouvre le contenu d'un widget ou d'une notification (imtidad://…).
  Future<void> _openFromWidget(Uri uri) async {
    if (!mounted || uri.scheme != 'imtidad') return;
    switch (uri.host) {
      case 'home':
        _showTab(null);
      case 'eid':
        final e = Eid.values
            .where((e) => e.name == uri.queryParameters['e'])
            .firstOrNull;
        if (e != null) await showEid(context, e);
      case 'hifz':
        _showTab(AppSection.hifz);
      case 'siyam':
        _showTab(AppSection.siyam);
      case 'groups':
        await openGroups(context);
      case 'sura':
        final id = switch (uri.queryParameters['n']) {
          '18' => ChallengeId.kahf,
          '67' => ChallengeId.mulk,
          _ => null,
        };
        if (id != null) await openChallenge(context, id);
      case 'wird':
        await openWird(context);
      case 'adhkar':
        final m = AdhkarMoment.values
            .where((m) => m.name == uri.queryParameters['m'])
            .firstOrNull;
        await openAdhkarSession(context, m ?? currentMoment(DateTime.now()));
      case 'challenge' when uri.queryParameters['custom'] != null:
        final c = challengeControl.customById(uri.queryParameters['custom']!);
        if (c != null) await openCustomChallenge(context, c);
      case 'challenge':
        final id = ChallengeId.values
            .where((c) => c.name == uri.queryParameters['id'])
            .firstOrNull;
        if (id != null) await openChallenge(context, id);
      case 'contact':
        await Navigator.of(
          context,
        ).push(MaterialPageRoute<void>(builder: (_) => const ContactScreen()));
      case 'messages':
        await Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => const InboxScreen()));
      case 'tasbih':
        await Navigator.of(
          context,
        ).push(MaterialPageRoute<void>(builder: (_) => const TasbihScreen()));
    }
  }

  /// Revient à l'écran principal sur l'onglet de [section] (l'Accueil si
  /// null). Une section sans onglet s'ouvre en page.
  void _showTab(AppSection? section) {
    Navigator.of(context).popUntil((r) => r.isFirst);
    if (section != null && !appSettings.shows(section)) {
      openSectionPage(context, section);
      return;
    }
    _select(section);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: appSettings,
      builder: (context, _) {
        final sections = appSettings.sections;
        // Onglet masqué entre-temps (« Mes sections ») : retour à l'Accueil.
        final current = sections.contains(_current) ? _current : null;
        final index = current == null ? 0 : sections.indexOf(current) + 1;
        final color = current == null
            ? Theme.of(context).colorScheme.primary
            : sectionColor(current);
        return Scaffold(
          // Le Coran a sa propre barre (sourate, page, recherche) : le
          // bandeau du haut lui laisse la place.
          appBar: current == AppSection.quran ? null : buildTopBar(context),
          body: UsageTracked(
            current == null ? UsageScreen.home : sectionUsage(current),
            child: IndexedStack(
              index: index,
              children: [
                const HomeTab(),
                for (final s in sections)
                  KeyedSubtree(
                    key: ValueKey(s),
                    child: s == AppSection.quran && !_quranOpened
                        ? const SizedBox.shrink()
                        : sectionBody(s),
                  ),
              ],
            ),
          ),
          // Le libellé de l'onglet actif prend la couleur de sa section.
          bottomNavigationBar: NavigationBarTheme(
            data: NavigationBarTheme.of(context).copyWith(
              labelTextStyle: WidgetStateProperty.resolveWith(
                (s) => TextStyle(
                  fontSize: 11,
                  color: s.contains(WidgetState.selected)
                      ? color
                      : Theme.of(context).colorScheme.onSurfaceVariant,
                  fontWeight: s.contains(WidgetState.selected)
                      ? FontWeight.w600
                      : FontWeight.normal,
                ),
              ),
            ),
            child: NavigationBar(
              selectedIndex: index,
              onDestinationSelected: (i) {
                // Le dernier onglet ouvre le menu « Plus » sans changer
                // d'onglet.
                if (i == sections.length + 1) {
                  _openMore(context);
                } else if (i > 0 && sections[i - 1] == AppSection.quran) {
                  _openMushaf();
                } else {
                  _select(i == 0 ? null : sections[i - 1]);
                }
              },
              destinations: [
                NavigationDestination(
                  icon: const Icon(Icons.home_outlined),
                  selectedIcon: const Icon(Icons.home),
                  label: l10n.tabHome,
                ),
                for (final s in sections)
                  NavigationDestination(
                    icon: Icon(sectionIcon(s)),
                    selectedIcon: Icon(
                      sectionIcon(s, selected: true),
                      color: sectionColor(s),
                    ),
                    label: sectionLabel(l10n, s),
                  ),
                NavigationDestination(
                  // Messages « Nous contacter » à traiter (admin) et réponses
                  // pas encore lues.
                  icon: ListenableBuilder(
                    listenable: contactInbox,
                    builder: (context, _) => Badge(
                      isLabelVisible: contactInbox.badge > 0,
                      label: Text('${contactInbox.badge}'),
                      child: const Icon(Icons.menu),
                    ),
                  ),
                  label: l10n.more,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Menu « Plus » en panneau qui monte depuis le bas.
  static void _openMore(BuildContext context) {
    contactInbox.refresh();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: false,
      clipBehavior: Clip.antiAlias,
      builder: (context) => FractionallySizedBox(
        heightFactor: 0.9,
        child: const MoreScreen(asSheet: true),
      ),
    );
  }
}
