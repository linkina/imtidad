import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../adhkar/adhkar_store.dart';
import '../app/settings.dart';
import '../app/theme.dart';
import '../groups/groups_store.dart';
import '../hifz/hifz_store.dart';
import '../prayer/prayer_labels.dart';
import '../prayer/prayer_notifications.dart';
import '../prayer/prayer_settings.dart';
import '../siyam/siyam_store.dart';
import '../wird/wird_store.dart';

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
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.notifications_active_outlined),
                  label: Text(l10n.notificationsAllow),
                  onPressed: PrayerNotifications.requestPermissions,
                ),
              ),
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
            for (final p in PrayerName.values)
              if (p != PrayerName.sunrise)
                SwitchListTile(
                  value: prayerSettings.notifies(p),
                  title: Text(prayerLabel(l10n, p)),
                  onChanged: (v) => prayerSettings.setNotifies(p, v),
                ),
            section(l10n.tabWird, SectionColors.wird),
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
            _TimedSwitch(
              title: l10n.kahfReminder,
              value: appSettings.remindKahf,
              minutes: appSettings.kahfMinutes,
              onChanged: (v) => appSettings.setReminderPrefs(kahf: v),
              onTime: (m) => appSettings.setReminderPrefs(kahfMinutes: m),
            ),
            _TimedSwitch(
              title: l10n.mulkReminder,
              value: appSettings.remindMulk,
              minutes: appSettings.mulkMinutes,
              onChanged: (v) => appSettings.setReminderPrefs(mulk: v),
              onTime: (m) => appSettings.setReminderPrefs(mulkMinutes: m),
            ),
            section(l10n.tabAdhkar, SectionColors.adhkar),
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
            section(l10n.tabHifz, SectionColors.hifz),
            _TimedSwitch(
              title: l10n.hifzReminder,
              value: hifzStore.reminder,
              minutes: hifzStore.reminderMinutes,
              onChanged: (v) => hifzStore.setReminder(on: v),
              onTime: (m) => hifzStore.setReminder(minutes: m),
            ),
            section(l10n.groupsTitle, SectionColors.groups),
            _TimedSwitch(
              title: l10n.groupsRemindTitle,
              subtitle: l10n.groupsRemindSub,
              value: groupsStore.remind,
              minutes: groupsStore.remindMinutes,
              onChanged: groupsStore.setRemind,
              onTime: groupsStore.setRemindMinutes,
            ),
            section(l10n.tabSiyam, SectionColors.siyam),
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
        ),
      ),
    );
  }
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
