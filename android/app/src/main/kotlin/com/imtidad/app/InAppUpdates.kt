package com.imtidad.app

import android.app.Activity
import com.google.android.play.core.appupdate.AppUpdateManager
import com.google.android.play.core.appupdate.AppUpdateManagerFactory
import com.google.android.play.core.appupdate.AppUpdateOptions
import com.google.android.play.core.install.InstallStateUpdatedListener
import com.google.android.play.core.install.model.AppUpdateType
import com.google.android.play.core.install.model.InstallStatus
import com.google.android.play.core.install.model.UpdateAvailability
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/// Mises à jour dans l'app (bibliothèque Play In-App Updates de Google),
/// en mode « flexible » : téléchargement en arrière-plan pendant qu'on
/// continue à utiliser l'app, puis redémarrage quand on le choisit.
/// Ne marche que pour une app installée depuis le Play Store.
class InAppUpdates(private val activity: Activity, messenger: BinaryMessenger) {
    private val manager: AppUpdateManager = AppUpdateManagerFactory.create(activity)
    private val channel = MethodChannel(messenger, "imtidad/update")

    private val listener = InstallStateUpdatedListener { state ->
        channel.invokeMethod("state", statusName(state.installStatus()))
    }

    init {
        manager.registerListener(listener)
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "check" -> check(result)
                "start" -> start(result)
                "complete" -> {
                    manager.completeUpdate()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    fun dispose() {
        manager.unregisterListener(listener)
        channel.setMethodCallHandler(null)
    }

    /// État de la mise à jour : "none", "available", "downloading",
    /// "downloaded"…
    private fun check(result: MethodChannel.Result) {
        manager.appUpdateInfo
            .addOnSuccessListener { info ->
                val status = when {
                    info.installStatus() == InstallStatus.DOWNLOADED -> "downloaded"
                    info.installStatus() == InstallStatus.DOWNLOADING -> "downloading"
                    info.updateAvailability() == UpdateAvailability.UPDATE_AVAILABLE &&
                        info.isUpdateTypeAllowed(AppUpdateType.FLEXIBLE) -> "available"
                    else -> "none"
                }
                result.success(status)
            }
            .addOnFailureListener { e ->
                // Pas installée depuis le Play Store, pas de réseau…
                result.error("update", e.message, null)
            }
    }

    private fun start(result: MethodChannel.Result) {
        manager.appUpdateInfo
            .addOnSuccessListener { info ->
                if (info.updateAvailability() != UpdateAvailability.UPDATE_AVAILABLE ||
                    !info.isUpdateTypeAllowed(AppUpdateType.FLEXIBLE)
                ) {
                    result.success(false)
                    return@addOnSuccessListener
                }
                manager.startUpdateFlow(
                    info,
                    activity,
                    AppUpdateOptions.newBuilder(AppUpdateType.FLEXIBLE).build(),
                )
                    .addOnSuccessListener { code -> result.success(code == Activity.RESULT_OK) }
                    .addOnFailureListener { e -> result.error("update", e.message, null) }
            }
            .addOnFailureListener { e -> result.error("update", e.message, null) }
    }

    private fun statusName(status: Int): String = when (status) {
        InstallStatus.PENDING, InstallStatus.DOWNLOADING -> "downloading"
        InstallStatus.DOWNLOADED -> "downloaded"
        InstallStatus.INSTALLED -> "none"
        InstallStatus.FAILED -> "failed"
        InstallStatus.CANCELED -> "available"
        else -> "none"
    }
}
