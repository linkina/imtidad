import 'package:material_ui/material_ui.dart';

import '../app/settings.dart';
import 'mushaf_reader_screen.dart';

/// Onglet Mushaf, montré après le choix « Lecture libre » : la lecture
/// libre par pages (rien n'est compté), ouverte là où on s'était arrêté, avec Aller à, la recherche et les marque-pages. Elle suit la
/// riwaya choisie en haut des autres onglets.
class QuranTab extends StatelessWidget {
  const QuranTab({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appSettings,
      builder: (context, _) {
        final riwaya = appSettings.riwaya;
        return MushafReaderScreen(
          key: ValueKey(riwaya),
          riwaya: riwaya,
          mode: ReaderMode.free,
          inTab: true,
        );
      },
    );
  }
}
