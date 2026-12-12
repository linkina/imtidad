import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/settings.dart';
import '../app/theme.dart';
import '../quran/quran_repository.dart';
import 'moroccan_pattern.dart';

/// En-tête commun : « امتداد » (ou « Imtidad » en fr/en) en or, slogan et choix de riwaya
/// (حفص / ورش), toujours accessibles en haut de l'écran.
PreferredSizeWidget buildTopBar(
  BuildContext context, {
  List<Widget> actions = const [],
}) {
  final l10n = AppLocalizations.of(context);
  final lang = Localizations.localeOf(context).languageCode;
  return AppBar(
    toolbarHeight: 64,
    centerTitle: false,
    flexibleSpace: const MoroccanBanner(),
    title: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Nom en arabe pour l'interface arabe, en lettres latines sinon.
        Text(
          lang == 'ar' ? 'امتداد' : 'Imtidad',
          textDirection: lang == 'ar' ? TextDirection.rtl : TextDirection.ltr,
          // Logo : écriture ruqʿa (Aref Ruqaa, licence OFL).
          style: const TextStyle(
            fontFamily: 'Aref Ruqaa',
            fontSize: 28,
            height: 1.1,
            fontWeight: FontWeight.bold,
            color: ImtidadColors.gold,
          ),
        ),
        Text(
          l10n.appSlogan,
          style: TextStyle(
            fontSize: 12,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    ),
    actions: [
      ...actions,
      Padding(
        padding: const EdgeInsetsDirectional.only(end: 8),
        child: SegmentedButton<Riwaya>(
          showSelectedIcon: false,
          style: SegmentedButton.styleFrom(
            foregroundColor: Theme.of(context).colorScheme.onSurface,
            selectedForegroundColor: Colors.white,
            selectedBackgroundColor: Theme.of(context).colorScheme.primary,
            side: BorderSide(color: Theme.of(context).colorScheme.primary),
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          segments: [
            ButtonSegment(
              value: Riwaya.hafs,
              label: Text(l10n.riwayaHafs, softWrap: false),
            ),
            ButtonSegment(
              value: Riwaya.warsh,
              label: Text(l10n.riwayaWarsh, softWrap: false),
            ),
          ],
          selected: {appSettings.riwaya},
          onSelectionChanged: (s) => appSettings.setRiwaya(s.first),
        ),
      ),
    ],
  );
}
