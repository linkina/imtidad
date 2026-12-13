package com.imtidad.app

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider
import java.util.Calendar

/**
 * Adhkar du moment : ceux du matin jusqu'à l'Asr, puis ceux du soir.
 *
 * L'app enregistre les heures de passage d'un moment à l'autre
 * (« ms|morning » ; « ms|evening » ; …) et l'avancement du jour ; un
 * nouveau jour repart de zéro même si l'app n'a pas été ouverte.
 */
class ImtidadAdhkarWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val now = System.currentTimeMillis()
        val moment = momentAt(widgetData, now)
        val sameDay = WidgetCommon.text(widgetData, "adhkar_day") == WidgetCommon.dayOf(now)
        val line = if (sameDay) {
            WidgetCommon.text(widgetData, "adhkar_${moment}_line")
        } else {
            WidgetCommon.text(widgetData, "adhkar_${moment}_fresh")
        }
        val percent = if (sameDay) {
            WidgetCommon.text(widgetData, "adhkar_${moment}_pct", "0").toIntOrNull() ?: 0
        } else {
            0
        }
        appWidgetIds.forEach { id ->
            val views = RemoteViews(context.packageName, R.layout.imtidad_widget_adhkar).apply {
                setTextViewText(R.id.widget_title, WidgetCommon.text(widgetData, "adhkar_${moment}_title"))
                setTextViewText(R.id.widget_line, line)
                setProgressBar(R.id.widget_progress, 100, percent, false)
                setOnClickPendingIntent(
                    R.id.widget_root,
                    WidgetCommon.open(context, "imtidad://adhkar?m=$moment"),
                )
            }
            appWidgetManager.updateAppWidget(id, views)
        }
    }

    /** « morning » ou « evening » à l'instant [now]. */
    private fun momentAt(widgetData: SharedPreferences, now: Long): String {
        var moment: String? = null
        for (item in WidgetCommon.text(widgetData, "adhkar_slots").split(";")) {
            val parts = item.split("|")
            if (parts.size < 2) continue
            val at = parts[0].toLongOrNull() ?: continue
            if (at <= now) moment = parts[1] else break
        }
        if (moment != null) return moment
        val hour = Calendar.getInstance().get(Calendar.HOUR_OF_DAY)
        return if (hour in 4..14) "morning" else "evening"
    }
}
