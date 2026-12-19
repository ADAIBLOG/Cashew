package com.kashew

import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.util.Log
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private val notificationChannel = "com.kashew/notification_listener"
    private val appIconChannel = "com.kashew/app_icon"
    // Launcher aliases declared in AndroidManifest.xml, keyed by the name used in Dart
    private val iconAliases = mapOf(
        "white" to "IconWhite",
        "black" to "IconBlack",
        "ledger-white" to "IconLedgerWhite",
        "ledger-black" to "IconLedgerBlack",
    )

    private var pendingTransactionPayload: String? = null

    companion object {
        // Lets native components such as TransactionScannerService push messages to Dart
        var binaryMessenger: BinaryMessenger? = null
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Cold start: only record the pending payload; Dart pulls it actively later
        pendingTransactionPayload = intent.getStringExtra("transaction_payload")
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        // Warm start: app already running, push directly to Dart
        val payload = intent.getStringExtra("transaction_payload")
        if (payload != null) {
            pendingTransactionPayload = payload
            pushPayloadToDart(payload)
        }
    }

    private fun pushPayloadToDart(payload: String) {
        val messenger = binaryMessenger ?: return
        MethodChannel(messenger, notificationChannel).invokeMethod("onTransactionPayload", payload)
    }

    private fun aliasComponent(alias: String) = ComponentName(packageName, "$packageName.$alias")

    private fun getCurrentAppIcon(): String {
        for ((name, alias) in iconAliases) {
            val state = packageManager.getComponentEnabledSetting(aliasComponent(alias))
            val enabled = state == PackageManager.COMPONENT_ENABLED_STATE_ENABLED ||
                (state == PackageManager.COMPONENT_ENABLED_STATE_DEFAULT && name == "white")
            if (enabled) return name
        }
        return "white"
    }

    // Enable the chosen launcher alias first, then disable the others, so the app is
    // never left without a launcher icon
    private fun setAppIcon(name: String): Boolean {
        return try {
            packageManager.setComponentEnabledSetting(
                aliasComponent(iconAliases.getValue(name)),
                PackageManager.COMPONENT_ENABLED_STATE_ENABLED,
                PackageManager.DONT_KILL_APP,
            )
            for ((other, alias) in iconAliases) {
                if (other == name) continue
                packageManager.setComponentEnabledSetting(
                    aliasComponent(alias),
                    PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
                    PackageManager.DONT_KILL_APP,
                )
            }
            true
        } catch (e: Exception) {
            Log.e("KashewIcon", "Failed to switch app icon", e)
            false
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        binaryMessenger = flutterEngine.dartExecutor.binaryMessenger
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            appIconChannel,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getAppIcon" -> result.success(getCurrentAppIcon())
                "setAppIcon" -> {
                    val name = call.argument<String>("icon")
                    if (name == null || !iconAliases.containsKey(name)) {
                        result.error("bad_icon", "Unknown icon: $name", null)
                    } else {
                        result.success(setAppIcon(name))
                    }
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            notificationChannel,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                // Old method name kept for compatibility; behavior is now a safe requestRebind,
                // no longer rebinding via "disable -> enable component" (some ROMs lose notification access that way)
                "forceRestartNotificationListener" -> {
                    forceRebindNotificationListener(result)
                }
                "requestNotificationListenerRebind" -> {
                    requestNotificationListenerRebind(result)
                }
                "isNotificationAccessGranted" -> {
                    result.success(isNotificationAccessGranted())
                }
                "getNotificationListenerStatus" -> {
                    result.success(
                        mapOf(
                            "granted" to TransactionScannerService.isAccessGranted(this),
                            "connected" to TransactionScannerService.isConnected(),
                        ),
                    )
                }
                "openNotificationAccessSettings" -> {
                    openNotificationAccessSettings()
                    result.success(true)
                }
                "getPendingTransactionPayload" -> {
                    val payload = pendingTransactionPayload
                    pendingTransactionPayload = null
                    result.success(payload)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun isNotificationAccessGranted(): Boolean {
        return TransactionScannerService.isAccessGranted(this)
    }

    private fun openNotificationAccessSettings() {
        // On API 30+ open this app's "Notification access" detail page directly so the user only flips a switch;
        // some Chinese-vendor ROMs do not implement that page, so fall back to the notification access list.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            try {
                startActivity(
                    Intent(Settings.ACTION_NOTIFICATION_LISTENER_DETAIL_SETTINGS).apply {
                        putExtra(
                            Settings.EXTRA_NOTIFICATION_LISTENER_COMPONENT_NAME,
                            ComponentName(
                                this@MainActivity,
                                TransactionScannerService::class.java,
                            ).flattenToString(),
                        )
                    },
                )
                return
            } catch (e: Exception) {
                Log.w("KashewNotif", "Listener detail settings unavailable, falling back", e)
            }
        }
        try {
            startActivity(Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS))
        } catch (e: Exception) {
            Log.e("KashewNotif", "Failed to open notification access settings", e)
        }
    }

    /**
     * Asks the system to rebind the notification listener service.
     *
     * HyperOS/MIUI aggressive power saving and background cleanup can unbind the listener service without revoking
     * "Notification access", and restarting the app will not rebind it automatically. requestRebind() is the
     * official recovery entry point, and is safer than the old "disable -> enable component" approach (which on some ROMs loses the access too).
     */
    private fun requestNotificationListenerRebind(result: MethodChannel.Result) {
        Thread {
            val success = TransactionScannerService.requestRebindNow(this)
            runOnUiThread { result.success(success) }
        }.start()
    }

    /**
     * When a plain requestRebind did not recover, do a full reconnect: "request unbind -> rebind immediately".
     * Does not alter notification access; unavailable below API 34, returns false so the caller can prompt the user.
     */
    private fun forceRebindNotificationListener(result: MethodChannel.Result) {
        Thread {
            val success = TransactionScannerService.forceRebindNow(this)
            runOnUiThread { result.success(success) }
        }.start()
    }
}
