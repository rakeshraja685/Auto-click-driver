package com.autoclicker.driver

import android.Manifest
import android.app.NotificationManager
import android.content.ActivityNotFoundException
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    companion object {
        private const val METHOD_CHANNEL = "com.autoclicker.driver/service"
        private const val EVENT_CHANNEL = "com.autoclicker.driver/events"
        private const val NOTIFICATION_PERMISSION_REQUEST = 2001
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        AutoAcceptConfig.load(applicationContext)

        val messenger = flutterEngine.dartExecutor.binaryMessenger

        MethodChannel(messenger, METHOD_CHANNEL).setMethodCallHandler { call, result ->
            handleMethodCall(call, result)
        }

        EventChannel(messenger, EVENT_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    AutoAcceptEventBus.setEventSink(events)
                    emitState()
                }

                override fun onCancel(arguments: Any?) {
                    AutoAcceptEventBus.setEventSink(null)
                }
            }
        )
    }

    override fun onDestroy() {
        AutoAcceptEventBus.setEventSink(null)
        super.onDestroy()
    }

    // ------------------------------------------------------------------
    // MethodChannel
    // ------------------------------------------------------------------

    private fun handleMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "checkPermissions" -> result.success(checkPermissions())

            "requestNotifications" -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                    !getPreferences(Context.MODE_PRIVATE).getBoolean("notificationRequested", false)) {
                    getPreferences(Context.MODE_PRIVATE).edit().putBoolean("notificationRequested", true).apply()
                    requestNotificationPermissionIfNeeded()
                } else {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        startActivity(Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                            .putExtra(Settings.EXTRA_APP_PACKAGE, packageName))
                    } else {
                        startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                            Uri.parse("package:$packageName")))
                    }
                }
                result.success(null)
            }

            "openAccessibilitySettings" -> {
                openAccessibilitySettings()
                result.success(null)
            }

            "openOverlaySettings" -> {
                openOverlaySettings()
                result.success(null)
            }

            "openAppSettings" -> {
                openAppSettings()
                result.success(null)
            }

            "requestIgnoreBatteryOptimizations" -> {
                requestIgnoreBatteryOptimizations()
                result.success(null)
            }

            "saveConfig" -> {
                saveConfig(call.arguments as? Map<*, *>)
                emitState()
                result.success(null)
            }

            "getConfig" -> result.success(currentConfig())

            "setMasterActive" -> {
                val active = call.arguments as? Boolean ?: false
                setMasterActive(active)
                result.success(null)
            }

            "getInstalledDriverPackages" -> {
                result.success(getInstalledDriverPackages())
            }

            "simulatePopup" -> {
                val args = call.arguments as? Map<*, *>
                val packageName = args?.get("package") as? String
                val texts = (args?.get("texts") as? List<*>)
                    ?.mapNotNull { it?.toString() }
                    ?: emptyList()
                AutoAcceptConfig.load(applicationContext)
                result.success(PopupSimulator.evaluate(packageName, texts))
            }

            else -> result.notImplemented()
        }
    }

    // ------------------------------------------------------------------
    // Permissions
    // ------------------------------------------------------------------

    private fun checkPermissions(): Map<String, Boolean> = mapOf(
        "accessibility" to isAccessibilityServiceEnabled(),
        "overlay" to Settings.canDrawOverlays(this),
        "batteryOptimized" to isIgnoringBatteryOptimizations(),
        "notifications" to (getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).areNotificationsEnabled()
    )

    private fun isAccessibilityServiceEnabled(): Boolean {
        if (AutoAcceptAccessibilityService.instance != null) return true

        val enabledServices = try {
            Settings.Secure.getString(
                contentResolver,
                Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES
            )
        } catch (_: Exception) {
            null
        } ?: return false

        val component = ComponentName(this, AutoAcceptAccessibilityService::class.java)
        val flat = component.flattenToString()
        val short = component.flattenToShortString()
        return enabledServices.split(':').any { entry ->
            entry.equals(flat, ignoreCase = true) || entry.equals(short, ignoreCase = true)
        }
    }

    private fun isIgnoringBatteryOptimizations(): Boolean {
        val powerManager = getSystemService(Context.POWER_SERVICE) as? PowerManager
            ?: return false
        return try {
            powerManager.isIgnoringBatteryOptimizations(packageName)
        } catch (_: Exception) {
            false
        }
    }

    private fun openAccessibilitySettings() {
        try {
            startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS))
        } catch (_: ActivityNotFoundException) {
            startActivity(Intent(Settings.ACTION_SETTINGS))
        }
    }

    private fun openOverlaySettings() {
        try {
            startActivity(
                Intent(
                    Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                    Uri.parse("package:$packageName")
                )
            )
        } catch (_: ActivityNotFoundException) {
            startActivity(
                Intent(
                    Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                    Uri.parse("package:$packageName")
                )
            )
        }
    }

    private fun openAppSettings() {
        startActivity(
            Intent(
                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                Uri.parse("package:$packageName")
            )
        )
    }

    private fun requestIgnoreBatteryOptimizations() {
        if (isIgnoringBatteryOptimizations()) return
        try {
            startActivity(
                Intent(
                    Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
                    Uri.parse("package:$packageName")
                )
            )
        } catch (_: ActivityNotFoundException) {
            startActivity(Intent(Settings.ACTION_BATTERY_SAVER_SETTINGS))
        }
    }

    private fun getInstalledDriverPackages(): List<String> {
        val known = listOf(
            "com.ubercab.driver",
            "com.olacabs.oladriver",
            "com.rapido.rider",
            "com.theporter.android.driverapp",
            "in.swiggy.deliveryapp",
            "com.application.zomato.delivery",
            "com.zepto.rider",
            "app.blinkit.onboarding",
            "in.shadowfax.gandalf",
            "global.dostavista.courier",
            "runner.dunzo.com.dunzo_runner",
            "com.bigbasket.dapp.activity"
        )
        val pm = packageManager
        return known.filter { pkg ->
            try {
                pm.getPackageInfo(pkg, 0)
                true
            } catch (_: Exception) {
                false
            }
        }
    }

    private fun requestNotificationPermissionIfNeeded() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return
        val granted = checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED
        if (!granted) {
            requestPermissions(
                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                NOTIFICATION_PERMISSION_REQUEST
            )
        }
    }

    // ------------------------------------------------------------------
    // Configuration
    // ------------------------------------------------------------------

    private fun saveConfig(args: Map<*, *>?) {
        if (args == null) return
        val packages = (args["packages"] as? List<*>)?.mapNotNull { it?.toString() }
            ?: emptyList()
        val keywords = (args["keywords"] as? List<*>)?.mapNotNull { it?.toString() }
            ?: AutoAcceptConfig.DEFAULT_KEYWORDS
        val viewIds = (args["viewIds"] as? List<*>)?.mapNotNull { it?.toString() }
            ?: emptyList()
        val requireOrderContext = args["requireOrderContext"] as? Boolean ?: true
        val minDelayMs = (args["minDelayMs"] as? Number)?.toLong() ?: 0L
        val maxDelayMs = (args["maxDelayMs"] as? Number)?.toLong() ?: 0L
        val minFare = (args["minFare"] as? Number)?.toDouble() ?: 0.0

        AutoAcceptConfig.save(
            applicationContext,
            packages,
            keywords,
            viewIds,
            requireOrderContext,
            minDelayMs,
            maxDelayMs,
            minFare
        )
    }

    private fun currentConfig(): Map<String, Any> = mapOf(
        "packages" to AutoAcceptConfig.allowedPackages.toList(),
        "keywords" to AutoAcceptConfig.targetKeywords,
        "viewIds" to AutoAcceptConfig.targetViewIds,
        "requireOrderContext" to AutoAcceptConfig.requireOrderContext,
        "minDelayMs" to AutoAcceptConfig.minDelayMs,
        "maxDelayMs" to AutoAcceptConfig.maxDelayMs,
        "minFare" to AutoAcceptConfig.minFare,
        "active" to AutoAcceptConfig.isServiceActive,
        "count" to AutoAcceptConfig.acceptedCount,
        "configured" to AutoAcceptConfig.isConfigured
    )

    private fun setMasterActive(active: Boolean) {
        AutoAcceptConfig.setActive(applicationContext, active)
        if (active) {
            if (Settings.canDrawOverlays(this)) {
                startOverlayService()
            }
        } else {
            stopOverlayService()
        }
        emitState()
    }

    private fun startOverlayService() {
        val intent = Intent(this, FloatingOverlayService::class.java)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            startForegroundService(intent)
        } else {
            startService(intent)
        }
    }

    private fun stopOverlayService() {
        try {
            stopService(Intent(this, FloatingOverlayService::class.java))
        } catch (_: Exception) {
        }
    }

    // ------------------------------------------------------------------
    // Events to Flutter
    // ------------------------------------------------------------------

    private fun emitState() {
        AutoAcceptEventBus.emit(
            mapOf(
                "type" to "status",
                "active" to AutoAcceptConfig.isServiceActive,
                "count" to AutoAcceptConfig.acceptedCount,
                "packages" to AutoAcceptConfig.allowedPackages.toList(),
                "keywords" to AutoAcceptConfig.targetKeywords,
                "viewIds" to AutoAcceptConfig.targetViewIds,
                "requireOrderContext" to AutoAcceptConfig.requireOrderContext,
                "minDelayMs" to AutoAcceptConfig.minDelayMs,
                "maxDelayMs" to AutoAcceptConfig.maxDelayMs,
                "minFare" to AutoAcceptConfig.minFare
            )
        )
    }
}
