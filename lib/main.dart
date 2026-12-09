import 'package:material_ui/material_ui.dart';

import 'src/app/imtidad_app.dart';
import 'src/firebase/review_sync.dart';
import 'src/review/review_progress.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  reviewProgress = await ReviewProgress.open();
  await ReviewSync.start(reviewProgress);
  runApp(const ImtidadApp());
}
