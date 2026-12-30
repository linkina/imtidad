import 'package:material_ui/material_ui.dart';
import 'package:timezone/timezone.dart' as tz;

import '../events/eid_flyer.dart';
import '../events/event_dialog.dart' show showEid;
import '../../l10n/gen/app_localizations.dart';
import '../adhkar/adhkar_store.dart';
import '../app/device.dart';
import '../app/popup.dart';
import '../app/settings.dart';
import '../app/theme.dart';
import '../challenges/challenges.dart' show mulkMinutesAfterIsha;
import '../challenges/kahf_popup.dart';
import '../groups/groups_store.dart';
import '../hifz/hifz_store.dart';
import '../prayer/prayer_labels.dart';
import '../prayer/prayer_notifications.dart';
import '../prayer/prayer_settings.dart';
import '../prayer/prayer_times.dart';
import '../review/review_progress.dart';
import '../siyam/siyam_store.dart';
import '../siyam/white_days.dart';
import '../wird/wird_store.dart';
import 'reminders.dart';
import 'sounds.dart';

/// Toutes les notifications au même endroit : prières, wird, série,
/// Al-Kahf, Al-Mulk, hifz, jeûne, et le mode calme.
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    Widget section(String title, Color color) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
      child: Text(
        title,
        style: theme.textTheme.titleMedium?.copyWith(
          color: color,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
    return Scaffold(
      appBar: AppBar(title: Text(l10n.notificationsTitle)),
      body: ListenableBuilder(
        listenable: Listenable.merge([
          appSettings,
          prayerSettings,
          wirdStore,
          hifzStore,
          siyamStore,
          adhkarStore,
          groupsStore,
        ]),
        builder: (context, _) => ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            if (!PrayerNotifications.supported)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(l10n.notificationsAndroidOnly),
              )
            else
              const _NotificationCheck(),
            section(l10n.notificationsCalm, ImtidadColors.gold),
            SwitchListTile(
              value: appSettings.calm,
              title: Text(l10n.notificationsCalm),
              subtitle: Text(l10n.notificationsCalmSub),
              onChanged: (v) => appSettings.setReminderPrefs(calm: v),
            ),
            if (appSettings.calm)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.notificationsCalmMax(appSettings.calmMax),
                      ),
                    ),
                    SegmentedButton<int>(
                      showSelectedIcon: false,
                      segments: [
                        for (final n in [1, 2, 3, 5])
                          ButtonSegment(value: n, label: Text('$n')),
                      ],
                      selected: {appSettings.calmMax},
                      onSelectionChanged: (s) =>
                          appSettings.setReminderPrefs(calmMax: s.first),
                    ),
                  ],
                ),
              ),
            section(l10n.prayerSettings, SectionColors.prayers),
            _VoiceTile(
              title: l10n.soundAdhanVoice,
              voices: adhanVoices,
              value: prayerSettings.adhanVoice,
              onChanged: (v) => prayerSettings.setVoice(adhan: v),
            ),
            _VoiceTile(
              title: l10n.soundFajrVoice,
              voices: fajrVoices,
              value: prayerSettings.fajrVoice,
              onChanged: (v) => prayerSettings.setVoice(fajr: v),
            ),
            for (final p in PrayerName.values)
              if (p != PrayerName.sunrise) _PrayerTile(prayer: p),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: Text(
                PrayerNotifications.isIphone
                    ? l10n.soundAdhanHelpIphone
                    : l10n.soundAdhanHelp,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            // Seules les sections qui ont leur onglet ont des rappels.
            if (appSettings.shows(AppSection.wird)) ...[
              section(l10n.tabWird, SectionColors.wird),
              const ReminderSoundTile(section: 'wird'),
              _TimedSwitch(
                title: l10n.wirdReminder,
                value: wirdStore.remind,
                minutes: wirdStore.remindMinutes,
                onChanged: (v) => wirdStore.setReminders(remind: v),
                onTime: (m) => wirdStore.setReminders(remindMinutes: m),
              ),
              _TimedSwitch(
                title: l10n.streakReminder,
                subtitle: l10n.notificationsStreakSub,
                value: wirdStore.remindStreak,
                minutes: wirdStore.streakMinutes,
                onChanged: (v) => wirdStore.setReminders(remindStreak: v),
                onTime: (m) => wirdStore.setReminders(streakMinutes: m),
              ),
            ] else
              section(l10n.challengesTitle, SectionColors.wird),
            _TimedSwitch(
              title: l10n.kahfReminder,
              value: appSettings.remindKahf,
              minutes: appSettings.kahfMinutes,
              onChanged: (v) => appSettings.setReminderPrefs(kahf: v),
              onTime: (m) => appSettings.setReminderPrefs(kahfMinutes: m),
            ),
            SwitchListTile(
              value: appSettings.kahfPopup,
              title: Text(l10n.kahfPopupSetting),
              subtitle: Text(l10n.kahfPopupSettingSub),
              onChanged: appSettings.setKahfPopup,
            ),
            // Aperçu réservé aux testeurs, pour voir la fenêtre hors du
            // vendredi.
            if (reviewProgress.isTester)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.auto_stories),
                    label: Text(l10n.kahfPopupPreview),
                    onPressed: () => showKahfDialog(context),
                  ),
                ),
              ),
            _TimedSwitch(
              title: l10n.mulkReminder,
              subtitle:
                  appSettings.mulkMinutes == null && prayerSettings.city != null
                  ? l10n.mulkReminderAfterIsha(mulkMinutesAfterIsha)
                  : null,
              value: appSettings.remindMulk,
              minutes: _mulkMinutesToday(),
              onChanged: (v) => appSettings.setReminderPrefs(mulk: v),
              onTime: (m) => appSettings.setReminderPrefs(mulkMinutes: m),
            ),
            // Heure fixe choisie : retour possible à l'Isha.
            if (appSettings.remindMulk &&
                appSettings.mulkMinutes != null &&
                prayerSettings.city != null)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.nightlight_round),
                    label: Text(
                      l10n.mulkReminderFollowIsha(mulkMinutesAfterIsha),
                    ),
                    onPressed: appSettings.followIshaForMulk,
                  ),
                ),
              ),
            if (appSettings.shows(AppSection.adhkar)) ...[
              section(l10n.tabAdhkar, SectionColors.adhkar),
              const ReminderSoundTile(section: 'adhkar'),
              SwitchListTile(
                value: adhkarStore.remindMorning,
                title: Text(l10n.adhkarMorning),
                subtitle: Text(l10n.adhkarRemindMorningSub),
                onChanged: (v) => adhkarStore.setReminders(morning: v),
              ),
              SwitchListTile(
                value: adhkarStore.remindEvening,
                title: Text(l10n.adhkarEvening),
                subtitle: Text(l10n.adhkarRemindEveningSub),
                onChanged: (v) => adhkarStore.setReminders(evening: v),
              ),
            ],
            if (appSettings.shows(AppSection.hifz)) ...[
              section(l10n.tabHifz, SectionColors.hifz),
              const ReminderSoundTile(section: 'hifz'),
              _TimedSwitch(
                title: l10n.hifzReminder,
                value: hifzStore.reminder,
                minutes: hifzStore.reminderMinutes,
                onChanged: (v) => hifzStore.setReminder(on: v),
                onTime: (m) => hifzStore.setReminder(minutes: m),
              ),
            ],
            section(l10n.groupsTitle, SectionColors.groups),
            const ReminderSoundTile(section: 'groups'),
            _TimedSwitch(
              title: l10n.groupsRemindTitle,
              subtitle: l10n.groupsRemindSub,
              value: groupsStore.remind,
              minutes: groupsStore.remindMinutes,
              onChanged: groupsStore.setRemind,
              onTime: groupsStore.setRemindMinutes,
            ),
            section(l10n.notificationsEvents, ImtidadColors.gold),
            SwitchListTile(
              value: appSettings.remindEvents,
              title: Text(l10n.notificationsEventsRemind),
              onChanged: (v) => appSettings.setReminderPrefs(events: v),
            ),
            if (appSettings.shows(AppSection.siyam)) ...[
              section(l10n.tabSiyam, SectionColors.siyam),
              const ReminderSoundTile(section: 'fasting'),
              SwitchListTile(
                value: siyamStore.remindMondayThursday,
                title: Text(l10n.siyamRemindMT),
                onChanged: (v) => siyamStore.setReminders(mondayThursday: v),
              ),
              SwitchListTile(
                value: siyamStore.remindWhiteDays,
                title: Text(l10n.siyamRemindBid),
                onChanged: (v) => siyamStore.setReminders(whiteDays: v),
              ),
              SwitchListTile(
                value: appSettings.whiteDaysPopup,
                title: Text(l10n.whiteDaysPopupSetting),
                subtitle: Text(l10n.whiteDaysPopupSettingSub),
                onChanged: appSettings.setWhiteDaysPopup,
              ),
              // Aperçu réservé aux testeurs, pour voir la fenêtre hors des
              // jours 12 à 15.
              if (reviewProgress.isTester)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Wrap(
                    spacing: 8,
                    children: [
                      for (final d in const [12, 13])
                        OutlinedButton.icon(
                          icon: const Icon(Icons.nightlight_round),
                          label: Text('${l10n.whiteDaysPreview} ($d)'),
                          onPressed: () => showWhiteDaysDialog(
                            context,
                            openSiyam: () {},
                            previewDay: d,
                          ),
                        ),
                      for (final e in Eid.values)
                        OutlinedButton.icon(
                          icon: const Icon(Icons.celebration_outlined),
                          label: Text(
                            e == Eid.fitr
                                ? l10n.eidFitrTitle
                                : l10n.eidAdhaTitle,
                          ),
                          onPressed: () => showEid(context, e, preview: true),
                        ),
                    ],
                  ),
                ),
              if (siyamStore.remindMondayThursday || siyamStore.remindWhiteDays)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: SegmentedButton<ReminderTime>(
                    segments: [
                      ButtonSegment(
                        value: ReminderTime.eve,
                        label: Text(l10n.siyamRemindEve),
                      ),
                      ButtonSegment(
                        value: ReminderTime.suhoor,
                        label: Text(l10n.siyamRemindSuhoor),
                      ),
                      ButtonSegment(
                        value: ReminderTime.both,
                        label: Text(l10n.siyamRemindBoth),
                      ),
                    ],
                    selected: {siyamStore.reminderTime},
                    onSelectionChanged: (s) =>
                        siyamStore.setReminders(time: s.first),
                  ),
                ),
              if (prayerSettings.city == null)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    l10n.siyamRemindNeedCity,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Heure du rappel d'Al-Mulk ce soir, en minutes.
int _mulkMinutesToday() {
  final city = prayerSettings.city;
  final now = DateTime.now();
  final t = mulkReminderTime(
    appSettings,
    prayerSettings,
    city == null ? tz.local : tz.getLocation(city.timezone),
    city == null ? now : todayIn(city, now),
  );
  return t.hour * 60 + t.minute;
}

/// Interrupteur avec l'heure du rappel, modifiable d'un toucher.
class _TimedSwitch extends StatelessWidget {
  const _TimedSwitch({
    required this.title,
    required this.value,
    required this.minutes,
    required this.onChanged,
    required this.onTime,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final int minutes;
  final ValueChanged<bool> onChanged;
  final ValueChanged<int> onTime;

  @override
  Widget build(BuildContext context) {
    final time = TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60);
    return ListTile(
      title: Text(title),
      subtitle: subtitle == null ? null : Text(subtitle!),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextButton(
            onPressed: value
                ? () async {
                    final t = await showTimePicker(
                      context: context,
                      initialTime: time,
                    );
                    if (t != null) onTime(t.hour * 60 + t.minute);
                  }
                : null,
            child: Text(time.format(context)),
          ),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

/// État des notifications sur le téléphone, avec les réglages à corriger
/// et des notifications de test.
class _NotificationCheck extends StatefulWidget {
  const _NotificationCheck();

  @override
  State<_NotificationCheck> createState() => _NotificationCheckState();
}

class _NotificationCheckState extends State<_NotificationCheck>
    with WidgetsBindingObserver {
  NotificationStatus? _status;
  bool? _battery;
  bool _appLaunch = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Au retour des réglages du téléphone.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final s = await PrayerNotifications.status();
    final b = await Device.batteryOptimized();
    final appLaunch = await Device.hasAppLaunchSetting();
    if (!mounted) return;
    setState(() {
      _status = s;
      _battery = b;
      _appLaunch = appLaunch;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final s = _status;
    Widget row(bool? ok, String label, String? fix, VoidCallback? onFix) =>
        ListTile(
          dense: true,
          leading: Icon(
            ok == null
                ? Icons.help_outline
                : ok
                ? Icons.check_circle
                : Icons.error,
            color: ok == null
                ? null
                : ok
                ? Colors.green
                : theme.colorScheme.error,
          ),
          title: Text(label),
          trailing: ok == false && onFix != null
              ? TextButton(onPressed: onFix, child: Text(fix!))
              : null,
        );
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: Text(
                l10n.notifCheckTitle,
                style: theme.textTheme.titleMedium,
              ),
            ),
            row(
              s?.enabled,
              l10n.notifCheckAllowed,
              l10n.notifCheckFix,
              () async {
                await PrayerNotifications.requestPermissions();
                final after = await PrayerNotifications.status();
                // Refusée deux fois : Android ne redemande plus, on ouvre
                // les réglages de l'app.
                if (after.enabled == false) await Device.openAppSettings();
                await _refresh();
              },
            ),
            if (!PrayerNotifications.isIphone) ...[
              row(s?.exact, l10n.notifCheckExact, l10n.notifCheckFix, () async {
                await PrayerNotifications.requestPermissions();
                await _refresh();
              }),
              row(
                _battery == null ? null : !_battery!,
                l10n.notifCheckBattery,
                l10n.notifCheckFix,
                () async {
                  // Chez Honor et Huawei, « Autoriser » veut dire laisser le
                  // téléphone limiter l'app : on prévient avant d'ouvrir.
                  if (_appLaunch &&
                      !await showPopupConfirm(
                        context,
                        icon: Icons.battery_alert_outlined,
                        text: l10n.notifBatteryHonor,
                        action: l10n.notifBatteryHonorOpen,
                      )) {
                    return;
                  }
                  await Device.openBatterySettings();
                },
              ),
            ],
            // Android ne permet pas de lire ce réglage : on l'explique.
            if (_appLaunch)
              ListTile(
                dense: true,
                leading: const Icon(Icons.info_outline),
                title: Text(l10n.notifAppLaunchTitle),
                subtitle: Text(l10n.notifAppLaunchBody),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: Text(
                l10n.notifCheckPending(s?.pending ?? 0),
                style: theme.textTheme.bodySmall,
              ),
            ),
            if (PrayerNotifications.lastError != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                child: Text(
                  l10n.notifCheckError(PrayerNotifications.lastError!),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    icon: const Icon(Icons.notifications_active_outlined),
                    label: Text(l10n.notifTestNow),
                    onPressed: () async {
                      await PrayerNotifications.showTest(
                        l10n.notifTestTitle,
                        l10n.notifTestBody,
                      );
                      await _refresh();
                    },
                  ),
                  // Test différé : réservé aux testeurs.
                  if (reviewProgress.isTester)
                    OutlinedButton.icon(
                      icon: const Icon(Icons.schedule),
                      label: Text(l10n.notifTestLater),
                      onPressed: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        final text = l10n.notifTestLaterDone;
                        await PrayerNotifications.scheduleTest(
                          l10n.notifTestTitle,
                          l10n.notifTestBody,
                          settings: prayerSettings,
                          stopLabel: l10n.soundStop,
                        );
                        messenger.showSnackBar(SnackBar(content: Text(text)));
                        await _refresh();
                      },
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: Text(
                PrayerNotifications.isIphone
                    ? l10n.notifCheckHelpIphone
                    : l10n.notifCheckHelp,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bouton écouter / arrêter un son.
class _ListenButton extends StatefulWidget {
  const _ListenButton({super.key, required this.raw});

  final String? raw;

  @override
  State<_ListenButton> createState() => _ListenButtonState();
}

class _ListenButtonState extends State<_ListenButton> {
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final raw = widget.raw;
    if (raw == null || !PrayerNotifications.supported) {
      return const SizedBox(width: 48);
    }
    final on = SoundPreview.playing == raw;
    return IconButton(
      tooltip: on ? l10n.soundStop : l10n.soundListen,
      icon: Icon(on ? Icons.stop_circle_outlined : Icons.play_circle_outline),
      onPressed: () async {
        if (on) {
          await SoundPreview.stop();
        } else {
          setState(() => SoundPreview.playing = raw);
          await SoundPreview.play(raw);
        }
        if (mounted) setState(() {});
      },
    );
  }

  @override
  void dispose() {
    if (SoundPreview.playing == widget.raw) SoundPreview.stop();
    super.dispose();
  }
}

/// Choix du muezzin.
class _VoiceTile extends StatelessWidget {
  const _VoiceTile({
    required this.title,
    required this.voices,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final List<(String, String)> voices;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(title),
      subtitle: DropdownButton<String>(
        isExpanded: true,
        value: value,
        underline: const SizedBox.shrink(),
        items: [
          for (final (raw, name) in voices)
            DropdownMenuItem(
              value: raw,
              child: Text(name, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (v) {
          if (v != null) onChanged(v);
        },
      ),
      trailing: _ListenButton(key: ValueKey(value), raw: value),
    );
  }
}

/// Une prière : notification oui/non et son.
class _PrayerTile extends StatelessWidget {
  const _PrayerTile({required this.prayer});

  final PrayerName prayer;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final on = prayerSettings.notifies(prayer);
    return ListTile(
      title: Text(prayerLabel(l10n, prayer)),
      subtitle: on
          ? DropdownButton<PrayerSound>(
              isExpanded: true,
              value: prayerSettings.sound(prayer),
              underline: const SizedBox.shrink(),
              items: [
                for (final s in PrayerSettings.prayerSounds)
                  DropdownMenuItem(
                    value: s,
                    child: Text(switch (s) {
                      PrayerSound.adhan => l10n.soundAdhan,
                      PrayerSound.adhanShort => l10n.soundAdhanShort,
                      PrayerSound.bip => l10n.soundBip,
                      PrayerSound.system => l10n.soundSystem,
                      PrayerSound.silent => l10n.soundSilent,
                    }),
                  ),
              ],
              onChanged: (v) {
                if (v != null) prayerSettings.setSound(prayer, v);
              },
            )
          : null,
      trailing: Switch(
        value: on,
        onChanged: (v) => prayerSettings.setNotifies(prayer, v),
      ),
    );
  }
}

/// Son des rappels d'une section (publique pour les tests).
class ReminderSoundTile extends StatelessWidget {
  const ReminderSoundTile({super.key, required this.section});

  final String section;

  @override
  Widget build(BuildContext context) {
    // La tuile est const dans la liste : elle écoute elle-même les réglages,
    // sinon le son choisi ne s'affiche pas et la liste semble ne pas
    // réagir.
    return ListenableBuilder(
      listenable: prayerSettings,
      builder: (context, _) => _build(context),
    );
  }

  Widget _build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final value = prayerSettings.reminderSound(section);
    return ListTile(
      leading: const Icon(Icons.music_note_outlined),
      title: Text(l10n.soundReminders),
      subtitle: DropdownButton<ReminderSound>(
        isExpanded: true,
        value: value,
        underline: const SizedBox.shrink(),
        items: [
          for (final s in ReminderSound.values)
            DropdownMenuItem(
              value: s,
              child: Text(switch (s) {
                ReminderSound.cloche => l10n.soundCloche,
                ReminderSound.goutte => l10n.soundGoutte,
                ReminderSound.bip => l10n.soundBip,
                ReminderSound.system => l10n.soundSystem,
                ReminderSound.silent => l10n.soundSilent,
              }),
            ),
        ],
        onChanged: (v) {
          if (v != null) prayerSettings.setReminderSound(section, v);
        },
      ),
      trailing: _ListenButton(key: ValueKey(value), raw: value.raw),
    );
  }
}
