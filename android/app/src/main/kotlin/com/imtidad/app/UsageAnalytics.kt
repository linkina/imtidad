package com.imtidad.app

import android.content.Context
import android.os.Bundle
import com.google.firebase.analytics.FirebaseAnalytics
import com.google.firebase.analytics.FirebaseAnalytics.ConsentStatus
import com.google.firebase.analytics.FirebaseAnalytics.ConsentType
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/// Statistiques d'utilisation (Google Analytics), avec l'accord de la
/// personne seulement : la mesure est coupée dans AndroidManifest.xml, et
/// « enable » ne l'allume qu'après un « oui » (lib/src/app/usage_stats.dart).
/// Seul le nom de l'écran est envoyé ; Google calcule la durée.
class UsageAnalytics(private val context: Context, messenger: BinaryMessenger) {
    init {
        MethodChannel(messenger, "imtidad/usage").setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "enable" -> {
                        enable(call.argument<Boolean>("on") ?: false)
                        result.success(null)
                    }
                    "screen" -> {
                        val name = call.argument<String>("name") ?: ""
                        analytics().logEvent(
                            FirebaseAnalytics.Event.SCREEN_VIEW,
                            Bundle().apply {
                                putString(FirebaseAnalytics.Param.SCREEN_NAME, name)
                                putString(FirebaseAnalytics.Param.SCREEN_CLASS, name)
                            },
                        )
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("usage", e.message, null)
            }
        }
    }

    private fun analytics() = FirebaseAnalytics.getInstance(context)

    private fun enable(on: Boolean) {
        val analytics = analytics()
        // La publicité reste refusée dans tous les cas.
        analytics.setConsent(
            mapOf(
                ConsentType.ANALYTICS_STORAGE to
                    if (on) ConsentStatus.GRANTED else ConsentStatus.DENIED,
                ConsentType.AD_STORAGE to ConsentStatus.DENIED,
                ConsentType.AD_USER_DATA to ConsentStatus.DENIED,
                ConsentType.AD_PERSONALIZATION to ConsentStatus.DENIED,
            )
        )
        analytics.setAnalyticsCollectionEnabled(on)
        // Accord retiré : l'identifiant de statistiques est effacé.
        if (!on) analytics.resetAnalyticsData()
    }
}
