import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// État de la mise à jour proposée par le Play Store.
enum AppUpdateState {
  /// Rien à proposer (ou app pas installée depuis le Play Store).
  none,

  /// Une nouvelle version est sur le Play Store.
  available,

  /// Téléchargement en cours, l'app reste utilisable.
  downloading,

  /// Téléchargée : il reste à redémarrer l'app pour l'installer.
  downloaded,
}

/// Alerte de mise à jour dans l'app (Play In-App Updates de Google, mode
/// flexible), par le canal défini dans InAppUpdates.kt. Sans effet
/// ailleurs que sur Android, et pour une app qui ne vient pas du Play
/// Store (APK de test).
class AppUpdate extends ChangeNotifier {
  AppUpdate({MethodChannel? channel, bool? android})
    : _channel = channel ?? const MethodChannel('imtidad/update'),
      _android =
          android ??
          (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    if (_android) _channel.setMethodCallHandler(_onCall);
  }

  final MethodChannel _channel;
  final bool _android;

  AppUpdateState _state = AppUpdateState.none;
  AppUpdateState get state => _state;

  void _set(AppUpdateState s) {
    if (s == _state) return;
    _state = s;
    notifyListeners();
  }

  static AppUpdateState _parse(Object? name) => switch (name) {
    'available' => AppUpdateState.available,
    'downloading' => AppUpdateState.downloading,
    'downloaded' => AppUpdateState.downloaded,
    _ => AppUpdateState.none,
  };

  Future<Object?> _onCall(MethodCall call) async {
    if (call.method != 'state') return null;
    // Échec du téléchargement : on reproposera la mise à jour plus tard.
    _set(
      call.arguments == 'failed' ? AppUpdateState.none : _parse(call.arguments),
    );
    return null;
  }

  /// Demande au Play Store s'il y a une nouvelle version.
  Future<void> check() async {
    if (!_android) return;
    try {
      _set(_parse(await _channel.invokeMethod<String>('check')));
    } catch (_) {
      // Pas installée depuis le Play Store, pas de réseau : rien à dire.
    }
  }

  /// Lance le téléchargement (fenêtre de confirmation de Google).
  Future<void> start() async {
    if (!_android) return;
    try {
      final ok = await _channel.invokeMethod<bool>('start');
      if (ok == true && _state == AppUpdateState.available) {
        _set(AppUpdateState.downloading);
      }
    } catch (_) {}
  }

  /// Installe la version téléchargée : l'app redémarre.
  Future<void> complete() async {
    if (!_android || _state != AppUpdateState.downloaded) return;
    try {
      await _channel.invokeMethod<void>('complete');
    } catch (_) {}
  }
}

final appUpdate = AppUpdate();
