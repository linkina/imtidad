import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import 'firebase_config.dart';

/// Démarre Firebase une seule fois (Android, iPhone ou web), avec une connexion
/// anonyme. Renvoie false sans réseau.
abstract final class FirebaseBoot {
  static Future<bool>? _ready;

  static Future<bool> ensure() => _ready ??= _start();

  static Future<bool> _start() async {
    final options = currentFirebaseOptions;
    if (options == null) return false;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(options: options);
      }
      final auth = FirebaseAuth.instance;
      if (auth.currentUser == null) await auth.signInAnonymously();
      return true;
    } catch (e) {
      debugPrint('Firebase indisponible : $e');
      _ready = null; // on réessaiera plus tard
      return false;
    }
  }
}
