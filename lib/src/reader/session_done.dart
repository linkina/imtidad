import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/theme.dart';
import '../quran/text_tools.dart';
import '../wird/wird_store.dart';
import 'mushaf_reader_screen.dart';
import 'reading_timer.dart';

/// « Aujourd'hui : 3 / 5 pages », selon l'objectif du wird.
String wirdGoalLine(AppLocalizations l10n) => l10n.wirdToday(
  formatRead(wirdStore.todayAmount, wirdStore.unit),
  formatAmount(wirdStore.amount),
  unitLabel(l10n, wirdStore.unit),
);

/// Bilan de la séance après « J'ai fini », partagé par la lecture verset
/// par verset et la lecture par pages.
Future<void> showSessionDone(
  BuildContext context, {
  required String title,
  required int verses,
  required Duration time,
  required int hasanat,
  required String goalLine,
  required double goalRatio,
}) => showDialog<void>(
  context: context,
  builder: (context) {
    final l10n = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    return AlertDialog(
      icon: const Icon(Icons.check_circle, color: ImtidadColors.gold, size: 48),
      title: Text(title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(l10n.sessionVerses(verses)),
          Text(l10n.sessionTime(formatSession(time))),
          Text(l10n.sessionHasanat(compactCount(hasanat, lang))),
          const SizedBox(height: 8),
          Text(goalLine),
          const SizedBox(height: 8),
          LinearProgressIndicator(value: goalRatio),
        ],
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.ok),
        ),
      ],
    );
  },
);
