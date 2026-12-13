import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/settings.dart';
import '../app/theme.dart';
import '../quran/kfgqpc_document.dart';
import '../quran/quran_repository.dart';
import '../reader/mushaf_reader_screen.dart';
import '../reader/verse_reader_screen.dart';
import '../wird/wird_store.dart';
import 'ramadan_wird.dart';

/// Arrondi à une décimale, pour « 1,4 / 2 khatmas ».
double roundedKhatmas(double k) => (k * 10).floorToDouble() / 10;

/// Ouvre le wird de Ramadan à sa position : la lecture compte dans la
/// journée sans déplacer le wird habituel.
Future<void> openRamadanWird(BuildContext context) async {
  final riwaya = ramadanWird.riwaya;
  if (riwaya == null) return;
  final text = await quranRepository.load(riwaya);
  if (!context.mounted) return;
  void onRead(List<int> read) => ramadanWird.advance(text, read);
  final start = ramadanWird.position.clamp(0, text.verseCount - 1);
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => wirdStore.versePerVerse
          ? VerseReaderScreen(
              riwaya: riwaya,
              initialIndex: start,
              onRead: onRead,
            )
          : MushafReaderScreen(
              riwaya: riwaya,
              mode: ReaderMode.challenge,
              initialVerseIndex: start,
              onRead: onRead,
            ),
    ),
  );
}

/// Question du début de Ramadan : combien de khatmas pendant le mois.
/// Sert aussi à changer le nombre de khatmas en cours de mois.
Future<void> showRamadanSetup(BuildContext context) async {
  final period = currentRamadan();
  if (period == null) return;
  final changing = ramadanWird.active(period);
  final riwaya = changing ? ramadanWird.riwaya! : appSettings.riwaya;
  final text = await quranRepository.load(riwaya);
  if (!context.mounted) return;
  var goal = changing ? ramadanWird.goal : 1;
  final choice = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    builder: (context) {
      final l10n = AppLocalizations.of(context);
      final theme = Theme.of(context);
      return StatefulBuilder(
        builder: (context, setState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  changing ? l10n.ramadanChangeGoal : l10n.ramadanSetupTitle,
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: ImtidadColors.deepGold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(l10n.ramadanSetupIntro),
                const SizedBox(height: 16),
                Center(
                  child: SegmentedButton<int>(
                    segments: [
                      for (final n in [1, 2, 3, 4, 5])
                        ButtonSegment(value: n, label: Text('$n')),
                    ],
                    selected: {goal},
                    onSelectionChanged: (s) => setState(() => goal = s.first),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  l10n.ramadanSetupPages(
                    _pagesFor(text, period, goal, changing).round(),
                  ),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 8,
                  children: [
                    if (!changing) ...[
                      TextButton(
                        onPressed: () => Navigator.pop(context, 'no'),
                        child: Text(l10n.ramadanSetupNo),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text(l10n.ramadanSetupLater),
                      ),
                    ] else
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text(l10n.cancel),
                      ),
                    FilledButton(
                      onPressed: () => Navigator.pop(context, 'start'),
                      child: Text(changing ? l10n.ok : l10n.ramadanSetupStart),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
  if (choice == 'no') {
    await ramadanWird.decline(period);
  } else if (choice == 'start') {
    changing
        ? await ramadanWird.setGoal(goal)
        : await ramadanWird.start(period, goal, riwaya);
  }
}

double _pagesFor(
  QuranText text,
  RamadanPeriod period,
  int goal,
  bool changing,
) {
  final now = DateTime.now();
  if (!changing) return RamadanWird.previewPages(text, period, goal, now);
  // Calcul avec le nouveau nombre de khatmas, sans rien enregistrer.
  return ramadanWird.withGoal(goal).today(text, period, now).goal;
}

/// Carte du wird de Ramadan, sous le wird habituel (rien hors Ramadan).
class RamadanWirdCard extends StatelessWidget {
  const RamadanWirdCard({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([ramadanWird, wirdStore, appSettings]),
      builder: (context, _) {
        final period = currentRamadan();
        if (period == null) return const SizedBox.shrink();
        final l10n = AppLocalizations.of(context);
        final theme = Theme.of(context);
        if (ramadanWird.needsQuestion(period)) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _GoldCard(
              child: ListTile(
                leading: const Icon(Icons.nightlight_round, color: _goldInk),
                title: Text(l10n.ramadanSetupTitle),
                subtitle: Text(l10n.ramadanSetupCard),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => showRamadanSetup(context),
              ),
            ),
          );
        }
        final riwaya = ramadanWird.riwaya;
        if (!ramadanWird.active(period) || riwaya == null) {
          return const SizedBox.shrink();
        }
        return FutureBuilder<QuranText>(
          future: quranRepository.load(riwaya),
          builder: (context, snap) {
            final text = snap.data;
            if (text == null) return const SizedBox.shrink();
            final today = ramadanWird.today(text, period, DateTime.now());
            final done = ramadanWird.khatmasDone(text);
            final finished = done >= ramadanWird.goal;
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _GoldCard(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.nightlight_round, color: _goldInk),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              l10n.ramadanWirdTitle,
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: _goldInk,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: l10n.ramadanChangeGoal,
                            icon: const Icon(Icons.tune),
                            onPressed: () => showRamadanSetup(context),
                          ),
                        ],
                      ),
                      Text(
                        l10n.ramadanKhatmaCount(
                          roundedKhatmas(done),
                          ramadanWird.goal,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          minHeight: 6,
                          value: (done / ramadanWird.goal).clamp(0, 1),
                          color: ImtidadColors.deepGold,
                          backgroundColor: Colors.white.withValues(alpha: 0.5),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        finished
                            ? l10n.ramadanWirdFinished
                            : l10n.ramadanWirdToday(
                                today.read.floor(),
                                today.goal.round(),
                              ),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: _goldInk,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: ImtidadColors.deepGold,
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.menu_book),
                          label: Text(l10n.challengeRead),
                          onPressed: () => openRamadanWird(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

/// Encre brun foncé, lisible sur le fond doré plein.
const _goldInk = Color(0xFF3B2A05);

/// Carte jaune doré du wird de Ramadan, pour qu'elle ressorte sous le wird
/// habituel : fond doré plein (même couleur en thème clair et sombre) avec
/// des petites lumières façon lucioles derrière le contenu.
class _GoldCard extends StatelessWidget {
  const _GoldCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final theme = base.copyWith(
      colorScheme: base.colorScheme.copyWith(
        onSurface: _goldInk,
        onSurfaceVariant: _goldInk.withValues(alpha: 0.8),
      ),
      textTheme: base.textTheme.apply(
        bodyColor: _goldInk,
        displayColor: _goldInk,
      ),
      iconTheme: const IconThemeData(color: _goldInk),
    );
    return Card(
      color: ImtidadColors.lightGold,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: ImtidadColors.gold, width: 1.5),
      ),
      child: CustomPaint(
        painter: const FirefliesPainter(),
        child: Theme(
          data: theme,
          child: DefaultTextStyle.merge(
            style: const TextStyle(color: _goldInk),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Petites lumières douces, comme des lucioles, dessinées derrière le
/// contenu de la carte de Ramadan. Positions fixes, en fraction de la carte.
class FirefliesPainter extends CustomPainter {
  const FirefliesPainter();

  // (x, y, rayon)
  static const _flies = [
    (0.06, 0.18, 2.2),
    (0.15, 0.78, 1.6),
    (0.24, 0.40, 2.8),
    (0.33, 0.12, 1.4),
    (0.41, 0.88, 2.0),
    (0.52, 0.30, 1.6),
    (0.60, 0.66, 2.6),
    (0.68, 0.14, 1.8),
    (0.76, 0.50, 1.4),
    (0.84, 0.84, 2.2),
    (0.91, 0.26, 2.6),
    (0.96, 0.62, 1.6),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final glow = Paint();
    final core = Paint()..color = const Color(0xFFFFFDF0);
    for (final (x, y, r) in _flies) {
      final c = Offset(x * size.width, y * size.height);
      glow
        ..color = const Color(0xFFFFF4B8).withValues(alpha: 0.9)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 2.4);
      canvas.drawCircle(c, r * 2.6, glow);
      canvas.drawCircle(c, r * 0.9, core);
    }
  }

  @override
  bool shouldRepaint(FirefliesPainter oldDelegate) => false;
}
