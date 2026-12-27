package com.imtidad.app

import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.Settings
import android.view.WindowManager
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// AudioServiceActivity : nécessaire pour l'écoute écran éteint.
class MainActivity : AudioServiceActivity() {
    private var updates: InAppUpdates? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        updates?.dispose()
        updates = InAppUpdates(this, flutterEngine.dartExecutor.binaryMessenger)
        InAppReview(this, flutterEngine.dartExecutor.binaryMessenger)
        UsageAnalytics(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "imtidad/adhan")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "replace" -> {
                            val from = call.argument<Int>("from") ?: 0
                            val to = call.argument<Int>("to") ?: 0
                            val list = (call.argument<List<Map<*, *>>>("entries") ?: emptyList())
                                .map { AdhanEntry.fromMap(it) }
                            AdhanAlarms.replace(applicationContext, from..to, list)
                            result.success(null)
                        }
                        "count" -> result.success(AdhanAlarms.count(applicationContext))
                        "lastLate" -> result.success(AdhanAlarms.lastLate(applicationContext))
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("adhan", e.message, null)
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "imtidad/device")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "vibrate" -> {
                            val pattern = (call.argument<List<Int>>("pattern") ?: listOf(0, 40))
                                .map { it.toLong() }.toLongArray()
                            vibrate(pattern)
                            result.success(null)
                        }
                        "keepScreenOn" -> {
                            // Écran allumé tant que l'app est au premier plan
                            // (Android l'éteint de nouveau dès qu'on la quitte).
                            val on = call.argument<Boolean>("on") ?: true
                            runOnUiThread {
                                if (on) {
                                    window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                                } else {
                                    window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                                }
                            }
                            result.success(null)
                        }
                        "batteryOptimized" -> {
                            val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
                            result.success(!pm.isIgnoringBatteryOptimizations(packageName))
                        }
                        "manufacturer" -> result.success(Build.MANUFACTURER)
                        "openAppSettings" -> {
                            startActivity(
                                Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                                    .setData(Uri.parse("package:$packageName"))
                                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            )
                            result.success(null)
                        }
                        "openBatterySettings" -> {
                            startActivity(
                                Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
                                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            )
                            result.success(null)
                        }
                        "share" -> {
                            // Texte envoyé à WhatsApp (ou à l'app demandée) ;
                            // sinon, menu de partage d'Android.
                            val send = Intent(Intent.ACTION_SEND)
                                .setType("text/plain")
                                .putExtra(Intent.EXTRA_TEXT, call.argument<String>("text") ?: "")
                            val packages = call.argument<List<String>>("packages") ?: emptyList()
                            var sent = false
                            for (p in packages) {
                                try {
                                    startActivity(Intent(send).setPackage(p))
                                    sent = true
                                    break
                                } catch (e: ActivityNotFoundException) {
                                    // App absente : on essaie la suivante.
                                }
                            }
                            if (!sent) startActivity(Intent.createChooser(send, null))
                            result.success(sent)
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("device", e.message, null)
                }
            }
    }

    override fun onDestroy() {
        updates?.dispose()
        updates = null
        super.onDestroy()
    }

    /// Vibreur du téléphone : marche même quand le « retour tactile » du
    /// système est désactivé (ce que HapticFeedback ne fait pas).
    private fun vibrate(pattern: LongArray) {
        val vibrator: Vibrator = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            (getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager).defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
        }
        if (!vibrator.hasVibrator()) return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            vibrator.vibrate(VibrationEffect.createWaveform(pattern, -1))
        } else {
            @Suppress("DEPRECATION")
            vibrator.vibrate(pattern, -1)
        }
    }
}
