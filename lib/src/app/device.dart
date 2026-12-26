import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Fonctions du téléphone (vibreur, écran, batterie, réglages), par le canal
/// défini dans MainActivity.kt (Android) et AppDelegate.swift (iPhone).
/// Vibreur et batterie : Android seulement. Sans effet sur le web.
abstract final class Device {
  static const _channel = MethodChannel('imtidad/device');

  static bool get _android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Android ou iPhone : le canal existe.
  static bool get _native =>
      _android || (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS);

  /// Fait vibrer le téléphone : [pattern] = pause, vibration, pause… (ms).
  /// Utilise le vibreur, qui marche même si le « retour tactile » du
  /// téléphone est coupé.
  static Future<void> _vibrate(
    List<int> pattern,
    Future<void> Function() fallback,
  ) async {
    if (!_android) return fallback();
    try {
      await _channel.invokeMethod<void>('vibrate', {'pattern': pattern});
    } catch (_) {
      await fallback();
    }
  }

  /// Petit coup à chaque appui sur un compteur.
  static Future<void> tap() => _vibrate([0, 25], HapticFeedback.selectionClick);

  /// Coup plus fort (fin d'un dhikr, objectif atteint).
  static Future<void> strong() => _vibrate([0, 90], HapticFeedback.heavyImpact);

  /// Double vibration : erreur en tasmi3, compteur terminé.
  static Future<void> alert() =>
      _vibrate([0, 140, 90, 140], HapticFeedback.vibrate);

  /// Le téléphone limite-t-il l'app pour économiser la batterie ? (null si
  /// on ne sait pas).
  static Future<bool?> batteryOptimized() async {
    if (!_android) return null;
    try {
      return await _channel.invokeMethod<bool>('batteryOptimized');
    } catch (_) {
      return null;
    }
  }

  /// Honor et Huawei ont leur propre réglage (« Lancement d'applications »)
  /// qui retient les alarmes, en plus de celui d'Android.
  static Future<bool> hasAppLaunchSetting() async {
    if (!_android) return false;
    try {
      return isAppLaunchBrand(
        await _channel.invokeMethod<String>('manufacturer'),
      );
    } catch (_) {
      return false;
    }
  }

  static bool isAppLaunchBrand(String? manufacturer) =>
      const {'honor', 'huawei'}.contains(manufacturer?.trim().toLowerCase());

  /// Garde l'écran allumé tant que l'app est ouverte (au premier plan).
  static Future<void> keepScreenOn(bool on) async {
    if (!_native) return;
    try {
      await _channel.invokeMethod<void>('keepScreenOn', {'on': on});
    } catch (_) {}
  }

  static Future<void> openAppSettings() async {
    if (!_native) return;
    try {
      await _channel.invokeMethod<void>('openAppSettings');
    } catch (_) {}
  }

  static Future<void> openBatterySettings() async {
    if (!_android) return;
    try {
      await _channel.invokeMethod<void>('openBatterySettings');
    } catch (_) {}
  }
}
