package com.imtidad.app

import android.app.Activity
import com.google.android.play.core.review.ReviewManagerFactory
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/// Fenêtre d'avis de Google Play dans l'app (bibliothèque Play In-App
/// Review). Google ne dit jamais si la personne a donné un avis, ni si la
/// fenêtre s'est affichée. Ne marche que pour une app installée depuis le
/// Play Store.
class InAppReview(private val activity: Activity, messenger: BinaryMessenger) {
    init {
        MethodChannel(messenger, "imtidad/review").setMethodCallHandler { call, result ->
            when (call.method) {
                "ask" -> ask(result)
                else -> result.notImplemented()
            }
        }
    }

    private fun ask(result: MethodChannel.Result) {
        val manager = ReviewManagerFactory.create(activity)
        manager.requestReviewFlow()
            .addOnSuccessListener { info ->
                manager.launchReviewFlow(activity, info)
                    .addOnSuccessListener { result.success(null) }
                    .addOnFailureListener { e -> result.error("review", e.message, null) }
            }
            .addOnFailureListener { e ->
                // Pas installée depuis le Play Store, pas de réseau…
                result.error("review", e.message, null)
            }
    }
}
