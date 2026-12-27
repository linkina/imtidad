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

/// App iPhone, reprise de GoogleService-Info.plist (valeurs publiques).
/// [FirebaseOptions.iosClientId] sert à la connexion Google ; son adresse de
/// retour est dans ios/Runner/Info.plist. Les options Android feraient
/// planter l'app sur iPhone.
const FirebaseOptions imtidadIosFirebaseOptions = FirebaseOptions(
  apiKey: 'AIzaSyBCXEbkOSQUUWZdNQTK_P25QdpkwHFyM2s',
  appId: '1:14681798231:ios:1590f96038b738d8e49512',
  messagingSenderId: '14681798231',
  projectId: 'imtidad-e7f1e',
  storageBucket: 'imtidad-e7f1e.firebasestorage.app',
  iosBundleId: 'com.imtidad.app',
  iosClientId:
      '14681798231-e6esmus32juhe1cu31drse567u4tjqkj.apps.googleusercontent.com',
);

/// Configuration de cette plateforme.
FirebaseOptions get currentFirebaseOptions => kIsWeb
    ? imtidadWebFirebaseOptions
    : defaultTargetPlatform == TargetPlatform.iOS
    ? imtidadIosFirebaseOptions
    : imtidadFirebaseOptions;
