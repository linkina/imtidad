import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../adhkar/adhkar_data.dart';
import '../adhkar/adhkar_store.dart';
import '../app/settings.dart';
import '../app/theme.dart';
import '../prayer/prayer_labels.dart';
import '../prayer/prayer_settings.dart';
import '../prayer/prayer_times.dart';
import '../quran/kfgqpc_document.dart';
import '../quran/quran_repository.dart';
import 'challenges.dart';
import 'dhikr_challenges.dart';

/// Heures des prières d'aujourd'hui, ou null sans ville choisie.
Map<PrayerName, DateTime>? _todayPrayers(DateTime now) {
  final city = prayerSettings.city;
  if (city == null) return null;
  try {
    final d = computeWithSettings(city, todayIn(city, now), prayerSettings);
    return {
      for (final p in kursiPrayers)
        p: DateTime(now.year, now.month, now.day, d[p].hour, d[p].minute),
    };
  } catch (_) {
    return null;
  }
}

/// Défi « Ayat al-Kursi après chaque prière » : le texte officiel dans la
/// riwaya choisie, puis une case par prière, cochable une fois son heure
/// venue.
class KursiChallengeScreen extends StatelessWidget {
  const KursiChallengeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final riwaya = appSettings.riwaya;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.kursiTitle)),
      body: FutureBuilder(
        future: Future.wait([AdhkarData.load(), quranRepository.load(riwaya)]),
        builder: (context, snap) {
          final data = snap.data;
          if (data == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final dhikr = (data[0] as AdhkarData).byKey('me:2')!;
          final text = data[1] as QuranText;
          final style = TextStyle(
            fontSize: 26 * adhkarStore.textScale,
            height: 1.9,
            color: theme.colorScheme.onSurface,
          );
          return ListenableBuilder(
            listenable: dhikrChallengeStore,
            builder: (context, _) {
              final now = DateTime.now();
              final today = dhikrChallengeStore.today;
              final done = dhikrChallengeStore.kursiOn(today);
              final times = _todayPrayers(now);
              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                children: [
                  Text(
                    l10n.kursiHelp,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          if (dhikr.introAr != null)
                            Text(
                              dhikr.introAr!,
                              textAlign: TextAlign.center,
                              textDirection: TextDirection.rtl,
                              style: style.copyWith(
                                fontFamily: dhikrFontFamily,
                              ),
                            ),
                          for (final p in dhikr.quran!.paragraphs(text, riwaya))
                            Text(
                              p,
                              textAlign: TextAlign.center,
                              textDirection: TextDirection.rtl,
                              style: style.copyWith(
                                fontFamily: riwaya.fontFamily,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.kursiToday,
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                      Text(
                        l10n.challengePrayers(done.length, kursiPrayers.length),
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: ImtidadColors.gold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  for (final p in kursiPrayers)
                    _PrayerRow(
                      prayer: p,
                      time: times?[p],
                      done: done.contains(p),
                      open: times == null || !now.isBefore(times[p]!),
                      onChanged: (v) =>
                          dhikrChallengeStore.setKursi(today, p, v),
                    ),
                  if (done.length == kursiPrayers.length) ...[
                    const SizedBox(height: 12),
                    Center(
                      child: Chip(
                        avatar: const Icon(
                          Icons.check_circle,
                          color: ImtidadColors.gold,
                        ),
                        label: Text(l10n.challengeComplete),
                      ),
                    ),
                  ],
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _PrayerRow extends StatelessWidget {
  const _PrayerRow({
    required this.prayer,
    required this.time,
    required this.done,
    required this.open,
    required this.onChanged,
  });

  final PrayerName prayer;
  final DateTime? time;
  final bool done;
  final bool open;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final subtitle = [
      if (time != null) hhmm(time!),
      if (!open) l10n.kursiNotYet,
    ].join(' · ');
    return Card(
      child: CheckboxListTile(
        value: done,
        enabled: open || done,
        activeColor: ImtidadColors.gold,
        title: Text(prayerLabel(l10n, prayer)),
        subtitle: subtitle.isEmpty
            ? null
            : Text(subtitle, textDirection: TextDirection.ltr),
        onChanged: (v) {
          HapticFeedback.selectionClick();
          onChanged(v ?? false);
        },
      ),
    );
  }
}

/// Défi « Salawat × 100 le vendredi » : la formule de la base d'adhkar et
/// un compteur rond, du jeudi soir au vendredi soir.
class SalawatChallengeScreen extends StatelessWidget {
  const SalawatChallengeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.salawatTitle)),
      body: FutureBuilder(
        future: AdhkarData.load(),
        builder: (context, snap) {
          final data = snap.data;
          if (data == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final dhikr = data.byKey('me:29')!;
          final now = DateTime.now();
          final open = challengeDays(ChallengeId.salawat, now) != null;
          final friday = DhikrChallengeStore.fridayOf(
            DateTime(now.year, now.month, now.day),
          );
          return ListenableBuilder(
            listenable: dhikrChallengeStore,
            builder: (context, _) {
              final count = dhikrChallengeStore.salawatOn(friday);
              final reached = count >= salawatGoal;
              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                children: [
                  Text(
                    dhikr.ar,
                    textAlign: TextAlign.center,
                    textDirection: TextDirection.rtl,
                    style: TextStyle(
                      fontFamily: dhikrFontFamily,
                      fontSize: 26 * adhkarStore.textScale,
                      height: 1.9,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                  if (adhkarStore.showTranslit && dhikr.translit.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        dhikr.translit,
                        textAlign: TextAlign.center,
                        textDirection: TextDirection.ltr,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontStyle: FontStyle.italic,
                          color: SectionColors.adhkar,
                        ),
                      ),
                    ),
                  if (adhkarStore.showTranslation && dhikr.en.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        dhikr.en,
                        textAlign: TextAlign.center,
                        textDirection: TextDirection.ltr,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  const SizedBox(height: 28),
                  if (!open)
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.schedule),
                        title: Text(l10n.salawatNotNow),
                      ),
                    )
                  else ...[
                    Center(
                      child: _Counter(
                        count: count,
                        reached: reached,
                        onTap: () {
                          final next = count + 1;
                          if (next == salawatGoal) {
                            HapticFeedback.heavyImpact();
                          } else {
                            HapticFeedback.lightImpact();
                          }
                          dhikrChallengeStore.setSalawat(friday, next);
                        },
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      reached ? l10n.salawatReached : l10n.salawatHelp,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: reached
                            ? ImtidadColors.gold
                            : theme.colorScheme.onSurfaceVariant,
                        fontWeight: reached ? FontWeight.bold : null,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Center(
                      child: OutlinedButton(
                        onPressed: count == 0
                            ? null
                            : () => dhikrChallengeStore.setSalawat(
                                friday,
                                count - 1,
                              ),
                        child: Text(l10n.tasbihUndo),
                      ),
                    ),
                  ],
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _Counter extends StatelessWidget {
  const _Counter({
    required this.count,
    required this.reached,
    required this.onTap,
  });

  final int count;
  final bool reached;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const size = 220.0;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CircularProgressIndicator(
            value: (count / salawatGoal).clamp(0, 1),
            strokeWidth: 10,
            color: ImtidadColors.gold,
            backgroundColor: ImtidadColors.gold.withValues(alpha: 0.18),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Material(
              shape: const CircleBorder(),
              color: SectionColors.adhkar.withValues(alpha: 0.12),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '$count',
                      textDirection: TextDirection.ltr,
                      style: theme.textTheme.displayMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: reached
                            ? ImtidadColors.gold
                            : theme.colorScheme.onSurface,
                      ),
                    ),
                    Text(
                      '/ $salawatGoal',
                      textDirection: TextDirection.ltr,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
