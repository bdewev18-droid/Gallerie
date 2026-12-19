package com.dewevre.gallerie

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import androidx.core.app.NotificationCompat

class UploadForegroundService : Service() {
    companion object {
        const val CHANNEL_ID = "gallerie_upload_channel"
        const val DONE_CHANNEL_ID = "gallerie_upload_done_channel"
        const val NOTIF_ID = 4201
        const val DONE_NOTIF_ID = 4202
        const val DUPLICATE_NOTIF_ID = 4203

        const val ACTION_START = "com.dewevre.gallerie.UPLOAD_START"
        const val ACTION_UPDATE = "com.dewevre.gallerie.UPLOAD_UPDATE"
        const val ACTION_STOP = "com.dewevre.gallerie.UPLOAD_STOP"

        const val EXTRA_TOTAL = "total"
        const val EXTRA_DONE = "done"
        const val EXTRA_FAILED = "failed"
        const val EXTRA_CURRENT_FILE = "currentFile"
        const val EXTRA_SUMMARY = "summary"
    }

    private var wakeLock: PowerManager.WakeLock? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        ensureChannels()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_START -> {
                acquireWakeLock()
                val total = intent.getIntExtra(EXTRA_TOTAL, 0)
                val done = intent.getIntExtra(EXTRA_DONE, 0)
                val failed = intent.getIntExtra(EXTRA_FAILED, 0)
                val currentFile = intent.getStringExtra(EXTRA_CURRENT_FILE) ?: ""
                val notification = buildProgressNotification(total, done, failed, currentFile)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    startForeground(
                        NOTIF_ID,
                        notification,
                        ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC
                    )
                } else {
                    startForeground(NOTIF_ID, notification)
                }
            }
            ACTION_UPDATE -> {
                val total = intent.getIntExtra(EXTRA_TOTAL, 0)
                val done = intent.getIntExtra(EXTRA_DONE, 0)
                val failed = intent.getIntExtra(EXTRA_FAILED, 0)
                val currentFile = intent.getStringExtra(EXTRA_CURRENT_FILE) ?: ""
                val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                nm.notify(NOTIF_ID, buildProgressNotification(total, done, failed, currentFile))
            }
            ACTION_STOP -> {
                val summary = intent.getStringExtra(EXTRA_SUMMARY)
                releaseWakeLock()
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                    stopForeground(STOP_FOREGROUND_REMOVE)
                } else {
                    @Suppress("DEPRECATION")
                    stopForeground(true)
                }
                if (!summary.isNullOrBlank()) {
                    showDoneNotification(summary)
                }
                stopSelf()
            }
        }
        return START_NOT_STICKY
    }

    override fun onDestroy() {
        releaseWakeLock()
        super.onDestroy()
    }

    private fun acquireWakeLock() {
        try {
            if (wakeLock == null) {
                val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
                wakeLock = pm.newWakeLock(
                    PowerManager.PARTIAL_WAKE_LOCK,
                    "gallerie:upload_wakelock"
                ).apply {
                    setReferenceCounted(false)
                }
            }
            if (wakeLock?.isHeld == false) {
                // Max 90 minutes safety timeout
                wakeLock?.acquire(90 * 60 * 1000L)
            }
        } catch (_: Exception) {
        }
    }

    private fun releaseWakeLock() {
        try {
            if (wakeLock?.isHeld == true) {
                wakeLock?.release()
            }
        } catch (_: Exception) {
        }
    }

    private fun ensureChannels() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val progressChannel = NotificationChannel(
                CHANNEL_ID,
                "Envoi de photos en arrière-plan",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Affiche la progression de l'envoi vers Google Drive"
                setShowBadge(false)
            }
            val doneChannel = NotificationChannel(
                DONE_CHANNEL_ID,
                "Envoi terminé",
                NotificationManager.IMPORTANCE_DEFAULT
            ).apply {
                description = "Notification quand un lot de photos est terminé"
            }
            nm.createNotificationChannel(progressChannel)
            nm.createNotificationChannel(doneChannel)
        }
    }

    private fun launchPendingIntent(): PendingIntent {
        val openIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val piFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        return PendingIntent.getActivity(this, 0, openIntent, piFlags)
    }

    private fun buildProgressNotification(
        total: Int,
        done: Int,
        failed: Int,
        currentFile: String
    ): Notification {
        val percent = if (total > 0) ((done * 100) / total).coerceIn(0, 100) else 0
        val title = if (total > 0) {
            "Envoi vers Drive : $done / $total ($percent%)"
        } else {
            "Préparation de l'envoi vers Drive…"
        }
        val text = buildString {
            if (currentFile.isNotBlank()) {
                append(currentFile)
            } else {
                append("Transfert en cours en tâche de fond")
            }
            if (failed > 0) {
                append(" • $failed échec(s)")
            }
        }
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(text)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setSilent(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setProgress(total.coerceAtLeast(1), done.coerceIn(0, total.coerceAtLeast(1)), total <= 0)
            .setContentIntent(launchPendingIntent())
            .build()
    }

    private fun showDoneNotification(summary: String) {
        try {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val notif = NotificationCompat.Builder(this, DONE_CHANNEL_ID)
                .setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle("Dewevre Familly — Envoi terminé")
                .setContentText(summary)
                .setAutoCancel(true)
                .setPriority(NotificationCompat.PRIORITY_DEFAULT)
                .setContentIntent(launchPendingIntent())
                .build()
            nm.notify(DONE_NOTIF_ID, notif)
        } catch (_: Exception) {
        }
    }
}
