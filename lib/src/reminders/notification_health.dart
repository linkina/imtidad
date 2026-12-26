import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/compact_ui.dart';
import '../prayer/prayer_notifications.dart';
import 'notifications_screen.dart';

/// Ce qui empêche les notifications d'arriver à l'heure.
enum NotificationIssue {
  /// « Alarmes et rappels » n'est pas autorisé : heure approximative.
  inexact,

  /// Le téléphone a déjà livré une notification en retard.
  late,
}

/// Problème à signaler, avec sa clé : une fois l'avertissement fermé, on
/// n'en reparle que si un nouveau retard arrive. Rien sans notification
/// programmée.
(NotificationIssue, String)? notificationIssue({
  required bool? exact,
  required int pending,
  required DateTime? lastLate,
  required Set<String> dismissed,
}) {
  final found = [
    if (lastLate != null)
      (NotificationIssue.late, 'late:${lastLate.millisecondsSinceEpoch}'),
    if (exact == false && pending > 0) (NotificationIssue.inexact, 'inexact'),
  ];
  return found.where((f) => !dismissed.contains(f.$2)).firstOrNull;
}

/// Avertissement de l'Accueil quand le téléphone retarde les notifications.
/// Il mène à Plus → Notifications, où chaque réglage a son bouton
/// « Corriger ». Invisible le reste du temps.
class NotificationHealthCard extends StatefulWidget {
  const NotificationHealthCard({super.key});

  @override
  State<NotificationHealthCard> createState() => _NotificationHealthCardState();
}

class _NotificationHealthCardState extends State<NotificationHealthCard> {
  static const _key = 'notifications.healthDismissed';

  (NotificationIssue, String)? _issue;
  AppLifecycleListener? _lifecycle;

  @override
  void initState() {
    super.initState();
    if (!PrayerNotifications.supported) return;
    // Au retour des réglages du téléphone aussi.
    _lifecycle = AppLifecycleListener(onResume: _refresh);
    unawaited(_refresh());
  }

  @override
  void dispose() {
    _lifecycle?.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final status = await PrayerNotifications.status();
      final late = await PrayerNotifications.lastLate();
      if (!mounted) return;
      setState(() {
        _issue = notificationIssue(
          exact: status.exact,
          pending: status.pending,
          lastLate: late,
          dismissed: {...?prefs.getStringList(_key)},
        );
      });
    } catch (e) {
      debugPrint('État des notifications inconnu : $e');
    }
  }

  Future<void> _dismiss() async {
    final key = _issue?.$2;
    if (key == null) return;
    setState(() => _issue = null);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_key, [
      // Un seul retard retenu : le dernier.
      for (final k in prefs.getStringList(_key) ?? const <String>[])
        if (k.split(':').first != key.split(':').first) k,
      key,
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final issue = _issue;
    if (issue == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: NotificationHealthBanner(
        issue: issue.$1,
        onOpen: () async {
          final navigator = Navigator.of(context);
          await _dismiss();
          await navigator.push(
            MaterialPageRoute<void>(
              builder: (_) => const NotificationsScreen(),
            ),
          );
        },
        onClose: _dismiss,
      ),
    );
  }
}

class NotificationHealthBanner extends StatelessWidget {
  const NotificationHealthBanner({
    super.key,
    required this.issue,
    required this.onOpen,
    required this.onClose,
  });

  final NotificationIssue issue;
  final VoidCallback onOpen;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return CompactBanner(
      icon: Icons.notification_important_outlined,
      color: Theme.of(context).colorScheme.error,
      title: switch (issue) {
        NotificationIssue.late => l10n.notifHealthLate,
        NotificationIssue.inexact => l10n.notifHealthInexact,
      },
      subtitle: l10n.notifHealthFix,
      subtitleLines: 2,
      onTap: onOpen,
      trailing: IconButton(
        icon: const Icon(Icons.close),
        tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
        onPressed: onClose,
      ),
    );
  }
}
