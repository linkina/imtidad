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

/// Une notification programmée par l'app : prière avec adhan, ou
/// notification simple ([notice] : prière sans adhan, rappel…).
data class AdhanEntry(
    val id: Int,
    val at: Long,
    /// Son dans res/raw (vide : son du téléphone).
    val raw: String,
    val title: String,
    val body: String,
    /// Bouton « Arrêter » (vide : pas de bouton).
    val stopLabel: String,
    val channelName: String,
    val notice: Boolean = false,
    val channel: String = "",
    val silent: Boolean = false,
    /// Adresse ouverte au toucher (imtidad://…).
    val payload: String = "",
) {
    /// Les prières ont les numéros sous 100, les rappels au-dessus.
    val isPrayer get() = id < 100

    fun toJson(): JSONObject = JSONObject()
        .put("id", id).put("at", at).put("raw", raw).put("title", title)
        .put("body", body).put("stopLabel", stopLabel).put("channelName", channelName)
        .put("notice", notice).put("channel", channel).put("silent", silent)
        .put("payload", payload)

    fun toIntent(i: Intent): Intent = i
        .putExtra("id", id).putExtra("at", at).putExtra("raw", raw).putExtra("title", title)
        .putExtra("body", body).putExtra("stopLabel", stopLabel)
        .putExtra("channelName", channelName).putExtra("notice", notice)
        .putExtra("channel", channel).putExtra("silent", silent)
        .putExtra("payload", payload)

    companion object {
        // Les champs absents viennent d'une liste enregistrée par une
        // ancienne version de l'app (adhans seulement).
        fun fromJson(o: JSONObject) = AdhanEntry(
            o.getInt("id"), o.getLong("at"), o.getString("raw"), o.getString("title"),
            o.getString("body"), o.getString("stopLabel"), o.getString("channelName"),
            o.optBoolean("notice"), o.optString("channel"), o.optBoolean("silent"),
            o.optString("payload"),
        )

        fun fromMap(m: Map<*, *>) = AdhanEntry(
            (m["id"] as Number).toInt(), (m["at"] as Number).toLong(), m["raw"] as String,
            m["title"] as String, m["body"] as String, m["stopLabel"] as String,
            m["channelName"] as String, m["notice"] as? Boolean ?: false,
            m["channel"] as? String ?: "", m["silent"] as? Boolean ?: false,
            m["payload"] as? String ?: "",
        )

        fun fromIntent(i: Intent) = AdhanEntry(
            i.getIntExtra("id", 0), i.getLongExtra("at", 0L), i.getStringExtra("raw") ?: "",
            i.getStringExtra("title") ?: "", i.getStringExtra("body") ?: "",
            i.getStringExtra("stopLabel") ?: "", i.getStringExtra("channelName") ?: "",
            i.getBooleanExtra("notice", false), i.getStringExtra("channel") ?: "",
            i.getBooleanExtra("silent", false), i.getStringExtra("payload") ?: "",
        )
    }
}

/// Que faire d'une notification livrée en retard par le téléphone ?
enum class Lateness { ON_TIME, QUIET, EXPIRED }

/// Prières et rappels programmés avec AlarmManager : à l'heure,
/// AdhanService joue l'adhan lui-même, ce qui permet de le couper avec les
/// boutons du téléphone ; le reste est une notification simple.
///
/// Certains téléphones retiennent les alarmes pour économiser la batterie
/// et les livrent toutes ensemble au déverrouillage : [fire] compare donc
/// l'heure prévue à l'heure réelle.
object AdhanAlarms {
    private const val PREFS = "imtidad_adhan"
    private const val KEY = "entries"
    private const val KEY_LATE = "lateAt"

    private const val MINUTE = 60_000L

    /// Au-delà, c'est un vrai retard : l'adhan ne sonne plus.
    const val LATE_MS = 10 * MINUTE

    /// Au-delà, une prière n'est plus affichée.
    const val PRAYER_EXPIRES_MS = 30 * MINUTE

    /// Au-delà, un rappel n'est plus affiché.
    const val REMINDER_EXPIRES_MS = 60 * MINUTE

    /// [AdhanEntry.at] vaut 0 pour une alarme posée par une ancienne version.
    fun lateness(e: AdhanEntry, now: Long): Lateness {
        val late = if (e.at == 0L) 0L else now - e.at
        return when {
            late > (if (e.isPrayer) PRAYER_EXPIRES_MS else REMINDER_EXPIRES_MS) ->
                Lateness.EXPIRED
            late > LATE_MS && e.isPrayer -> Lateness.QUIET
            else -> Lateness.ON_TIME
        }
    }

    private fun prefs(ctx: Context) = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    /// Heure prévue de la dernière notification livrée en retard (0 : aucune).
    fun lastLate(ctx: Context): Long = prefs(ctx).getLong(KEY_LATE, 0L)

    /// Numéros des notifications d'adhan (loin de ceux de Dart).
    fun notificationId(id: Int) = 7000 + id

    private fun load(ctx: Context): MutableList<AdhanEntry> {
        val s = prefs(ctx).getString(KEY, null)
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
        prefs(ctx).edit().putString(KEY, a.toString()).apply()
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
        when {
            !exact -> am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, e.at, pending(ctx, e))
            // Une prière qui sonne est posée comme un réveil : c'est la seule
            // alarme qu'Android ne décale jamais, même en veille profonde.
            e.isPrayer && !e.silent -> am.setAlarmClock(
                AlarmManager.AlarmClockInfo(e.at, openApp(ctx)),
                pending(ctx, e),
            )
            else -> am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, e.at, pending(ctx, e))
        }
    }

    private fun disarm(ctx: Context, e: AdhanEntry) {
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        am.cancel(pending(ctx, e))
    }

    /// Remplace les notifications dont le numéro est dans [range] par [entries].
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

    /// Après un redémarrage (AlarmManager a tout oublié) ou quand les alarmes
    /// exactes viennent d'être autorisées.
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
                c.setSound(
                    soundUri(ctx, e.raw),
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

    /// Ouvre le contenu de la notification, comme celles des notifications
    /// Dart (flutter_local_notifications lit cette action et ces champs).
    private fun openPayload(ctx: Context, e: AdhanEntry): PendingIntent {
        if (e.payload.isEmpty()) return openApp(ctx)
        return PendingIntent.getActivity(
            ctx,
            notificationId(e.id),
            Intent(ctx, MainActivity::class.java)
                .setAction("SELECT_NOTIFICATION")
                .putExtra("notificationId", notificationId(e.id))
                .putExtra("payload", e.payload)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    /// Canal d'une notification simple, identique à celui de soundDetails
    /// (lib/src/reminders/sounds.dart) : un canal par son.
    private fun noticeChannel(ctx: Context, e: AdhanEntry): String {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = ctx.getSystemService(NotificationManager::class.java)
            if (nm.getNotificationChannel(e.channel) == null) {
                val c = NotificationChannel(
                    e.channel,
                    e.channelName,
                    if (e.silent) NotificationManager.IMPORTANCE_LOW
                    else NotificationManager.IMPORTANCE_HIGH,
                )
                c.enableVibration(true)
                if (e.silent) {
                    c.setSound(null, null)
                } else if (e.raw.isNotEmpty()) {
                    c.setSound(
                        soundUri(ctx, e.raw),
                        AudioAttributes.Builder()
                            .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                            .build(),
                    )
                }
                nm.createNotificationChannel(c)
            }
        }
        return e.channel
    }

    private fun soundUri(ctx: Context, raw: String): Uri {
        val res = ctx.resources.getIdentifier(raw, "raw", ctx.packageName)
        return Uri.parse("android.resource://${ctx.packageName}/$res")
    }

    private fun show(ctx: Context, e: AdhanEntry, b: NotificationCompat.Builder) {
        val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.notify(notificationId(e.id), b.build())
    }

    /// Notification simple : prière sans adhan, rappel.
    private fun notifySimple(ctx: Context, e: AdhanEntry) {
        val b = NotificationCompat.Builder(ctx, noticeChannel(ctx, e))
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(e.title)
            .setContentText(e.body)
            .setPriority(
                if (e.silent) NotificationCompat.PRIORITY_LOW
                else NotificationCompat.PRIORITY_HIGH,
            )
            .setContentIntent(openPayload(ctx, e))
            .setAutoCancel(true)
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O && !e.silent) {
            // Avant Android 8, le son n'est pas porté par un canal.
            if (e.raw.isEmpty()) b.setDefaults(NotificationCompat.DEFAULT_SOUND)
            else b.setSound(soundUri(ctx, e.raw))
        }
        if (e.stopLabel.isNotEmpty()) {
            b.setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            if (!e.silent) b.addAction(0, e.stopLabel, cancelIntent(ctx, e.id))
        }
        show(ctx, e, b)
    }

    /// Prière livrée un peu en retard : on garde l'heure, sans aucun son.
    private fun notifyQuiet(ctx: Context, e: AdhanEntry) {
        show(
            ctx, e,
            NotificationCompat.Builder(ctx, silentChannel(ctx, e.channelName))
                .setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle(e.title)
                .setContentText(e.body)
                .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
                .setContentIntent(openPayload(ctx, e))
                .setAutoCancel(true)
                .setSilent(true),
        )
    }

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
        val now = System.currentTimeMillis()
        if (e.at != 0L && now - e.at > LATE_MS) {
            // Signalé à la prochaine ouverture (NotificationHealth, Dart).
            prefs(ctx).edit().putLong(KEY_LATE, e.at).apply()
        }
        when (lateness(e, now)) {
            Lateness.EXPIRED -> return
            Lateness.QUIET -> return notifyQuiet(ctx, e)
            Lateness.ON_TIME -> {}
        }
        if (e.notice) return notifySimple(ctx, e)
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
            "android.intent.action.QUICKBOOT_POWERON",
            AlarmManager.ACTION_SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED -> AdhanAlarms.rearm(context)
        }
    }
}
