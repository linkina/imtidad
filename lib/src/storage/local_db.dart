import 'package:sembast/sembast.dart';

import 'db_factory_io.dart' if (dart.library.js_interop) 'db_factory_web.dart';

/// Base locale de l'app (marque-pages, wird) : un fichier sur Android et
/// iOS, IndexedDB dans le navigateur.
Future<Database> openLocalDb() => openPlatformDatabase('imtidad.db');
