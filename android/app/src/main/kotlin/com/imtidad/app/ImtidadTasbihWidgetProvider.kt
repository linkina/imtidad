package com.imtidad.app

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider

/**
 * Compteur de dhikr : chaque appui ajoute un au compte en attente
 * (« tasbih_pending ») ; l'app l'ajoute au tasbih quand elle s'ouvre.
 */
class ImtidadTasbihWidgetProvider : HomeWidgetProvider() {
    companion object {
        const val ACTION_TAP = "com.imtidad.app.TASBIH_TAP"

        /** Compte affiché : celui de l'app plus les appuis en attente. */
        fun shown(widgetData: SharedPreferences): Int {
            val goal = WidgetCommon.text(widgetData, "tasbih_goal", "0").toIntOrNull() ?: 0
            var count = WidgetCommon.text(widgetData, "tasbih_count", "0").toIntOrNull() ?: 0
            val pending = WidgetCommon.text(widgetData, "tasbih_pending", "0").toIntOrNull() ?: 0
            // Même règle que l'app : l'objectif atteint, l'appui suivant
            // commence un nouveau tour.
            repeat(pending) {
                if (goal > 0 && count >= goal) count = 0
                count++
            }
            return count
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == ACTION_TAP) {
            val prefs = WidgetCommon.prefs(context)
            val pending = WidgetCommon.text(prefs, "tasbih_pending", "0").toIntOrNull() ?: 0
            prefs.edit().putString("tasbih_pending", "${pending + 1}").commit()
            WidgetCommon.refresh(context, ImtidadTasbihWidgetProvider::class.java)
            return
        }
        super.onReceive(context, intent)
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val goal = WidgetCommon.text(widgetData, "tasbih_goal", "0").toIntOrNull() ?: 0
        val count = shown(widgetData)
        appWidgetIds.forEach { id ->
            val views = RemoteViews(context.packageName, R.layout.imtidad_widget_tasbih).apply {
                setTextViewText(R.id.widget_label, WidgetCommon.text(widgetData, "tasbih_label"))
                setTextViewText(R.id.widget_count, "$count")
                setTextViewText(R.id.widget_goal, if (goal > 0) "/ $goal" else "")
                setOnClickPendingIntent(
                    R.id.widget_tap,
                    WidgetCommon.broadcast(
                        context,
                        ImtidadTasbihWidgetProvider::class.java,
                        ACTION_TAP,
                        "imtidad-tasbih:tap",
                    ),
                )
                setOnClickPendingIntent(R.id.widget_open, WidgetCommon.open(context, "imtidad://tasbih"))
            }
            appWidgetManager.updateAppWidget(id, views)
        }
    }
}
