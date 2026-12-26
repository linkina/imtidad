import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/compact_ui.dart';
import '../widget/home_widget_sync.dart';
import 'guide_art.dart';
import 'guide_topics.dart';

/// Guide d'utilisation : une tuile par sujet, une fiche courte par tuile.
class GuideScreen extends StatelessWidget {
  const GuideScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final topics = [
      for (final t in GuideTopic.values)
        if (t != GuideTopic.widgets || !HomeWidgetSync.hidden) t,
    ];
    return Scaffold(
      appBar: AppBar(title: Text(l10n.guideTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            l10n.guideIntro,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 14),
          for (var i = 0; i < topics.length; i += 2) ...[
            if (i > 0) const SizedBox(height: 10),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _TopicTile(topics[i])),
                  // Seule sur sa ligne, la dernière tuile prend la largeur.
                  if (i + 1 < topics.length) ...[
                    const SizedBox(width: 10),
                    Expanded(child: _TopicTile(topics[i + 1])),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TopicTile extends StatelessWidget {
  const _TopicTile(this.topic);

  final GuideTopic topic;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => GuideTopicScreen(topic)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TintedIcon(topic.icon, topic.color),
              const SizedBox(height: 10),
              Text(
                topic.title(l10n),
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                topic.subtitle(l10n),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// La fiche d'un sujet : ses étapes numérotées, « Essayer » et la suite.
class GuideTopicScreen extends StatelessWidget {
  const GuideTopicScreen(this.topic, {super.key});

  final GuideTopic topic;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final next = topic.index + 1 < GuideTopic.values.length
        ? GuideTopic.values[topic.index + 1]
        : null;
    return Scaffold(
      appBar: AppBar(title: Text(topic.title(l10n))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          for (final (i, step) in topic.steps(l10n).indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _StepCard(number: i + 1, step: step, color: topic.color),
            ),
          const SizedBox(height: 4),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              // Assez foncé pour un texte blanc lisible sur chaque couleur.
              backgroundColor: heroColors(topic.color).last,
              minimumSize: const Size.fromHeight(50),
            ),
            icon: const Icon(Icons.touch_app_outlined),
            label: Text(l10n.guideTry),
            onPressed: () => topic.open(context),
          ),
          if (next != null) ...[
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.of(context).pushReplacement(
                MaterialPageRoute<void>(builder: (_) => GuideTopicScreen(next)),
              ),
              child: Text(l10n.guideNext(next.title(l10n))),
            ),
          ],
        ],
      ),
    );
  }
}

class _StepCard extends StatelessWidget {
  const _StepCard({
    required this.number,
    required this.step,
    required this.color,
  });

  final int number;
  final GuideStep step;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ArtFrame(color: color, child: step.art),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 13,
                  backgroundColor: heroColors(color).last,
                  child: Text(
                    '$number',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        step.title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(step.body, style: theme.textTheme.bodyMedium),
                      // Sur le site web, la fonction n'existe pas : on le dit.
                      if (kIsWeb && step.androidOnly) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Icon(
                              Icons.android,
                              size: 16,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                l10n.guideAndroidOnly,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
