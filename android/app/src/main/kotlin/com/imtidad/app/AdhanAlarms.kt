package com.imtidad.app

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.AudioManager
import android.net.Uri
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import org.json.JSONArray
import org.json.JSONObject

/// Une prière avec adhan, programmée par l'app.
data class AdhanEntry(
    val id: Int,
    val at: Long,
    val raw: String,
    val title: String,
    val body: String,
    val stopLabel: String,
    val channelName: String,
) {
    fun toJson(): JSONObject = JSONObject()
        .put("id", id).put("at", at).put("raw", raw).put("title", title)
        .put("body", body).put("stopLabel", stopLabel).put("channelName", channelName)

    fun toIntent(i: Intent): Intent = i
        .putExtra("id", id).putExtra("raw", raw).putExtra("title", title)
        .putExtra("body", body).putExtra("stopLabel", stopLabel)
        .putExtra("channelName", channelName)

    companion object {
        fun fromJson(o: JSONObject) = AdhanEntry(
            o.getInt("id"), o.getLong("at"), o.getString("raw"), o.getString("title"),
            o.getString("body"), o.getString("stopLabel"), o.getString("channelName"),
        )

        fun fromMap(m: Map<*, *>) = AdhanEntry(
            (m["id"] as Number).toInt(), (m["at"] as Number).toLong(), m["raw"] as String,
            m["title"] as String, m["body"] as String, m["stopLabel"] as String,
            m["channelName"] as String,
        )

        fun fromIntent(i: Intent) = AdhanEntry(
            i.getIntExtra("id", 0), 0L, i.getStringExtra("raw") ?: "",
            i.getStringExtra("title") ?: "", i.getStringExtra("body") ?: "",
            i.getStringExtra("stopLabel") ?: "", i.getStringExtra("channelName") ?: "",
        )
    }
}

/// Adhans programmés avec AlarmManager : à l'heure, AdhanService joue
/// l'adhan lui-même, ce qui permet de le couper avec les boutons du
/// téléphone. Les prières sans adhan restent des notifications simples.
object AdhanAlarms {
    private const val PREFS = "imtidad_adhan"
    private const val KEY = "entries"

    /// Numéros des notifications d'adhan (loin de ceux de Dart).
    fun notificationId(id: Int) = 7000 + id

    private fun load(ctx: Context): MutableList<AdhanEntry> {
        val s = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY, null)
            ?: return mutableListOf()
        return try {
            val a = JSONArray(s)
            MutableList(a.length()) { AdhanEntry.fromJson(a.getJSONObject(it)) }
        } catch (e: Exception) {
            mutableListOf()
        }
    }

    private fun save(ctx: Context, entries: List<AdhanEntry>) {
        val a = JSONArray()
        entries.forEach { a.put(it.toJson()) }
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
            .putString(KEY, a.toString()).apply()
    }

    private fun pending(ctx: Context, e: AdhanEntry): PendingIntent =
        PendingIntent.getBroadcast(
            ctx,
            e.id,
            e.toIntent(Intent(ctx, AdhanAlarmReceiver::class.java)),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

    private fun arm(ctx: Context, e: AdhanEntry) {
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val exact = Build.VERSION.SDK_INT < Build.VERSION_CODES.S || am.canScheduleExactAlarms()
        if (exact) {
            am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, e.at, pending(ctx, e))
        } else {
            am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, e.at, pending(ctx, e))
        }
    }

    private fun disarm(ctx: Context, e: AdhanEntry) {
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        am.cancel(pending(ctx, e))
    }

    /// Remplace les adhans dont le numéro est dans [range] par [entries].
    fun replace(ctx: Context, range: IntRange, entries: List<AdhanEntry>) {
        val now = System.currentTimeMillis()
        val kept = load(ctx).filter { it.id !in range && it.at > now }.toMutableList()
        load(ctx).filter { it.id in range }.forEach { disarm(ctx, it) }
        for (e in entries) {
            if (e.at <= now) continue
            kept.removeAll { it.id == e.id }
            kept.add(e)
            arm(ctx, e)
        }
        save(ctx, kept)
    }

    fun count(ctx: Context): Int {
        val now = System.currentTimeMillis()
        return load(ctx).count { it.at > now }
    }

    /// Après un redémarrage : AlarmManager a tout oublié.
    fun rearm(ctx: Context) {
        val now = System.currentTimeMillis()
        val kept = load(ctx).filter { it.at > now }
        kept.forEach { arm(ctx, it) }
        save(ctx, kept)
    }

    fun forget(ctx: Context, id: Int) {
        save(ctx, load(ctx).filter { it.id != id })
    }

    /// Canal avec le son de l'adhan : utilisé quand l'app ne peut pas jouer
    /// l'adhan elle-même (mode silencieux, Ne pas déranger, service refusé).
    /// Même nom que le canal créé par les notifications Dart.
    fun soundChannel(ctx: Context, e: AdhanEntry): String {
        val id = "prayer_${e.raw}"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = ctx.getSystemService(NotificationManager::class.java)
            if (nm.getNotificationChannel(id) == null) {
                val c = NotificationChannel(id, e.channelName, NotificationManager.IMPORTANCE_HIGH)
                val res = ctx.resources.getIdentifier(e.raw, "raw", ctx.packageName)
                c.setSound(
                    Uri.parse("android.resource://${ctx.packageName}/$res"),
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build(),
                )
                c.lockscreenVisibility = NotificationCompat.VISIBILITY_PUBLIC
                nm.createNotificationChannel(c)
            }
        }
        return id
    }

    /// Canal sans son : la notification de l'adhan joué par l'app.
    fun silentChannel(ctx: Context, name: String): String {
        val id = "prayer_adhan_live"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = ctx.getSystemService(NotificationManager::class.java)
            if (nm.getNotificationChannel(id) == null) {
                val c = NotificationChannel(id, name, NotificationManager.IMPORTANCE_HIGH)
                c.setSound(null, null)
                c.enableVibration(false)
                c.lockscreenVisibility = NotificationCompat.VISIBILITY_PUBLIC
                nm.createNotificationChannel(c)
            }
        }
        return id
    }

    fun openApp(ctx: Context): PendingIntent = PendingIntent.getActivity(
        ctx,
        0,
        Intent(ctx, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    /// Notification classique, avec le son de l'adhan joué par Android
    /// (comme avant) : balayer la notification coupe le son.
    fun notifyWithSound(ctx: Context, e: AdhanEntry) {
        val n = NotificationCompat.Builder(ctx, soundChannel(ctx, e))
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(e.title)
            .setContentText(e.body)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setContentIntent(openApp(ctx))
            .setAutoCancel(true)
            .addAction(0, e.stopLabel, cancelIntent(ctx, e.id))
            .build()
        val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.notify(notificationId(e.id), n)
    }

    private fun cancelIntent(ctx: Context, id: Int): PendingIntent = PendingIntent.getBroadcast(
        ctx,
        notificationId(id),
        Intent(ctx, AdhanCancelReceiver::class.java).putExtra("id", id),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    /// L'app peut-elle jouer l'adhan elle-même ? Non en silencieux,
    /// en vibreur ou en Ne pas déranger : Android décide alors, comme avant.
    fun canPlay(ctx: Context): Boolean {
        val am = ctx.getSystemService(Context.AUDIO_SERVICE) as AudioManager
        if (am.ringerMode != AudioManager.RINGER_MODE_NORMAL) return false
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val nm = ctx.getSystemService(NotificationManager::class.java)
            if (nm.currentInterruptionFilter > NotificationManager.INTERRUPTION_FILTER_ALL) {
                return false
            }
            if (!nm.areNotificationsEnabled()) return false
        }
        return true
    }

    fun fire(ctx: Context, e: AdhanEntry) {
        forget(ctx, e.id)
        if (!canPlay(ctx)) {
            notifyWithSound(ctx, e)
            return
        }
        try {
            ContextCompat.startForegroundService(
                ctx,
                e.toIntent(Intent(ctx, AdhanService::class.java).setAction(AdhanService.PLAY)),
            )
        } catch (x: Exception) {
            // Android 12+ : service refusé (alarme non exacte, économie de
            // batterie…). Le son de la notification prend le relais.
            notifyWithSound(ctx, e)
        }
    }
}

class AdhanAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        AdhanAlarms.fire(context, AdhanEntry.fromIntent(intent))
    }
}

/// Bouton « Arrêter » d'une notification sonore (repli).
class AdhanCancelReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.cancel(AdhanAlarms.notificationId(intent.getIntExtra("id", 0)))
    }
}

class AdhanBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            "android.intent.action.QUICKBOOT_POWERON" -> AdhanAlarms.rearm(context)
        }
    }
}
