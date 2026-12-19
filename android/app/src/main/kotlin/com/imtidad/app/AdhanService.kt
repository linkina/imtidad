package com.imtidad.app

import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.media.VolumeProvider
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.net.Uri
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import android.os.SystemClock
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat

/// Joue l'adhan et le coupe dès qu'on appuie sur un bouton du téléphone :
/// volume (écran éteint compris, grâce à la MediaSession) ou marche/arrêt
/// (l'écran s'allume ou s'éteint). Le bouton « Arrêter » de la notification
/// et le balayage de la notification le coupent aussi.
class AdhanService : Service() {
    companion object {
        const val PLAY = "com.imtidad.app.adhan.PLAY"
        const val STOP = "com.imtidad.app.adhan.STOP"

        /// Les premières secondes, on ignore l'écran qui s'allume : certains
        /// téléphones allument l'écran à l'arrivée d'une notification.
        private const val GRACE_MS = 2500L
    }

    private var player: MediaPlayer? = null
    private var session: MediaSession? = null
    private var focus: AudioFocusRequest? = null
    private var entry: AdhanEntry? = null
    private var startedAt = 0L
    private var receiverOn = false

    private val buttons = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            if (SystemClock.elapsedRealtime() - startedAt < GRACE_MS) return
            stopAdhan(keepNotification = true)
        }
    }

    private val focusListener = AudioManager.OnAudioFocusChangeListener { change ->
        // Appel entrant, autre son prioritaire : on coupe.
        if (change == AudioManager.AUDIOFOCUS_LOSS ||
            change == AudioManager.AUDIOFOCUS_LOSS_TRANSIENT
        ) {
            stopAdhan(keepNotification = true)
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == STOP) {
            stopAdhan(keepNotification = intent.getBooleanExtra("keep", true))
            return START_NOT_STICKY
        }
        if (intent?.action != PLAY) {
            stopSelf()
            return START_NOT_STICKY
        }
        val e = AdhanEntry.fromIntent(intent)
        // Un adhan déjà en cours : on le remplace.
        release()
        entry = e
        try {
            ServiceCompat.startForeground(
                this,
                AdhanAlarms.notificationId(e.id),
                notification(e, playing = true),
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK
                } else {
                    0
                },
            )
        } catch (x: Exception) {
            AdhanAlarms.notifyWithSound(this, e)
            stopSelf()
            return START_NOT_STICKY
        }
        if (!play(e)) {
            ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE)
            AdhanAlarms.notifyWithSound(this, e)
            stopSelf()
        }
        return START_NOT_STICKY
    }

    private fun attributes(): AudioAttributes = AudioAttributes.Builder()
        // Même volume que le son des notifications, comme avant.
        .setUsage(AudioAttributes.USAGE_NOTIFICATION)
        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
        .build()

    private fun play(e: AdhanEntry): Boolean {
        val res = resources.getIdentifier(e.raw, "raw", packageName)
        if (res == 0) return false
        return try {
            val p = MediaPlayer()
            p.setAudioAttributes(attributes())
            p.setDataSource(this, Uri.parse("android.resource://$packageName/$res"))
            p.setWakeMode(this, PowerManager.PARTIAL_WAKE_LOCK)
            p.setOnCompletionListener { stopAdhan(keepNotification = true) }
            p.setOnErrorListener { _, _, _ ->
                stopAdhan(keepNotification = true)
                true
            }
            p.prepare()
            requestFocus()
            startedAt = SystemClock.elapsedRealtime()
            p.start()
            player = p
            listenToButtons()
            true
        } catch (x: Exception) {
            false
        }
    }

    private fun requestFocus() {
        val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val r = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
                .setAudioAttributes(attributes())
                .setOnAudioFocusChangeListener(focusListener)
                .build()
            focus = r
            am.requestAudioFocus(r)
        } else {
            @Suppress("DEPRECATION")
            am.requestAudioFocus(
                focusListener,
                AudioManager.STREAM_NOTIFICATION,
                AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK,
            )
        }
    }

    private fun abandonFocus() {
        val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            focus?.let { am.abandonAudioFocusRequest(it) }
        } else {
            @Suppress("DEPRECATION")
            am.abandonAudioFocus(focusListener)
        }
        focus = null
    }

    private fun listenToButtons() {
        // Boutons volume : une MediaSession « à distance » reçoit les appuis,
        // même écran éteint et téléphone verrouillé, sans changer le volume.
        val s = MediaSession(this, "imtidad-adhan")
        s.setPlaybackToRemote(object : VolumeProvider(VOLUME_CONTROL_RELATIVE, 100, 50) {
            override fun onAdjustVolume(direction: Int) = onButton()
            override fun onSetVolumeTo(volume: Int) = onButton()
        })
        s.setCallback(object : MediaSession.Callback() {
            override fun onMediaButtonEvent(mediaButtonIntent: Intent): Boolean {
                onButton()
                return true
            }

            override fun onStop() = onButton()
            override fun onPause() = onButton()
        })
        s.setPlaybackState(
            PlaybackState.Builder()
                .setActions(PlaybackState.ACTION_STOP or PlaybackState.ACTION_PAUSE)
                .setState(PlaybackState.STATE_PLAYING, 0, 1f)
                .build(),
        )
        s.isActive = true
        session = s

        // Bouton marche/arrêt : l'écran s'allume ou s'éteint. Et, au cas où
        // la MediaSession ne recevrait pas la touche, le volume qui change.
        val f = IntentFilter().apply {
            addAction(Intent.ACTION_SCREEN_ON)
            addAction(Intent.ACTION_SCREEN_OFF)
            addAction("android.media.VOLUME_CHANGED_ACTION")
        }
        ContextCompat.registerReceiver(this, buttons, f, ContextCompat.RECEIVER_NOT_EXPORTED)
        receiverOn = true
    }

    private fun onButton() {
        if (SystemClock.elapsedRealtime() - startedAt < 300) return
        stopAdhan(keepNotification = true)
    }

    private fun release() {
        if (receiverOn) {
            try {
                unregisterReceiver(buttons)
            } catch (x: Exception) {
            }
            receiverOn = false
        }
        session?.let {
            it.isActive = false
            it.release()
        }
        session = null
        player?.let {
            try {
                it.stop()
            } catch (x: Exception) {
            }
            it.release()
        }
        player = null
        abandonFocus()
    }

    /// Coupe l'adhan. La notification reste (sans bouton) pour garder
    /// l'heure de la prière, sauf si on l'a balayée.
    private fun stopAdhan(keepNotification: Boolean) {
        val e = entry
        release()
        entry = null
        ServiceCompat.stopForeground(
            this,
            if (keepNotification) ServiceCompat.STOP_FOREGROUND_DETACH
            else ServiceCompat.STOP_FOREGROUND_REMOVE,
        )
        if (keepNotification && e != null) {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.notify(AdhanAlarms.notificationId(e.id), notification(e, playing = false))
        }
        stopSelf()
    }

    override fun onDestroy() {
        release()
        super.onDestroy()
    }

    private fun stopIntent(keep: Boolean, code: Int): PendingIntent = PendingIntent.getService(
        this,
        code,
        Intent(this, AdhanService::class.java).setAction(STOP).putExtra("keep", keep),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    private fun notification(e: AdhanEntry, playing: Boolean) =
        NotificationCompat.Builder(this, AdhanAlarms.silentChannel(this, e.channelName))
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(e.title)
            .setContentText(e.body)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setContentIntent(AdhanAlarms.openApp(this))
            .setAutoCancel(true)
            .setSilent(true)
            .setOngoing(false)
            .setDeleteIntent(if (playing) stopIntent(false, 1) else null)
            .apply { if (playing) addAction(0, e.stopLabel, stopIntent(true, 2)) }
            .setForegroundServiceBehavior(NotificationCompat.FOREGROUND_SERVICE_IMMEDIATE)
            .build()
}
