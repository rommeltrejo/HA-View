package com.haview.app.ha_view

import android.app.admin.DevicePolicyManager
import android.content.Context
import android.content.Intent
import android.hardware.Sensor
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.PowerManager
import android.provider.Settings
import androidx.core.content.ContextCompat
import java.io.File
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/**
 * Kiosk platform duties for Dart (see kiosk_platform.dart):
 * hardware brightness through this window's
 * screenBrightness (per-window, so it never fights the
 * system setting and dies with the app), and the device
 * proximity sensor as a near/far event stream.
 */
class MainActivity : FlutterActivity() {
    private var proximityListener: SensorEventListener? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // The watchdog keeps the app alive across crashes and
        // reboots; starting it here covers the first launch
        // (later launches come from the boot receiver).
        ContextCompat.startForegroundService(
            this,
            Intent(this, WatchdogService::class.java),
        )
        // Lock-task kiosk mode only when this app is the
        // device owner (provisioned kiosks). Off by default:
        // a normal install is never locked in.
        val policy = getSystemService(Context.DEVICE_POLICY_SERVICE)
            as DevicePolicyManager
        if (policy.isDeviceOwnerApp(packageName)) {
            try {
                startLockTask()
            } catch (e: Exception) {
                // Not lock-task permitted; run unlocked.
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        MethodChannel(messenger, "ha_view/kiosk").setMethodCallHandler { call, result ->
            when (call.method) {
                "getBrightness" -> {
                    val value = window.attributes.screenBrightness
                    result.success(if (value < 0f) null else value.toDouble())
                }
                "setBrightness" -> {
                    val level = (call.argument<Double>("level") ?: 1.0)
                        .toFloat().coerceIn(0f, 1f)
                    val attrs = window.attributes
                    attrs.screenBrightness = level
                    window.attributes = attrs
                    result.success(true)
                }
                "restoreBrightness" -> {
                    val attrs = window.attributes
                    attrs.screenBrightness =
                        WindowManager.LayoutParams.BRIGHTNESS_OVERRIDE_NONE
                    window.attributes = attrs
                    result.success(true)
                }
                "proximityAvailable" -> {
                    result.success(proximitySensor() != null)
                }
                "heartbeat" -> {
                    // The watchdog judges by modification time.
                    try {
                        File(filesDir, WatchdogService.HEARTBEAT_FILE)
                            .writeText(System.currentTimeMillis().toString())
                        result.success(true)
                    } catch (e: Exception) {
                        result.success(false)
                    }
                }
                "batteryExempt" -> {
                    val power = getSystemService(Context.POWER_SERVICE)
                        as PowerManager
                    result.success(
                        Build.VERSION.SDK_INT < Build.VERSION_CODES.M ||
                            power.isIgnoringBatteryOptimizations(packageName),
                    )
                }
                "requestBatteryExemption" -> {
                    try {
                        startActivity(
                            Intent(
                                Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
                                Uri.parse("package:$packageName"),
                            ),
                        )
                    } catch (e: Exception) {
                        startActivity(
                            Intent(
                                Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS,
                            ),
                        )
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        EventChannel(messenger, "ha_view/proximity").setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                    val sensor = proximitySensor()
                    if (sensor == null) {
                        events.success(false)
                        return
                    }
                    val listener = object : SensorEventListener {
                        override fun onSensorChanged(event: SensorEvent) {
                            val near = event.values.isNotEmpty() &&
                                event.values[0] < sensor.maximumRange
                            events.success(near)
                        }

                        override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}
                    }
                    proximityListener = listener
                    sensorManager().registerListener(
                        listener,
                        sensor,
                        SensorManager.SENSOR_DELAY_NORMAL,
                    )
                }

                override fun onCancel(arguments: Any?) {
                    proximityListener?.let { sensorManager().unregisterListener(it) }
                    proximityListener = null
                }
            },
        )
    }

    private fun sensorManager(): SensorManager =
        getSystemService(Context.SENSOR_SERVICE) as SensorManager

    private fun proximitySensor(): Sensor? =
        sensorManager().getDefaultSensor(Sensor.TYPE_PROXIMITY)
}
