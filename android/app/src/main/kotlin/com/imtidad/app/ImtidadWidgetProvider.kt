package com.imtidad.app

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

/**
 * Widget d'écran d'accueil : prochaine prière et wird du jour.
 *
 * L'app enregistre les prochaines prières (« heure en ms|texte » séparés
 * par « ; ») : le widget affiche la première qui n'est pas encore passée,
 * même si l'app n'a pas été ouverte depuis.
 */
class ImtidadWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val now = System.currentTimeMillis()
        var next = widgetData.getString("no_prayer", "") ?: ""
        for (item in (widgetData.getString("prayers", "") ?: "").split(";")) {
            val parts = item.split("|", limit = 2)
            if (parts.size < 2) continue
            val time = parts[0].toLongOrNull() ?: continue
            if (time > now) {
                next = parts[1]
                break
            }
        }
        val percent = (widgetData.getString("wird_pct", "0") ?: "0").toIntOrNull() ?: 0
        appWidgetIds.forEach { id ->
            val views = RemoteViews(context.packageName, R.layout.imtidad_widget).apply {
                setTextViewText(R.id.widget_hijri, widgetData.getString("hijri", "") ?: "")
                setTextViewText(R.id.widget_prayer, next)
                setTextViewText(R.id.widget_wird, widgetData.getString("wird", "") ?: "")
                setProgressBar(R.id.widget_progress, 100, percent, false)
                setOnClickPendingIntent(
                    R.id.widget_root,
                    HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java),
                )
            }
            appWidgetManager.updateAppWidget(id, views)
        }
    }
}
