import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show Locale, WidgetsFlutterBinding;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import '../../l10n/gen/app_localizations.dart';
import '../firebase/firebase_config.dart';
import '../firebase/review_sync.dart';

/// Messages « Nous contacter » côté admin : nombre de messages non traités
/// (pastilles du menu Plus) et vérification en arrière-plan toutes les
/// 15 minutes environ, avec une notification quand il en arrive.
///
/// Sans serveur : c'est le téléphone de l'admin qui va voir Firestore.
class ContactInbox extends ChangeNotifier {
  bool _admin = false;
  int _unread = 0;

  /// L'utilisateur est admin (lu dans Firestore `admins`).
  bool get isAdmin => _admin;

  /// Messages encore « nouveaux » (pas marqués traités).
  int get unread => _admin ? _unread : 0;

  Future<void>? _running;

  /// Relit le statut admin et le nombre de messages non traités, puis
  /// active (ou arrête) la vérification en arrière-plan.
  Future<void> refresh({String? lang}) =>
      _running ??= _refresh(lang).whenComplete(() => _running = null);

  Future<void> _refresh(String? lang) async {
    final sync = ReviewSync.instance;
    if (sync == null) return;
    try {
      final admin = await sync.isAdmin();
      var unread = 0;
      if (admin) {
        final agg = await FirebaseFirestore.instance
            .collection('messages')
            .where('status', isEqualTo: 'new')
            .count()
            .get();
        unread = agg.count ?? 0;
      }
      if (admin != _admin || unread != _unread) {
        _admin = admin;
        _unread = unread;
        notifyListeners();
      }
      await InboxWatch.apply(enabled: admin, lang: lang);
    } catch (e) {
      debugPrint('Messages non vérifiés : $e');
    }
  }

  /// Après « Traité » : un message de moins sans attendre le réseau.
  void markedDone() {
    if (_unread == 0) return;
    _unread--;
    notifyListeners();
  }
}

final contactInbox = ContactInbox();

/// Nouveaux messages à annoncer : encore « nouveaux » et arrivés après
/// [sinceMs] (le dernier déjà annoncé ou vu). Les plus récents d'abord.
List<Map<String, dynamic>> freshMessages(
  List<Map<String, dynamic>> latest,
  int sinceMs,
) => [
  for (final m in latest)
    if (m['status'] == 'new' && _millis(m['createdAt']) > sinceMs) m,
];

/// Date la plus récente des messages, en millisecondes (0 si aucune).
int newestMillis(Iterable<Map<String, dynamic>> messages) => messages.fold(
  0,
  (max, m) => _millis(m['createdAt']) > max ? _millis(m['createdAt']) : max,
);

int _millis(Object? t) => switch (t) {
  Timestamp t => t.millisecondsSinceEpoch,
  DateTime d => d.millisecondsSinceEpoch,
  int ms => ms,
  _ => 0,
};

/// Vérification périodique (Android, WorkManager) des nouveaux messages.
abstract final class InboxWatch {
  static const _task = 'imtidad-inbox';
  static const _langKey = 'inbox.lang';
  static const _sinceKey = 'inbox.notifiedUntil';

  /// Numéro de la notification « nouveaux messages ».
  static const notificationId = 1990;

  /// Adresse ouverte en touchant la notification.
  static const payload = 'imtidad://messages';

  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static bool? _enabled;

  /// Active ou arrête la tâche (une seule fois par lancement de l'app).
  static Future<void> apply({required bool enabled, String? lang}) async {
    if (!supported) return;
    final prefs = await SharedPreferences.getInstance();
    if (lang != null) await prefs.setString(_langKey, lang);
    if (_enabled == enabled) return;
    _enabled = enabled;
    await Workmanager().initialize(inboxCallbackDispatcher);
    if (enabled) {
      await Workmanager().registerPeriodicTask(
        _task,
        _task,
        frequency: const Duration(minutes: 15),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
        constraints: Constraints(networkType: NetworkType.connected),
      );
    } else {
      await Workmanager().cancelByUniqueName(_task);
    }
  }

  /// La liste a été ouverte : les messages présents ne sont plus annoncés
  /// et la notification disparaît.
  static Future<void> seen(List<Map<String, dynamic>> latest) async {
    if (!supported) return;
    final prefs = await SharedPreferences.getInstance();
    final newest = newestMillis(latest);
    if (newest > (prefs.getInt(_sinceKey) ?? 0)) {
      await prefs.setInt(_sinceKey, newest);
    }
    await FlutterLocalNotificationsPlugin().cancel(id: notificationId);
  }

  /// Exécuté en arrière-plan : lit les derniers messages et annonce ceux
  /// qui sont arrivés depuis la dernière fois.
  static Future<void> check() async {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(options: currentFirebaseOptions);
    }
    // Pas de connexion anonyme ici : seul le compte admin peut lire.
    final user = await FirebaseAuth.instance.authStateChanges().first;
    if (user == null) return;
    final snap = await FirebaseFirestore.instance
        .collection('messages')
        .orderBy('createdAt', descending: true)
        .limit(50)
        .get();
    final latest = [for (final d in snap.docs) d.data()];
    final prefs = await SharedPreferences.getInstance();
    final fresh = freshMessages(latest, prefs.getInt(_sinceKey) ?? 0);
    if (fresh.isEmpty) return;
    final l10n = lookupAppLocalizations(
      Locale(prefs.getString(_langKey) ?? 'fr'),
    );
    final unread = latest.where((m) => m['status'] == 'new').length;
    final plugin = FlutterLocalNotificationsPlugin();
    await plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
    final text = '${fresh.first['message'] ?? ''}';
    await plugin.show(
      id: notificationId,
      title: l10n.inboxNotifTitle(unread),
      body: text,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          'inbox',
          l10n.inboxNotifChannel,
          importance: Importance.high,
          priority: Priority.high,
          number: unread,
          styleInformation: BigTextStyleInformation(text),
        ),
      ),
      payload: payload,
    );
    await prefs.setInt(_sinceKey, newestMillis(fresh));
  }
}

@pragma('vm:entry-point')
void inboxCallbackDispatcher() {
  Workmanager().executeTask((task, _) async {
    WidgetsFlutterBinding.ensureInitialized();
    try {
      await InboxWatch.check();
    } catch (e) {
      debugPrint('Vérification des messages impossible : $e');
    }
    return true;
  });
}
