import 'package:material_ui/material_ui.dart';

import '../app/usage_stats.dart';
import '../../l10n/gen/app_localizations.dart';
import '../adhkar/adhkar_data.dart' show dhikrFontFamily;
import '../adhkar/adhkar_tab.dart';
import '../app/settings.dart';
import '../app/theme.dart';
import '../quran/quran_repository.dart';
import '../reader/mushaf_reader_screen.dart';
import '../reader/verse_reader_screen.dart';
import '../wird/wird_store.dart';
import 'laylat_qadr.dart';

/// Sourate Al-Qadr, ouverte depuis l'écran du défi.
const qadrSura = 97;

String qadrDeedLabel(AppLocalizations l10n, QadrDeed d) => switch (d) {
  QadrDeed.qiyam => l10n.qadrQiyam,
  QadrDeed.quran => l10n.qadrQuran,
  QadrDeed.dhikr => l10n.qadrDhikr,
};

IconData qadrDeedIcon(QadrDeed d) => switch (d) {
  QadrDeed.qiyam => Icons.self_improvement,
  QadrDeed.quran => Icons.menu_book,
  QadrDeed.dhikr => Icons.favorite_border,
};

/// Défi des dix dernières nuits : pour chaque nuit, ce qui a été fait
/// (prière de nuit, Coran, dhikr et invocations). Les nuits impaires sont
/// mises en avant, sans dire laquelle est Laylat al-Qadr.
class LaylatQadrScreen extends StatelessWidget {
  const LaylatQadrScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      UsageTracked(UsageScreen.challenges, child: _buildScreen(context));

  Widget _buildScreen(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.challengeLaylatQadr)),
      body: ListenableBuilder(
        listenable: Listenable.merge([qadrStore, appSettings]),
        builder: (context, _) {
          final tonight = qadrNight(DateTime.now(), appSettings.hijriAdjust);
          if (tonight == null) {
            return Padding(
              padding: const EdgeInsets.all(24),
              child: Text(l10n.qadrNotYet),
            );
          }
          final p = qadrStore.progress(tonight);
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              Text(l10n.qadrIntro),
              const SizedBox(height: 12),
              Text(
                l10n.qadrNightsDone(p.read, p.total),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  minHeight: 6,
                  value: p.ratio,
                  color: ImtidadColors.gold,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    icon: const Icon(Icons.menu_book),
                    label: Text(l10n.qadrReadSura),
                    onPressed: () => _readSura(context, tonight),
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.favorite_border),
                    label: Text(l10n.qadrOpenAdhkar),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            Scaffold(appBar: AppBar(), body: const AdhkarTab()),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const _QadrDuaCard(),
              const SizedBox(height: 8),
              for (var n = 21; n <= tonight.last; n++)
                _NightCard(night: n, tonight: tonight),
            ],
          );
        },
      ),
    );
  }

  /// Ouvre sourate Al-Qadr : la lecture compte dans la journée sans
  /// déplacer le wird, et coche « Coran » pour la nuit en cours.
  Future<void> _readSura(BuildContext context, QadrNight tonight) async {
    final riwaya = appSettings.riwaya;
    final text = await quranRepository.load(riwaya);
    if (!context.mounted) return;
    final sura = text.suras[qadrSura - 1];
    final start = text.indexOf(sura.number, sura.verses.first.number);
    void onRead(List<int> read) {
      if (read.isEmpty) return;
      qadrStore.set(tonight.hYear, tonight.night, QadrDeed.quran, true);
    }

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
}

class _NightCard extends StatelessWidget {
  const _NightCard({required this.night, required this.tonight});

  final int night;
  final QadrNight tonight;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final odd = qadrOdd(night);
    final future = night > tonight.night;
    final current = night == tonight.night;
    final deeds = qadrStore.deeds(tonight.hYear, night);
    return Card(
      color: current ? theme.colorScheme.secondaryContainer : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  odd ? Icons.star : Icons.nightlight_round,
                  color: odd ? ImtidadColors.gold : theme.colorScheme.outline,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    current ? l10n.qadrTonight(night) : l10n.qadrNight(night),
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                if (odd)
                  Text(l10n.qadrOddNight, style: theme.textTheme.bodySmall),
              ],
            ),
            const SizedBox(height: 8),
            if (future)
              Text(l10n.qadrComing, style: theme.textTheme.bodySmall)
            else
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final d in QadrDeed.values)
                    FilterChip(
                      avatar: Icon(qadrDeedIcon(d), size: 18),
                      label: Text(qadrDeedLabel(l10n, d)),
                      selected: deeds.contains(d),
                      onSelected: (v) =>
                          qadrStore.set(tonight.hYear, night, d, v),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// Du'a des dix dernières nuits, avec sa source.
class _QadrDuaCard extends StatelessWidget {
  const _QadrDuaCard();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(l10n.qadrDuaTitle, style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            Text(
              qadrDua,
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
              style: TextStyle(
                fontFamily: dhikrFontFamily,
                fontSize: 24,
                height: 1.8,
                color: theme.colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            Text(l10n.qadrDuaSource, style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}
