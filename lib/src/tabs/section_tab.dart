import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/theme.dart';
import '../challenges/challenges.dart';
import '../challenges/challenges_screen.dart';

/// Onglet provisoire (Wird, Hifz, Adhkar, Siyam). Chaque onglet se termine
/// par sa propre section de défis, comme prévu au cahier des charges.
class SectionTab extends StatelessWidget {
  const SectionTab._(this.kind);

  factory SectionTab.wird() => const SectionTab._(SectionKind.wird);
  factory SectionTab.hifz() => const SectionTab._(SectionKind.hifz);
  factory SectionTab.adhkar() => const SectionTab._(SectionKind.adhkar);
  factory SectionTab.siyam() => const SectionTab._(SectionKind.siyam);

  final SectionKind kind;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (title, challenges) = switch (kind) {
      SectionKind.wird => (l10n.tabWird, l10n.challengesWird),
      SectionKind.hifz => (l10n.tabHifz, l10n.challengesHifz),
      SectionKind.adhkar => (l10n.tabAdhkar, l10n.challengesAdhkar),
      SectionKind.siyam => (l10n.tabSiyam, l10n.challengesSiyam),
    };
    final theme = Theme.of(context);
    final color = switch (kind) {
      SectionKind.wird => SectionColors.wird,
      SectionKind.hifz => SectionColors.hifz,
      SectionKind.adhkar => SectionColors.adhkar,
      SectionKind.siyam => SectionColors.siyam,
    };
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          title,
          style: theme.textTheme.headlineSmall?.copyWith(color: color),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(l10n.sectionSoon),
          ),
        ),
        const SizedBox(height: 24),
        Text(challenges, style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        ChallengesLink(tab: ChallengeTab.values.byName(kind.name)),
      ],
    );
  }
}

enum SectionKind { wird, hifz, adhkar, siyam }
