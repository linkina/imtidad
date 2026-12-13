import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/settings.dart';
import '../app/theme.dart';
import '../challenges/challenge_art.dart';
import '../challenges/challenges_screen.dart' show openChallenge;
import 'event_announce.dart';

String eventTitle(AppLocalizations l10n, AppEvent e) => switch (e) {
  AppEvent.ramadan => l10n.eventRamadanTitle,
  AppEvent.lastTen => l10n.eventLastTenTitle,
  AppEvent.dhulHijja => l10n.eventDhulHijjaTitle,
  AppEvent.arafa => l10n.eventArafaTitle,
  AppEvent.shawwal => l10n.eventShawwalTitle,
  AppEvent.ashura => l10n.eventAshuraTitle,
};

String eventBody(AppLocalizations l10n, AppEvent e) => switch (e) {
  AppEvent.ramadan => l10n.eventRamadanBody,
  AppEvent.lastTen => l10n.eventLastTenBody,
  AppEvent.dhulHijja => l10n.eventDhulHijjaBody,
  AppEvent.arafa => l10n.eventArafaBody,
  AppEvent.shawwal => l10n.eventShawwalBody,
  AppEvent.ashura => l10n.eventAshuraBody,
};

bool _showing = false;

/// Montre la fenêtre de l'événement en cours s'il n'a pas encore été
/// annoncé cette année. Notée vue dès qu'elle s'affiche.
Future<void> maybeShowEvent(BuildContext context, {DateTime? now}) async {
  if (_showing) return;
  final at = now ?? DateTime.now();
  final adj = appSettings.hijriAdjust;
  final event = eventToAnnounce(at, adj, appSettings.seenEvents);
  if (event == null) return;
  _showing = true;
  try {
    await appSettings.markEventsSeen(seenKeysFor(event, at, adj));
    if (!context.mounted) return;
    final open = await showDialog<bool>(
      context: context,
      builder: (_) => EventDialog(event: event),
    );
    if (open == true && context.mounted) {
      await openChallenge(context, event.challenge);
    }
  } finally {
    _showing = false;
  }
}

/// Fenêtre d'annonce : illustration du défi, titre, texte, bouton vers le
/// défi et croix pour fermer.
class EventDialog extends StatelessWidget {
  const EventDialog({super.key, required this.event});

  final AppEvent event;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = challengeColors(event.challenge);
    return Dialog(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 170,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: colors,
                        ),
                      ),
                      child: CustomPaint(
                        painter: ChallengeArtPainter(
                          challengeArt(event.challenge),
                          rtl: Directionality.of(context) == TextDirection.rtl,
                        ),
                      ),
                    ),
                  ),
                  PositionedDirectional(
                    top: 4,
                    end: 4,
                    child: IconButton(
                      tooltip: MaterialLocalizations.of(context)
                          .closeButtonTooltip,
                      icon: const Icon(Icons.close, color: Colors.white),
                      onPressed: () => Navigator.of(context).pop(false),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
              child: Column(
                children: [
                  Text(
                    eventTitle(l10n, event),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    eventBody(l10n, event),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: ImtidadColors.deepGold,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () => Navigator.of(context).pop(true),
                      child: Text(l10n.eventOpenChallenge),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
