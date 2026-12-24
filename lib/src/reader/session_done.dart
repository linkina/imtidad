import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/popup.dart';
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
    return PopupDialog(
      icon: Icons.check_rounded,
      title: Text(title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            spacing: 8,
            children: [
              _Stat(
                Icons.menu_book_outlined,
                SectionColors.wird,
                '$verses',
                l10n.sessionStatVerses,
              ),
              _Stat(
                Icons.schedule,
                SectionColors.coran,
                formatSession(time),
                l10n.sessionStatTime,
              ),
              _Stat(
                Icons.auto_awesome,
                ImtidadColors.gold,
                compactCount(hasanat, lang),
                l10n.sessionStatHasanat,
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            goalLine,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: goalRatio,
            minHeight: 8,
            borderRadius: BorderRadius.circular(8),
          ),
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

/// Chiffre du bilan dans une vignette teintée.
class _Stat extends StatelessWidget {
  const _Stat(this.icon, this.color, this.value, this.label);

  final IconData icon;
  final Color color;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
          ),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    ),
  );
}
