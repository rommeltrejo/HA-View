package com.haview.app.ha_view

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import androidx.core.app.NotificationCompat
import java.io.File

/**
 * Keeps HA View running: a foreground service that watches
 * the heartbeat file the app refreshes every few seconds
 * (see heartbeat.dart). A heartbeat older than 30 seconds
 * — or no heartbeat at all, as after a reboot — relaunches
 * the app. Launches are throttled so a crash loop cannot
 * spin.
 */
class WatchdogService : Service() {
    private val handler = Handler(Looper.getMainLooper())
    private var lastLaunchAt = 0L

    private val check = object : Runnable {
        override fun run() {
            val heartbeat = File(filesDir, HEARTBEAT_FILE)
            val ageMs = if (heartbeat.exists()) {
                System.currentTimeMillis() - heartbeat.lastModified()
            } else {
                Long.MAX_VALUE
            }
            val now = System.currentTimeMillis()
            if (ageMs > STALE_MS && now - lastLaunchAt > LAUNCH_THROTTLE_MS) {
                lastLaunchAt = now
                val intent = Intent(this@WatchdogService, MainActivity::class.java).apply {
                    addFlags(
                        Intent.FLAG_ACTIVITY_NEW_TASK or
                            Intent.FLAG_ACTIVITY_CLEAR_TOP or
                            Intent.FLAG_ACTIVITY_SINGLE_TOP,
                    )
                }
                startActivity(intent)
            }
            handler.postDelayed(this, CHECK_MS)
        }
    }

    override fun onCreate() {
        super.onCreate()
        startForeground(NOTIFICATION_ID, buildNotification())
        handler.post(check)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        return START_STICKY
    }

    override fun onDestroy() {
        handler.removeCallbacks(check)
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private fun buildNotification(): Notification {
        val channelId = "ha_view_watchdog"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = getSystemService(NotificationManager::class.java)
            manager.createNotificationChannel(
                NotificationChannel(
                    channelId,
                    "HA View watchdog",
                    NotificationManager.IMPORTANCE_LOW,
                ),
            )
        }
        val openIntent = PendingIntent.getActivity(
            this,
            0,
            Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_IMMUTABLE,
        )
        // NotificationCompat: the platform Builder(Context,
        // channelId) constructor needs API 26+, above minSdk.
        return NotificationCompat.Builder(this, channelId)
            .setContentTitle("HA View")
            .setContentText("Keeping HA View running")
            .setSmallIcon(android.R.drawable.ic_dialog_info)
            .setContentIntent(openIntent)
            .setOngoing(true)
            .build()
    }

    companion object {
        const val HEARTBEAT_FILE = "heartbeat.txt"
        private const val NOTIFICATION_ID = 1
        private const val CHECK_MS = 5_000L
        private const val STALE_MS = 30_000L
        private const val LAUNCH_THROTTLE_MS = 15_000L
    }
}
