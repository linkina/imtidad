package com.imtidad.app

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.net.Uri
import android.os.SystemClock
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin
import java.util.Calendar

/** Une prière enregistrée par l'app : heure (ms), nom, heure affichée. */
data class WidgetPrayer(val at: Long, val name: String, val time: String)

/**
 * Outils partagés par les widgets d'Imtidad.
 *
 * L'app enregistre tout ce qui est affiché dans « HomeWidgetPreferences » :
 * les widgets ne font que choisir ce qui vaut maintenant (prochaine prière,
 * moment des adhkar, jour en cours), sans attendre l'app.
 */
object WidgetCommon {
    const val GOLD = 0xFFE9C46A.toInt()
    const val WHITE = 0xFFFFFFFF.toInt()
    const val WHITE_SOFT = 0xCCFFFFFF.toInt()

    fun prefs(context: Context): SharedPreferences = HomeWidgetPlugin.getData(context)

    fun text(prefs: SharedPreferences, key: String, fallback: String = ""): String =
        prefs.getString(key, null) ?: fallback

    /** Prières des prochains jours, dans l'ordre (« ms|nom|heure » ; …). */
    fun prayers(prefs: SharedPreferences): List<WidgetPrayer> =
        text(prefs, "prayer_list").split(";").mapNotNull { item ->
            val parts = item.split("|")
            if (parts.size < 3) return@mapNotNull null
            val at = parts[0].toLongOrNull() ?: return@mapNotNull null
            WidgetPrayer(at, parts[1], parts[2])
        }

    fun nextPrayer(prefs: SharedPreferences, now: Long): WidgetPrayer? =
        prayers(prefs).firstOrNull { it.at > now }

    /** Les prières du jour de [now] (heure du téléphone). */
    fun todayPrayers(prefs: SharedPreferences, now: Long): List<WidgetPrayer> {
        val today = dayOf(now, startHour = 0)
        return prayers(prefs).filter { dayOf(it.at, startHour = 0) == today }
    }

    /**
     * Jour « aaaa-mm-jj » de [time]. Pour les adhkar et les objectifs, le
     * jour commence à 4 h, comme dans l'app.
     */
    fun dayOf(time: Long, startHour: Int = 4): String {
        val c = Calendar.getInstance()
        c.timeInMillis = time
        if (c.get(Calendar.HOUR_OF_DAY) < startHour) c.add(Calendar.DAY_OF_MONTH, -1)
        return String.format(
            java.util.Locale.ROOT,
            "%04d-%02d-%02d",
            c.get(Calendar.YEAR),
            c.get(Calendar.MONTH) + 1,
            c.get(Calendar.DAY_OF_MONTH),
        )
    }

    /** Ouvre l'app, sur la page de [uri] (imtidad://wird, …) si donnée. */
    fun open(context: Context, uri: String? = null): PendingIntent =
        HomeWidgetLaunchIntent.getActivity(
            context,
            MainActivity::class.java,
            uri?.let { Uri.parse(it) },
        )

    /** Diffusion vers un widget (appui sur le compteur, case cochée). */
    fun broadcast(
        context: Context,
        cls: Class<*>,
        action: String,
        data: String,
    ): PendingIntent {
        val intent = Intent(context, cls).setAction(action).setData(Uri.parse(data))
        return PendingIntent.getBroadcast(
            context,
            0,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    /** Compte à rebours jusqu'à [at] dans un Chronometer. */
    fun countdown(views: RemoteViews, id: Int, at: Long, now: Long) {
        val base = SystemClock.elapsedRealtime() + (at - now)
        views.setChronometer(id, base, null, true)
        views.setChronometerCountDown(id, true)
    }

    /** Redessine tous les widgets de la classe [cls]. */
    fun refresh(context: Context, cls: Class<*>) {
        val manager = AppWidgetManager.getInstance(context)
        val ids = manager.getAppWidgetIds(ComponentName(context, cls))
        if (ids.isEmpty()) return
        context.sendBroadcast(
            Intent(context, cls)
                .setAction(AppWidgetManager.ACTION_APPWIDGET_UPDATE)
                .putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids),
        )
    }
}
