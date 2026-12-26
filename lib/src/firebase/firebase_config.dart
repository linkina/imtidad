import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Configuration du projet Firebase « imtidad-e7f1e », reprise de
/// android/app/google-services.json (valeurs publiques, propres à l'app).
/// La sécurité des données repose sur les règles Firestore (firestore.rules).
const FirebaseOptions imtidadFirebaseOptions = FirebaseOptions(
  apiKey: 'AIzaSyDIK-27ClDKEJhbe6KelTsX7Rmnd1_uUAI',
  appId: '1:14681798231:android:4c01dbfb143b4628e49512',
  messagingSenderId: '14681798231',
  projectId: 'imtidad-e7f1e',
  storageBucket: 'imtidad-e7f1e.firebasestorage.app',
);

/// App web « Imtidad web » enregistrée dans le même projet (valeurs publiques
/// données par la console Firebase).
const FirebaseOptions imtidadWebFirebaseOptions = FirebaseOptions(
  apiKey: 'AIzaSyB5oxgx1NqL7tg4KLfl_BZVmcwtsdcoP8c',
  authDomain: 'imtidad-e7f1e.firebaseapp.com',
  appId: '1:14681798231:web:d1dc203704a3296fe49512',
  messagingSenderId: '14681798231',
  projectId: 'imtidad-e7f1e',
  storageBucket: 'imtidad-e7f1e.firebasestorage.app',
);

/// App iPhone, à enregistrer dans le même projet (console Firebase → Add
/// app → iOS, com.imtidad.app). Null en attendant : l'app marche alors sans
/// compte ni cercles. Les options Android feraient planter l'app sur iPhone.
const FirebaseOptions? imtidadIosFirebaseOptions = null;

/// Configuration de cette plateforme, ou null si elle n'existe pas encore.
FirebaseOptions? get currentFirebaseOptions => kIsWeb
    ? imtidadWebFirebaseOptions
    : defaultTargetPlatform == TargetPlatform.iOS
    ? imtidadIosFirebaseOptions
    : imtidadFirebaseOptions;
