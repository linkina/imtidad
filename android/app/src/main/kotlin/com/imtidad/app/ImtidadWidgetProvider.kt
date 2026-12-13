package com.imtidad.app

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider

/**
 * Grand widget (4 × 2) : date hégirienne, prochaine prière avec compte à
 * rebours, prières du jour, wird du jour et série.
 *
 * Le nom de la classe ne change pas : les widgets déjà posés restent.
 */
class ImtidadWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val now = System.currentTimeMillis()
        val next = WidgetCommon.nextPrayer(widgetData, now)
        val today = WidgetCommon.todayPrayers(widgetData, now)
        val percent = WidgetCommon.text(widgetData, "wird_pct", "0").toIntOrNull() ?: 0
        val showHijri = WidgetCommon.text(widgetData, "opt_hijri", "1") == "1"
        val showToday = WidgetCommon.text(widgetData, "opt_today", "1") == "1"
        val showStreak = WidgetCommon.text(widgetData, "opt_streak", "1") == "1"
        val names = intArrayOf(R.id.p1_name, R.id.p2_name, R.id.p3_name, R.id.p4_name, R.id.p5_name)
        val times = intArrayOf(R.id.p1_time, R.id.p2_time, R.id.p3_time, R.id.p4_time, R.id.p5_time)
        appWidgetIds.forEach { id ->
            val views = RemoteViews(context.packageName, R.layout.imtidad_widget).apply {
                setTextViewText(R.id.widget_hijri, WidgetCommon.text(widgetData, "hijri"))
                setViewVisibility(R.id.widget_hijri, if (showHijri) View.VISIBLE else View.INVISIBLE)
                if (next == null) {
                    setTextViewText(R.id.widget_prayer, WidgetCommon.text(widgetData, "no_prayer"))
                    setViewVisibility(R.id.widget_countdown, View.GONE)
                } else {
                    setTextViewText(R.id.widget_prayer, "${next.name} ${next.time}")
                    setViewVisibility(R.id.widget_countdown, View.VISIBLE)
                    WidgetCommon.countdown(this, R.id.widget_countdown, next.at, now)
                }
                val showRow = showToday && today.size >= 5
                setViewVisibility(R.id.widget_today, if (showRow) View.VISIBLE else View.GONE)
                if (showRow) {
                    for (i in 0 until 5) {
                        val p = today[i]
                        val isNext = next != null && p.at == next.at
                        setTextViewText(names[i], p.name)
                        setTextViewText(times[i], p.time)
                        setTextColor(names[i], if (isNext) WidgetCommon.GOLD else WidgetCommon.WHITE_SOFT)
                        setTextColor(times[i], if (isNext) WidgetCommon.GOLD else WidgetCommon.WHITE)
                    }
                }
                setTextViewText(R.id.widget_wird, WidgetCommon.text(widgetData, "wird"))
                setProgressBar(R.id.widget_progress, 100, percent, false)
                setTextViewText(R.id.widget_streak, WidgetCommon.text(widgetData, "streak", "0"))
                setViewVisibility(R.id.widget_streak_box, if (showStreak) View.VISIBLE else View.GONE)
                setOnClickPendingIntent(R.id.widget_root, WidgetCommon.open(context))
                setOnClickPendingIntent(R.id.widget_wird_box, WidgetCommon.open(context, "imtidad://wird"))
            }
            appWidgetManager.updateAppWidget(id, views)
        }
    }
}
