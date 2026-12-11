import 'package:material_ui/material_ui.dart';

import 'src/app/imtidad_app.dart';
import 'src/app/settings.dart';
import 'src/firebase/review_sync.dart';
import 'src/review/review_progress.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  appSettings = await AppSettings.open();
  reviewProgress = await ReviewProgress.open();
  // Pas plus de quelques secondes d'attente si le réseau manque.
  await ReviewSync.start(reviewProgress)
      .timeout(const Duration(seconds: 8), onTimeout: () {});
  runApp(const ImtidadApp());
}
