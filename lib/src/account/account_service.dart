import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../firebase/firebase_boot.dart';
import 'account_deletion.dart';

/// « Web client ID » OAuth du projet Firebase (Authentication → Google →
/// Web SDK configuration). Nécessaire pour la connexion Google sur Android.
/// Ce n'est pas un secret. Peut être fourni au build avec
/// --dart-define=IMTIDAD_GOOGLE_WEB_CLIENT_ID=...
const googleWebClientId = String.fromEnvironment(
  'IMTIDAD_GOOGLE_WEB_CLIENT_ID',
  defaultValue:
      '14681798231-to8cb15jhesdptc9pi2g60k8b1n3igt0.apps.googleusercontent.com',
);

enum LinkOutcome {
  /// Compte invité relié à Google (même identifiant, rien n'est perdu).
  linked,

  /// Annulé par la personne.
  cancelled,

  /// Ce compte Google est déjà relié à un autre profil : proposer d'y passer.
  alreadyUsed,

  /// Connexion Google pas encore configurée sur cette plateforme.
  unavailable,

  /// Échec (réseau, configuration).
  failed,
}

/// Compte de la personne : invité (anonyme) ou relié à Google.
class AccountService extends ChangeNotifier {
  AccountService._();

  static final instance = AccountService._();

  User? _user;
  AuthCredential? _pending;
  bool _googleReady = false;

  /// Détail technique du dernier échec de connexion Google (code renvoyé par
  /// Google ou Firebase), affiché à la personne pour pouvoir diagnostiquer.
  String? lastError;

  /// Vrai si le dernier « annulé » ne vient pas d'un geste de la personne
  /// (Google renvoie aussi « canceled » quand la configuration est refusée,
  /// juste après le choix du compte).
  bool get lastCancelLooksLikeError {
    final e = lastError?.toLowerCase();
    if (e == null) return false;
    return !e.contains('by the user') && !e.contains('user cancel');
  }

  User? get user => _user;

  bool get isGoogle =>
      _user?.providerData.any((p) => p.providerId == 'google.com') ?? false;

  String? get email => _user?.email;
  String? get displayName => _user?.displayName;
  String? get photoUrl => _user?.photoURL;

  /// La connexion Google est-elle possible ici ?
  bool get available =>
      kIsWeb ||
      (defaultTargetPlatform == TargetPlatform.android &&
          googleWebClientId.isNotEmpty);

  /// Suit l'état de connexion (après le démarrage de Firebase).
  Future<void> start() => _started ??= _start();
  Future<void>? _started;

  Future<void> _start() async {
    if (!await FirebaseBoot.ensure()) {
      _started = null; // on réessaiera à la prochaine ouverture
      return;
    }
    _user = FirebaseAuth.instance.currentUser;
    FirebaseAuth.instance.userChanges().listen((u) {
      _user = u;
      notifyListeners();
    });
    notifyListeners();
  }

  /// Relie le compte invité actuel à Google.
  Future<LinkOutcome> linkGoogle() async {
    if (!available) return LinkOutcome.unavailable;
    if (!await FirebaseBoot.ensure()) return LinkOutcome.failed;
    await start();
    final auth = FirebaseAuth.instance;
    final current = auth.currentUser;
    lastError = null;
    if (current == null) return LinkOutcome.failed;
    try {
      if (kIsWeb) {
        await current.linkWithPopup(GoogleAuthProvider());
      } else {
        final credential = await _androidCredential();
        if (credential == null) return LinkOutcome.cancelled;
        await current.linkWithCredential(credential);
      }
      await auth.currentUser?.reload();
      _user = auth.currentUser;
      notifyListeners();
      return LinkOutcome.linked;
    } on GoogleSignInException catch (e) {
      lastError = '${e.code.name}: ${e.description ?? ''}'.trim();
      debugPrint('Google : $e');
      if (e.code == GoogleSignInExceptionCode.canceled ||
          e.code == GoogleSignInExceptionCode.interrupted) {
        return LinkOutcome.cancelled;
      }
      return LinkOutcome.failed;
    } on FirebaseAuthException catch (e) {
      lastError = '${e.code}: ${e.message ?? ''}'.trim();
      switch (e.code) {
        case 'credential-already-in-use':
        case 'email-already-in-use':
          _pending = e.credential;
          return _pending == null
              ? LinkOutcome.failed
              : LinkOutcome.alreadyUsed;
        case 'provider-already-linked':
          return LinkOutcome.linked;
        case 'popup-closed-by-user':
        case 'cancelled-popup-request':
        case 'web-context-cancelled':
          return LinkOutcome.cancelled;
      }
      debugPrint('Google : ${e.code} ${e.message}');
      return LinkOutcome.failed;
    } catch (e) {
      lastError = '$e';
      debugPrint('Google : $e');
      return LinkOutcome.failed;
    }
  }

  /// Passe sur le profil déjà relié à ce compte Google (après
  /// [LinkOutcome.alreadyUsed]).
  Future<bool> switchToPending() async {
    final c = _pending;
    if (c == null) return false;
    try {
      await FirebaseAuth.instance.signInWithCredential(c);
      _pending = null;
      return true;
    } catch (e) {
      debugPrint('Google : $e');
      return false;
    }
  }

  void dropPending() => _pending = null;

  /// Se déconnecter : l'appareil repasse en invité (nouveau compte anonyme).
  Future<void> signOut() async {
    if (!kIsWeb && _googleReady) {
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {}
    }
    await FirebaseAuth.instance.signOut();
    await FirebaseAuth.instance.signInAnonymously();
  }

  /// Supprime le compte : données en ligne (cercles, fiche testeur) puis le
  /// compte Firebase. Un compte Google doit d'abord confirmer son identité
  /// (Firebase exige une connexion récente).
  Future<DeleteOutcome> deleteAccount() async {
    if (!await FirebaseBoot.ensure()) return DeleteOutcome.failed;
    await start();
    final auth = FirebaseAuth.instance;
    final current = auth.currentUser;
    if (current == null) return DeleteOutcome.failed;
    try {
      if (isGoogle) {
        if (kIsWeb) {
          await current.reauthenticateWithPopup(GoogleAuthProvider());
        } else {
          final credential = await _androidCredential();
          if (credential == null) return DeleteOutcome.cancelled;
          await current.reauthenticateWithCredential(credential);
        }
      }
      await AccountCloudData(current.uid).erase();
      await current.delete();
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled ||
          e.code == GoogleSignInExceptionCode.interrupted) {
        return DeleteOutcome.cancelled;
      }
      debugPrint('Suppression : $e');
      return DeleteOutcome.failed;
    } on FirebaseAuthException catch (e) {
      if (e.code == 'popup-closed-by-user' ||
          e.code == 'cancelled-popup-request' ||
          e.code == 'web-context-cancelled') {
        return DeleteOutcome.cancelled;
      }
      debugPrint('Suppression : ${e.code} ${e.message}');
      return DeleteOutcome.failed;
    } catch (e) {
      debugPrint('Suppression : $e');
      return DeleteOutcome.failed;
    }
    if (!kIsWeb && _googleReady) {
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {}
    }
    try {
      await auth.signInAnonymously();
    } catch (e) {
      debugPrint('Connexion invitée : $e');
    }
    _user = auth.currentUser;
    notifyListeners();
    return DeleteOutcome.deleted;
  }

  Future<AuthCredential?> _androidCredential() async {
    final google = GoogleSignIn.instance;
    if (!_googleReady) {
      await google.initialize(serverClientId: googleWebClientId);
      _googleReady = true;
    }
    final account = await google.authenticate();
    final idToken = account.authentication.idToken;
    if (idToken == null) {
      lastError = 'no idToken';
      return null;
    }
    return GoogleAuthProvider.credential(idToken: idToken);
  }
}

enum DeleteOutcome {
  /// Compte et données en ligne supprimés ; l'appareil repasse en invité.
  deleted,

  /// Annulé (reconnexion Google refusée).
  cancelled,

  /// Échec (réseau…) : rien n'est perdu côté compte, réessayer.
  failed,
}

final account = AccountService.instance;
