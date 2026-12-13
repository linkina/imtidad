package com.imtidad.app

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider

/**
 * Objectifs du jour.
 *
 * L'app enregistre la liste (« id \t texte \t auto|mine \t 1|0 \t lien »,
 * une ligne par objectif). Les objectifs de l'app (wird, adhkar) se
 * cochent seuls d'après l'app et ouvrent la page au toucher ; ceux de
 * l'utilisateur se cochent ici, jour par jour (« goals_done_aaaa-mm-jj »).
 */
class ImtidadGoalsWidgetProvider : HomeWidgetProvider() {
    companion object {
        const val ACTION_TOGGLE = "com.imtidad.app.GOAL_TOGGLE"
        private val rows = intArrayOf(R.id.goal1, R.id.goal2, R.id.goal3, R.id.goal4, R.id.goal5, R.id.goal6)
        private val boxes = intArrayOf(
            R.id.goal1_box, R.id.goal2_box, R.id.goal3_box,
            R.id.goal4_box, R.id.goal5_box, R.id.goal6_box,
        )
        private val texts = intArrayOf(
            R.id.goal1_text, R.id.goal2_text, R.id.goal3_text,
            R.id.goal4_text, R.id.goal5_text, R.id.goal6_text,
        )
    }

    private data class Goal(val id: String, val label: String, val auto: Boolean, val done: Boolean, val link: String)

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == ACTION_TOGGLE) {
            val id = intent.data?.schemeSpecificPart
            if (!id.isNullOrEmpty()) {
                val prefs = WidgetCommon.prefs(context)
                val key = "goals_done_${WidgetCommon.dayOf(System.currentTimeMillis())}"
                val done = WidgetCommon.text(prefs, key).split(",").filter { it.isNotEmpty() }.toMutableSet()
                if (!done.remove(id)) done.add(id)
                prefs.edit().putString(key, done.joinToString(",")).commit()
                WidgetCommon.refresh(context, ImtidadGoalsWidgetProvider::class.java)
            }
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
        val today = WidgetCommon.dayOf(System.currentTimeMillis())
        val sameDay = WidgetCommon.text(widgetData, "goals_day") == today
        val mineDone = WidgetCommon.text(widgetData, "goals_done_$today").split(",").toSet()
        val goals = WidgetCommon.text(widgetData, "goals").split("\n").mapNotNull { line ->
            val f = line.split("\t")
            if (f.size < 5 || f[0].isEmpty()) return@mapNotNull null
            val auto = f[2] == "auto"
            val done = if (auto) sameDay && f[3] == "1" else mineDone.contains(f[0])
            Goal(f[0], f[1], auto, done, f[4])
        }.take(rows.size)
        appWidgetIds.forEach { id ->
            val views = RemoteViews(context.packageName, R.layout.imtidad_widget_goals).apply {
                setTextViewText(R.id.widget_title, WidgetCommon.text(widgetData, "goals_title"))
                setTextViewText(
                    R.id.widget_count,
                    if (goals.isEmpty()) "" else "${goals.count { it.done }}/${goals.size}",
                )
                setTextViewText(R.id.widget_empty, WidgetCommon.text(widgetData, "goals_empty"))
                setViewVisibility(R.id.widget_empty, if (goals.isEmpty()) View.VISIBLE else View.GONE)
                for (i in rows.indices) {
                    val goal = goals.getOrNull(i)
                    if (goal == null) {
                        setViewVisibility(rows[i], View.GONE)
                        continue
                    }
                    setViewVisibility(rows[i], View.VISIBLE)
                    setTextViewText(texts[i], goal.label)
                    setTextColor(texts[i], if (goal.done) WidgetCommon.WHITE_SOFT else WidgetCommon.WHITE)
                    setImageViewResource(
                        boxes[i],
                        if (goal.done) R.drawable.ic_widget_checked else R.drawable.ic_widget_unchecked,
                    )
                    val action = if (goal.auto) {
                        WidgetCommon.open(context, goal.link.ifEmpty { null })
                    } else {
                        WidgetCommon.broadcast(
                            context,
                            ImtidadGoalsWidgetProvider::class.java,
                            ACTION_TOGGLE,
                            "imtidad-goal:${goal.id}",
                        )
                    }
                    setOnClickPendingIntent(rows[i], action)
                }
                setOnClickPendingIntent(R.id.widget_root, WidgetCommon.open(context))
            }
            appWidgetManager.updateAppWidget(id, views)
        }
    }
}
