import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../adhkar/adhkar_data.dart';
import '../adhkar/adhkar_store.dart';
import '../app/device.dart';
import '../app/settings.dart';
import '../app/theme.dart';
import '../quran/kfgqpc_document.dart';
import '../quran/quran_repository.dart';
import 'challenge_control.dart';
import 'challenges.dart';
import 'dhikr_challenges.dart';
import 'month_tasbih.dart';

/// Base d'adhkar et mushaf de la riwaya choisie (pour les formules lues
/// dans le Coran).
Future<(AdhkarData, QuranText)> _loadTexts() async {
  final riwaya = appSettings.riwaya;
  return (await AdhkarData.load(), await quranRepository.load(riwaya));
}

/// Police du texte d'une formule : celle du mushaf pour un verset.
String _fontOf(TasbihFormula f) =>
    f.quran != null ? appSettings.riwaya.fontFamily : dhikrFontFamily;

/// Défi du tasbih des mois sacrés : les formules dans des encadrés, l'une
/// sous l'autre, avec leur compte de la période.
class SacredTasbihScreen extends StatelessWidget {
  const SacredTasbihScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final now = DateTime.now();
    final adj = appSettings.hijriAdjust;
    return TasbihChallengeScreen(
      title: l10n.challengeSacredTasbih,
      formulas: sacredFormulas,
      period: monthTasbihPeriod(now, adj),
      open: challengeOpen(ChallengeId.sacredTasbih, now, adj),
      notNow: l10n.sacredTasbihNotNow,
    );
  }
}

/// Défi tasbih créé dans la console Firebase.
class CustomTasbihScreen extends StatelessWidget {
  const CustomTasbihScreen({super.key, required this.challenge});

  final CustomChallenge challenge;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    return TasbihChallengeScreen(
      title: CustomChallenge.pick(challenge.title, lang),
      formulas: challenge.formulas,
      period: challenge.period,
      open: challenge.isOpen(DateTime.now()),
      notNow: l10n.challengeNotNow,
    );
  }
}

/// Page d'un défi tasbih : les formules dans des encadrés, l'une sous
/// l'autre, avec leur compte. Un appui ouvre le compteur.
class TasbihChallengeScreen extends StatelessWidget {
  const TasbihChallengeScreen({
    super.key,
    required this.title,
    required this.formulas,
    required this.period,
    required this.open,
    required this.notNow,
  });

  final String title;
  final List<TasbihFormula> formulas;
  final String period;
  final bool open;
  final String notNow;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: FutureBuilder(
        future: _loadTexts(),
        builder: (context, snap) {
          final loaded = snap.data;
          if (loaded == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final (data, mushaf) = loaded;
          return ListenableBuilder(
            listenable: Listenable.merge([dhikrChallengeStore, adhkarStore]),
            builder: (context, _) => ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                if (!open)
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.schedule),
                      title: Text(notNow),
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      l10n.sacredTasbihHelp,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                for (final f in formulas)
                  _FormulaBox(
                    text: f.text(data, mushaf, appSettings.riwaya),
                    fontFamily: _fontOf(f),
                    source: f.source(data),
                    count: dhikrChallengeStore.monthTasbih(period, f.id),
                    onTap: open
                        ? () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => MonthTasbihCounterScreen(
                                title: title,
                                formula: f,
                                period: period,
                              ),
                            ),
                          )
                        : null,
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _FormulaBox extends StatelessWidget {
  const _FormulaBox({
    required this.text,
    required this.fontFamily,
    required this.source,
    required this.count,
    required this.onTap,
  });

  final String text, fontFamily, source;
  final int count;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: SectionColors.adhkar.withValues(alpha: 0.4)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                text,
                textAlign: TextAlign.center,
                textDirection: TextDirection.rtl,
                style: TextStyle(
                  fontFamily: fontFamily,
                  fontSize: 22 * adhkarStore.textScale,
                  height: 1.8,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              if (source.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    source,
                    textAlign: TextAlign.center,
                    textDirection: TextDirection.rtl,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(Icons.touch_app, size: 18, color: SectionColors.adhkar),
                  const Spacer(),
                  Text(
                    '$count',
                    textDirection: TextDirection.ltr,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: ImtidadColors.gold,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Compteur ouvert d'une formule du tasbih du mois : pas de nombre cible,
/// le total reste gardé jusqu'à la remise à zéro.
class MonthTasbihCounterScreen extends StatelessWidget {
  const MonthTasbihCounterScreen({
    super.key,
    required this.title,
    required this.formula,
    required this.period,
  });

  final String title;
  final TasbihFormula formula;
  final String period;

  Future<void> _reset(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(l10n.sacredTasbihResetConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.tasbihReset),
          ),
        ],
      ),
    );
    if (ok == true) {
      await dhikrChallengeStore.setMonthTasbih(period, formula.id, 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: FutureBuilder(
        future: _loadTexts(),
        builder: (context, snap) {
          final loaded = snap.data;
          if (loaded == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final (data, mushaf) = loaded;
          return ListenableBuilder(
            listenable: Listenable.merge([dhikrChallengeStore, adhkarStore]),
            builder: (context, _) {
              final count = dhikrChallengeStore.monthTasbih(period, formula.id);
              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                children: [
                  Text(
                    formula.text(data, mushaf, appSettings.riwaya),
                    textAlign: TextAlign.center,
                    textDirection: TextDirection.rtl,
                    style: TextStyle(
                      fontFamily: _fontOf(formula),
                      fontSize: 24 * adhkarStore.textScale,
                      height: 1.9,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 28),
                  Center(
                    child: _OpenCounter(
                      count: count,
                      onTap: () {
                        Device.tap();
                        dhikrChallengeStore.setMonthTasbih(
                          period,
                          formula.id,
                          count + 1,
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      OutlinedButton(
                        onPressed: count == 0
                            ? null
                            : () => dhikrChallengeStore.setMonthTasbih(
                                period,
                                formula.id,
                                count - 1,
                              ),
                        child: Text(l10n.tasbihUndo),
                      ),
                      const SizedBox(width: 12),
                      TextButton.icon(
                        onPressed: count == 0 ? null : () => _reset(context),
                        icon: const Icon(Icons.restart_alt),
                        label: Text(l10n.tasbihReset),
                      ),
                    ],
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _OpenCounter extends StatelessWidget {
  const _OpenCounter({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: 220,
      height: 220,
      child: Material(
        shape: CircleBorder(
          side: BorderSide(color: ImtidadColors.gold, width: 6),
        ),
        color: SectionColors.adhkar.withValues(alpha: 0.12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Center(
            child: Text(
              '$count',
              textDirection: TextDirection.ltr,
              style: theme.textTheme.displayMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
