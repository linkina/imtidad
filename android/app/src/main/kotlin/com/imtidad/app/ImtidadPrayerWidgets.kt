package com.imtidad.app

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider

/** Prochaine prière et compte à rebours dans [views] (petit et moyen widgets). */
private fun RemoteViews.showNextPrayer(widgetData: SharedPreferences, now: Long) {
    val next = WidgetCommon.nextPrayer(widgetData, now)
    if (next == null) {
        setTextViewText(R.id.widget_prayer, WidgetCommon.text(widgetData, "no_prayer"))
        setViewVisibility(R.id.widget_countdown, View.GONE)
    } else {
        setTextViewText(R.id.widget_prayer, "${next.name} ${next.time}")
        setViewVisibility(R.id.widget_countdown, View.VISIBLE)
        WidgetCommon.countdown(this, R.id.widget_countdown, next.at, now)
    }
}

/** Petit widget (2 × 1) : prochaine prière et compte à rebours. */
class ImtidadSmallWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val now = System.currentTimeMillis()
        appWidgetIds.forEach { id ->
            val views = RemoteViews(context.packageName, R.layout.imtidad_widget_small).apply {
                showNextPrayer(widgetData, now)
                setOnClickPendingIntent(R.id.widget_root, WidgetCommon.open(context))
            }
            appWidgetManager.updateAppWidget(id, views)
        }
    }
}

/** Widget moyen (4 × 1) : prochaine prière et wird du jour. */
class ImtidadMediumWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val now = System.currentTimeMillis()
        val percent = WidgetCommon.text(widgetData, "wird_pct", "0").toIntOrNull() ?: 0
        appWidgetIds.forEach { id ->
            val views = RemoteViews(context.packageName, R.layout.imtidad_widget_medium).apply {
                showNextPrayer(widgetData, now)
                setTextViewText(R.id.widget_wird, WidgetCommon.text(widgetData, "wird"))
                setProgressBar(R.id.widget_progress, 100, percent, false)
                setOnClickPendingIntent(R.id.widget_root, WidgetCommon.open(context))
                setOnClickPendingIntent(R.id.widget_wird_box, WidgetCommon.open(context, "imtidad://wird"))
            }
            appWidgetManager.updateAppWidget(id, views)
        }
    }
}
