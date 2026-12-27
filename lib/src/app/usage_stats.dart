import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../l10n/gen/app_localizations.dart';
import '../legal/legal_links.dart';
import 'popup.dart';

/// Écrans comptés. Le nom est celui que Sarah lit dans Google Analytics
/// (rapport « Pages et écrans »), le même dans toutes les langues de l'app.
/// Ne jamais y mettre de sourate, de verset ni de texte saisi : l'app envoie
/// seulement le nom de l'écran.
enum UsageScreen {
  home('Accueil'),
  quran('Coran'),
  wird('Wird'),
  hifz('Hifz'),
  adhkar('Adhkar'),
  siyam('Siyam'),
  more('Plus'),
  tasmi3('Tasmi3'),
  tafsir('Tafsir'),
  similar('Versets similaires'),
  tasbih('Tasbih'),
  groups('Cercles'),
  quiz('Quiz'),
  challenges('Défis'),
  qibla('Qibla');

  const UsageScreen(this.label);

  final String label;
}

/// Statistiques d'utilisation (Google Analytics, voir UsageAnalytics.kt),
/// seulement avec l'accord de la personne : la mesure est coupée dans
/// AndroidManifest.xml et ne s'allume qu'après un « oui ».
///
/// Android seulement : rien sur le web, ni sur iPhone pour l'instant.
class UsageStats extends ChangeNotifier {
  UsageStats({MethodChannel? channel, bool? supported})
    : _channel = channel ?? const MethodChannel('imtidad/usage'),
      supported =
          supported ??
          (!kIsWeb && defaultTargetPlatform == TargetPlatform.android);

  final MethodChannel _channel;
  final bool supported;

  static const _consentKey = 'usage.consent';
  static const _firstDayKey = 'usage.firstDay';

  /// Réponse donnée : true (oui), false (non), null (pas encore demandé).
  bool? get consent => _consent;
  bool? _consent;

  /// Écrans ouverts, le plus récent à la fin.
  final _open = <(Object, UsageScreen)>[];
  UsageScreen? _sent;

  /// Au démarrage : relit la réponse, et rallume la mesure si c'est oui.
  Future<void> load() async {
    if (!supported) return;
    _consent = (await SharedPreferences.getInstance()).getBool(_consentKey);
    if (_consent == true) await _enable(true);
    notifyListeners();
  }

  /// Enregistre la réponse. « Non » coupe la mesure et efface
  /// l'identifiant de statistiques du téléphone.
  Future<void> setConsent(bool value) async {
    if (!supported) return;
    _consent = value;
    notifyListeners();
    await (await SharedPreferences.getInstance()).setBool(_consentKey, value);
    await _enable(value);
  }

  /// La question est-elle à poser maintenant ? Jamais le premier jour : une
  /// nouvelle personne vient déjà de passer par la configuration.
  Future<bool> shouldAsk({DateTime? now}) async {
    if (!supported || _consent != null) return false;
    final at = now ?? DateTime.now();
    final today = '${at.year}-${at.month}-${at.day}';
    final prefs = await SharedPreferences.getInstance();
    final first = prefs.getString(_firstDayKey);
    if (first == null) await prefs.setString(_firstDayKey, today);
    return first != null && first != today;
  }

  Future<void> _enable(bool on) async {
    _sent = null;
    if (!await _call('enable', {'on': on})) return;
    _send();
  }

  /// Un écran s'ouvre ou change de nom ([token] : son widget).
  void show(Object token, UsageScreen screen) {
    final i = _open.indexWhere((e) => e.$1 == token);
    i < 0 ? _open.add((token, screen)) : _open[i] = (token, screen);
    _send();
  }

  /// Un écran se ferme : on revient à celui d'en dessous.
  void hide(Object token) {
    _open.removeWhere((e) => e.$1 == token);
    _send();
  }

  void _send() {
    if (_consent != true || _open.isEmpty) return;
    final top = _open.last.$2;
    if (top == _sent) return;
    _sent = top;
    _call('screen', {'name': top.label});
  }

  Future<bool> _call(String method, Map<String, Object> args) async {
    try {
      await _channel.invokeMethod<void>(method, args);
      return true;
    } catch (e) {
      // Des statistiques en moins plutôt qu'une erreur dans l'app.
      debugPrint("Statistiques d'utilisation : $e");
      return false;
    }
  }
}

final usageStats = UsageStats();

/// Compte [child] comme l'écran [screen] tant qu'il est affiché. Les écrans
/// sans [UsageTracked] (réglages, dialogues) comptent avec celui d'en
/// dessous.
class UsageTracked extends StatefulWidget {
  const UsageTracked(this.screen, {super.key, required this.child});

  final UsageScreen screen;
  final Widget child;

  @override
  State<UsageTracked> createState() => _UsageTrackedState();
}

class _UsageTrackedState extends State<UsageTracked> {
  @override
  void initState() {
    super.initState();
    usageStats.show(this, widget.screen);
  }

  @override
  void didUpdateWidget(UsageTracked old) {
    super.didUpdateWidget(old);
    if (old.screen != widget.screen) usageStats.show(this, widget.screen);
  }

  @override
  void dispose() {
    usageStats.hide(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Pose la question une seule fois. Fermer la pop-up sans répondre vaut
/// « non ». Renvoie true si elle a été affichée.
Future<bool> maybeAskUsageConsent(
  BuildContext context, {
  required bool Function() onTop,
  DateTime? now,
}) async {
  if (!await usageStats.shouldAsk(now: now)) return false;
  // Laisse le temps à la page d'une notification touchée de s'ouvrir.
  await Future<void>.delayed(const Duration(milliseconds: 700));
  if (!context.mounted || !onTop() || usageStats.consent != null) return false;
  final yes = await showDialog<bool>(
    context: context,
    builder: (_) => const UsageConsentDialog(),
  );
  await usageStats.setConsent(yes ?? false);
  return true;
}

/// « Oui » et « Non » ont la même taille et la même couleur : refuser est
/// aussi simple qu'accepter.
class UsageConsentDialog extends StatelessWidget {
  const UsageConsentDialog({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    Widget answer(String label, bool value) => FilledButton(
      onPressed: () => Navigator.of(context).pop(value),
      child: Text(label),
    );
    return PopupDialog(
      icon: Icons.insights,
      title: Text(l10n.usageAskTitle),
      content: Text(l10n.usageAskBody),
      actions: [
        answer(l10n.usageAskYes, true),
        answer(l10n.usageAskNo, false),
        TextButton(
          onPressed: () => openLink(privacyUrl(langOf(context))),
          child: Text(l10n.privacyPolicy),
        ),
      ],
    );
  }
}
