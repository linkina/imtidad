import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show Locale, WidgetsFlutterBinding;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import '../../l10n/gen/app_localizations.dart';
import '../events/eid_watch.dart';
import '../firebase/firebase_config.dart';
import '../firebase/review_sync.dart';
import 'contact_screen.dart' show ContactMessages, millisOf;

/// Messages « Nous contacter », dans les deux sens :
/// - admin : nombre de messages non traités (pastilles du menu Plus) ;
/// - auteur : réponses de l'admin pas encore lues.
///
/// Sans serveur : le téléphone vérifie Firestore en arrière-plan toutes les
/// 15 minutes environ et affiche une notification (voir [InboxWatch]).
class ContactInbox extends ChangeNotifier {
  bool _admin = false;
  int _unread = 0;
  int _replies = 0;

  /// L'utilisateur est admin (lu dans Firestore `admins`).
  bool get isAdmin => _admin;

  /// Admin : messages encore « nouveaux » (pas marqués traités).
  int get unread => _admin ? _unread : 0;

  /// Auteur : réponses de l'admin pas encore lues.
  int get unreadReplies => _replies;

  /// Pastille de l'onglet Plus.
  int get badge => unread + _replies;

  Future<void>? _running;

  /// Relit le statut admin, les messages à traiter et les réponses reçues,
  /// puis active (ou arrête) la vérification en arrière-plan.
  Future<void> refresh({String? lang}) =>
      _running ??= _refresh(lang).whenComplete(() => _running = null);

  Future<void> _refresh(String? lang) async {
    final sync = ReviewSync.instance;
    if (sync == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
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
      var replies = 0;
      var awaiting = false;
      if (prefs.getBool(InboxWatch.sentKey) ?? false) {
        final mine = await ContactMessages.mine();
        replies = unseenReplies(
          mine,
          prefs.getInt(InboxWatch.repliesSeenKey) ?? 0,
        ).length;
        awaiting = mine.any((m) => ((m['reply'] as String?) ?? '').isEmpty);
      }
      if (admin != _admin || unread != _unread || replies != _replies) {
        _admin = admin;
        _unread = unread;
        _replies = replies;
        notifyListeners();
      }
      await InboxWatch.apply(admin: admin, awaiting: awaiting, lang: lang);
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

  /// « Mes messages » ouvert : les réponses affichées sont lues.
  Future<void> repliesSeen(List<Map<String, dynamic>> mine) async {
    await InboxWatch.repliesSeen(mine);
    if (_replies != 0) {
      _replies = 0;
      notifyListeners();
    }
  }
}

final contactInbox = ContactInbox();

/// Nouveaux messages à annoncer à l'admin : encore « nouveaux » et arrivés
/// après [sinceMs] (le dernier déjà annoncé ou vu). Les plus récents
/// d'abord.
List<Map<String, dynamic>> freshMessages(
  List<Map<String, dynamic>> latest,
  int sinceMs,
) => [
  for (final m in latest)
    if (m['status'] == 'new' && millisOf(m['createdAt']) > sinceMs) m,
];

/// Réponses de l'admin arrivées après [sinceMs].
List<Map<String, dynamic>> unseenReplies(
  List<Map<String, dynamic>> mine,
  int sinceMs,
) => [
  for (final m in mine)
    if (((m['reply'] as String?) ?? '').isNotEmpty &&
        millisOf(m['repliedAt']) > sinceMs)
      m,
];

/// Date la plus récente du champ [field] des messages, en millisecondes
/// (0 si aucune).
int newestMillis(
  Iterable<Map<String, dynamic>> messages, [
  String field = 'createdAt',
]) => messages.fold(0, (max, m) {
  final t = millisOf(m[field]);
  return t > max ? t : max;
});

/// Vérification périodique (Android, WorkManager) : nouveaux messages pour
/// l'admin, réponses de l'admin pour l'auteur d'un message.
abstract final class InboxWatch {
  static const _task = 'imtidad-inbox';
  static const _langKey = 'inbox.lang';
  static const _adminKey = 'inbox.admin';
  static const _awaitingKey = 'contact.awaiting';
  static const _sinceKey = 'inbox.notifiedUntil';
  static const _repliesNotifiedKey = 'contact.repliesNotified';

  /// Un message a déjà été envoyé depuis ce téléphone.
  static const sentKey = 'contact.sent';

  /// Date de la dernière réponse lue dans « Mes messages ».
  static const repliesSeenKey = 'contact.repliesSeen';

  /// Numéros des notifications « nouveaux messages » et « réponse ».
  static const notificationId = 1990;
  static const replyNotificationId = 1991;

  /// Adresses ouvertes en touchant les notifications.
  static const payload = 'imtidad://messages';
  static const replyPayload = 'imtidad://contact';

  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static bool? _enabled;

  /// Active ou arrête la tâche : utile pour l'admin, et pour l'auteur
  /// d'un message tant qu'il attend une réponse.
  static Future<void> apply({
    required bool admin,
    bool awaiting = false,
    String? lang,
  }) async {
    if (!supported) return;
    final prefs = await SharedPreferences.getInstance();
    if (lang != null) await prefs.setString(_langKey, lang);
    await prefs.setBool(_adminKey, admin);
    await prefs.setBool(_awaitingKey, awaiting);
    final enabled = admin || awaiting;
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

  /// Un message vient d'être envoyé : on surveille la réponse.
  static Future<void> sent(String lang) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(sentKey, true);
    if (!supported) return;
    await apply(
      admin: prefs.getBool(_adminKey) ?? false,
      awaiting: true,
      lang: lang,
    );
  }

  /// Admin : la liste a été ouverte, les messages présents ne sont plus
  /// annoncés et la notification disparaît.
  static Future<void> seen(List<Map<String, dynamic>> latest) async {
    if (!supported) return;
    final prefs = await SharedPreferences.getInstance();
    final newest = newestMillis(latest);
    if (newest > (prefs.getInt(_sinceKey) ?? 0)) {
      await prefs.setInt(_sinceKey, newest);
    }
    await FlutterLocalNotificationsPlugin().cancel(id: notificationId);
  }

  /// Auteur : « Mes messages » a été ouvert, les réponses sont lues.
  static Future<void> repliesSeen(List<Map<String, dynamic>> mine) async {
    final prefs = await SharedPreferences.getInstance();
    final newest = newestMillis(mine, 'repliedAt');
    for (final key in [repliesSeenKey, _repliesNotifiedKey]) {
      if (newest > (prefs.getInt(key) ?? 0)) await prefs.setInt(key, newest);
    }
    if (supported) {
      await FlutterLocalNotificationsPlugin().cancel(id: replyNotificationId);
    }
  }

  /// Exécuté en arrière-plan.
  static Future<void> check() async {
    final options = currentFirebaseOptions;
    if (options == null) return;
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(options: options);
    }
    // Pas de connexion anonyme ici : on garde le compte du téléphone.
    final user = await FirebaseAuth.instance.authStateChanges().first;
    if (user == null) return;
    final prefs = await SharedPreferences.getInstance();
    final l10n = lookupAppLocalizations(
      Locale(prefs.getString(_langKey) ?? 'fr'),
    );
    final plugin = FlutterLocalNotificationsPlugin();
    await plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
    if (prefs.getBool(_adminKey) ?? false) {
      await _checkAdmin(prefs, l10n, plugin);
    }
    if (prefs.getBool(_awaitingKey) ?? false) {
      await _checkReplies(prefs, l10n, plugin, user.uid);
    }
  }

  static Future<void> _checkAdmin(
    SharedPreferences prefs,
    AppLocalizations l10n,
    FlutterLocalNotificationsPlugin plugin,
  ) async {
    final snap = await FirebaseFirestore.instance
        .collection('messages')
        .orderBy('createdAt', descending: true)
        .limit(50)
        .get();
    final latest = [for (final d in snap.docs) d.data()];
    final fresh = freshMessages(latest, prefs.getInt(_sinceKey) ?? 0);
    if (fresh.isEmpty) return;
    final unread = latest.where((m) => m['status'] == 'new').length;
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

  static Future<void> _checkReplies(
    SharedPreferences prefs,
    AppLocalizations l10n,
    FlutterLocalNotificationsPlugin plugin,
    String uid,
  ) async {
    final snap = await FirebaseFirestore.instance
        .collection('messages')
        .where('senderUid', isEqualTo: uid)
        .get();
    final mine = [for (final d in snap.docs) d.data()];
    final fresh = unseenReplies(mine, prefs.getInt(_repliesNotifiedKey) ?? 0);
    if (fresh.isNotEmpty) {
      fresh.sort(
        (a, b) => millisOf(b['repliedAt']).compareTo(millisOf(a['repliedAt'])),
      );
      final text = '${fresh.first['reply']}';
      await plugin.show(
        id: replyNotificationId,
        title: l10n.contactReplyNotifTitle,
        body: text,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            'contact_replies',
            l10n.contactReplyChannel,
            importance: Importance.high,
            priority: Priority.high,
            styleInformation: BigTextStyleInformation(text),
          ),
        ),
        payload: replyPayload,
      );
      await prefs.setInt(_repliesNotifiedKey, newestMillis(fresh, 'repliedAt'));
    }
    // Plus rien en attente : on arrête de vérifier pour ce compte.
    if (!mine.any((m) => ((m['reply'] as String?) ?? '').isEmpty)) {
      await prefs.setBool(_awaitingKey, false);
    }
  }
}

@pragma('vm:entry-point')
void inboxCallbackDispatcher() {
  Workmanager().executeTask((task, _) async {
    WidgetsFlutterBinding.ensureInitialized();
    try {
      await (task == EidWatch.task ? EidWatch.check() : InboxWatch.check());
    } catch (e) {
      debugPrint('Vérification en arrière-plan impossible : $e');
    }
    return true;
  });
}
