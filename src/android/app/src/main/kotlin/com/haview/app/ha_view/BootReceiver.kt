package com.haview.app.ha_view

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import androidx.core.content.ContextCompat

/**
 * Starts the watchdog after a reboot (and after an app
 * update replaces the package). The watchdog then brings
 * the app itself up because the heartbeat is stale.
 */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            "android.intent.action.QUICKBOOT_POWERON" -> {
                ContextCompat.startForegroundService(
                    context,
                    Intent(context, WatchdogService::class.java),
                )
            }
        }
    }
}
