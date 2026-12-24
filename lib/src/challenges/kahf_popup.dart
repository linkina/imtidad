import 'package:material_ui/material_ui.dart';

import '../../l10n/gen/app_localizations.dart';
import '../app/settings.dart';
import '../app/theme.dart';
import '../events/event_dialog.dart' show EventVerseFrame;
import '../events/event_texts.dart' show EventVerse;
import '../events/night_flyer.dart';
import '../prayer/prayer_notifications.dart';
import '../quran/kfgqpc_document.dart';
import '../quran/quran_repository.dart';
import '../siyam/siyam_store.dart';
import '../wird/wird_store.dart';
import 'challenge_art.dart';
import 'challenge_control.dart';
import 'challenges.dart';
import 'challenges_screen.dart' show openChallenge;

/// Premier verset d'Al-Kahf (même numéro dans les deux riwayat), lu dans le
/// mushaf.
const kahfPopupVerse = EventVerse(18, 1, 1);

/// Vendredi (aaaa-mm-jj) où la fenêtre doit s'afficher à [now], ou null :
/// un autre jour, désactivée, ou déjà vue ce vendredi.
String? kahfPopupKey(
  DateTime now, {
  required bool enabled,
  required String? shownDay,
}) {
  if (!enabled || now.weekday != DateTime.friday) return null;
  final key = SiyamStore.dayKey(DateTime(now.year, now.month, now.day));
  return key == shownDay ? null : key;
}

bool _showing = false;

/// Montre la fenêtre d'Al-Kahf à la première ouverture du vendredi, sauf si
/// la sourate est déjà lue (depuis jeudi soir, comme pour le défi).
/// [onTop] : l'écran principal est-il encore visible ? Une notification ou
/// un widget touché peut ouvrir sa page pendant l'ouverture ; la fenêtre
/// attend alors la prochaine fois. Renvoie true si elle est affichée.
Future<bool> maybeShowKahf(
  BuildContext context, {
  required bool Function() onTop,
  DateTime? now,
}) async {
  if (_showing) return true;
  final at = now ?? DateTime.now();
  final key = kahfPopupKey(
    at,
    enabled:
        appSettings.kahfPopup &&
        challengeControl.allows(ChallengeId.kahf.name, at),
    shownDay: appSettings.kahfPopupShownDay,
  );
  if (key == null) return false;
  _showing = true;
  try {
    final riwaya = appSettings.riwaya;
    final text = await quranRepository.load(riwaya);
    final progress = challengeProgress(
      ChallengeId.kahf,
      wirdStore,
      riwaya,
      text,
      challengeDays(ChallengeId.kahf, at)!,
    );
    if (progress.done) return false;
    // Laisse le temps à la page d'une notification touchée de s'ouvrir.
    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (!context.mounted || !onTop()) return false;
    await appSettings.markKahfPopupShown(key);
    if (!context.mounted) return false;
    await showKahfDialog(context);
    return true;
  } catch (e) {
    // Mushaf illisible : pas de fenêtre plutôt qu'une erreur à l'ouverture.
    debugPrint("Fenêtre d'Al-Kahf : $e");
    return false;
  } finally {
    _showing = false;
  }
}

/// Ouvre la fenêtre, puis la sourate si on touche « Lire ».
Future<void> showKahfDialog(BuildContext context) async {
  final riwaya = appSettings.riwaya;
  final quran = quranRepository.load(riwaya);
  final read = await showDialog<bool>(
    context: context,
    builder: (_) => ListenableBuilder(
      listenable: appSettings,
      builder: (_, _) => KahfDialog(
        riwaya: riwaya,
        quran: quran,
        canRemind: PrayerNotifications.supported,
        reminderOn: appSettings.remindKahf,
        reminderMinutes: appSettings.kahfMinutes,
        onRemind: () async {
          await appSettings.setReminderPrefs(kahf: true);
          await PrayerNotifications.requestPermissions();
        },
      ),
    ),
  );
  if (read == true && context.mounted) {
    await openChallenge(context, ChallengeId.kahf);
  }
}

/// Fenêtre du vendredi : la grotte en fond, le premier verset lu dans le
/// mushaf, « Lire la sourate » et le rappel de chaque vendredi.
class KahfDialog extends StatelessWidget {
  const KahfDialog({
    super.key,
    required this.riwaya,
    required this.quran,
    this.canRemind = false,
    this.reminderOn = false,
    this.reminderMinutes = 10 * 60,
    this.onRemind,
  });

  final Riwaya riwaya;
  final Future<QuranText>? quran;

  /// Les notifications n'existent que sur Android.
  final bool canRemind;
  final bool reminderOn;
  final int reminderMinutes;
  final VoidCallback? onRemind;

  static final _style = NightFlyerStyle(
    gradient: const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFF3A6E7A), Color(0xFF26505A), Color(0xFF0E262C)],
    ),
    accent: ImtidadColors.lightGold,
    button: ImtidadColors.deepGold,
    badgeInk: const Color(0xFF26505A),
    art: (_) => const _CavePainter(),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    String two(int n) => n.toString().padLeft(2, '0');
    final time = '${two(reminderMinutes ~/ 60)}:${two(reminderMinutes % 60)}';
    return NightFlyer(
      style: _style,
      artHeight: 88,
      label: l10n.kahfPopupLabel,
      title: l10n.kahfPopupTitle,
      frame: EventVerseFrame(
        verse: kahfPopupVerse,
        riwaya: riwaya,
        quran: quran,
      ),
      body: l10n.kahfPopupBody,
      primary: NightFlyerAction(
        l10n.kahfPopupRead,
        () => Navigator.of(context).pop(true),
        icon: Icons.auto_stories,
      ),
      secondary: !canRemind
          ? null
          : reminderOn
          ? NightFlyerAction(l10n.kahfPopupReminderOn(time), null)
          : NightFlyerAction(l10n.kahfPopupRemind, onRemind),
    );
  }
}

/// La grotte du défi, en petit et centrée au-dessus du titre.
class _CavePainter extends CustomPainter {
  const _CavePainter();

  static const _side = 128.0;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate((size.width - _side) / 2, 14);
    // Le dessin occupe un carré de 90 % de la hauteur donnée.
    const ChallengeArtPainter(ChallengeArt.cave)
        .paint(canvas, const Size(_side, _side / 0.9));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CavePainter old) => false;
}
