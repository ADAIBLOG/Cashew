package com.budget.tracker_app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.database.Cursor
import android.database.sqlite.SQLiteDatabase
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.provider.Settings
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import android.util.Log
import org.json.JSONObject
import java.io.File
import java.util.Locale

/**
  * Pure native notification listener service: runs independently of the Flutter engine.
  * After notification access is granted, the system binds and starts this service on its own (it keeps receiving notifications even if the app process is killed).
  * Responsible for: reading templates -> parsing notifications -> natively posting a "tap to add" reminder,
  * tapping it launches MainActivity via an int/extra payload, and Dart opens the add-transaction page.
 */
class TransactionScannerService : NotificationListenerService() {

    companion object {
        private const val TAG = "KashewNativeScanner"
        private const val CHANNEL_ID = "transaction_scan_channel"
        private const val KEEPALIVE_CHANNEL_ID = "listener_keepalive_channel"
        private const val KEEPALIVE_NOTIFICATION_ID = 911
        private const val DB_NAME = "db.sqlite"
        private const val OWN_PACKAGE = "com.budget.tracker_app"
        private const val PAYLOAD_EXTRA = "transaction_payload"
        private const val DEDUP_WINDOW_MS = 10 * 60 * 1000L
        private val recentMatches = LinkedHashMap<String, Long>()

        /**
         * Whether the system has actually bound the listener service.
         *
         * Do not rely only on enabled_notification_listeners: power saving/background cleanup on Chinese-vendor ROMs can unbind the service
         * (even force-stop the process) while "Notification access" is still on, so all permission checks pass but the feature is dead.
         * This flag is maintained in onListenerConnected/onListenerDisconnected; it resets to zero when the process is killed,
         * so "process alive but flag false" is equivalent to "service not bound".
         */
        @Volatile
        private var listenerConnected = false

        private var rebindHandler: Handler? = null
        private var rebindAttempt = 0
        private var lastRebindRequestAt = 0L
        private var lastForceRebindAt = 0L

        // Retry interval after unbinding. The system throttles overly frequent rebind requests, so it grows with each attempt.
        private val REBIND_DELAYS_MS = longArrayOf(2_000L, 10_000L, 30_000L, 90_000L)
        private const val MIN_REBIND_INTERVAL_MS = 3_000L
        private const val MIN_FORCE_REBIND_INTERVAL_MS = 30_000L

        fun isConnected(): Boolean = listenerConnected

        fun isAccessGranted(context: Context): Boolean {
            return try {
                // Settings.Secure.ENABLED_NOTIFICATION_LISTENERS is a @hide constant that cannot compile against the public SDK; use a string literal
                val flat = Settings.Secure.getString(
                    context.contentResolver,
                    "enabled_notification_listeners",
                ) ?: return false
                if (flat.isEmpty()) return false
                // Record formats differ across ROMs (full class name / short class name / package name only);
                // the app has only one listener service component, so matching by package name suffices and avoids false negatives that stop the switch from saving
                val packageName = context.packageName
                flat.split(":").any {
                    it == packageName || it.startsWith("$packageName/")
                }
            } catch (e: Exception) {
                false
            }
        }

        /**
         * Asks the system to rebind the notification listener service (API 24+).
         *
         * NotificationListenerService.requestRebind() is the recovery method the system docs specify after unbinding, and is also
         * the only method allowed after onListenerDisconnected(). It only triggers rebinding and does not alter
         * "Notification access", so unlike setComponentEnabledSetting() it does not lose the permission on some ROMs.
         */
        fun requestRebindNow(context: Context): Boolean {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.N) return false
            val now = SystemClock.elapsedRealtime()
            if (now - lastRebindRequestAt < MIN_REBIND_INTERVAL_MS) return false
            lastRebindRequestAt = now
            return try {
                NotificationListenerService.requestRebind(
                    ComponentName(context, TransactionScannerService::class.java),
                )
                Log.i(TAG, "Requested system to rebind notification listener")
                true
            } catch (t: Throwable) {
                Log.e(TAG, "requestRebind failed", t)
                false
            }
        }

        private fun cancelRebindAttempts() {
            rebindHandler?.removeCallbacksAndMessages(null)
            rebindAttempt = 0
        }

        /**
         * A more thorough recovery than requestRebind: first ask the system to unbind this app's service, then request a rebind immediately.
         * This is equivalent to running the "unbind / rebind" flow inside NMS (close to the user manually toggling notification access off and on),
         * but does not alter the notification access itself, so there is no case of "permission reset while the in-app switch is still on".
         *
         * Called as a last resort only when a plain requestRebind did not actually bring the service back.
         * requestUnbind(ComponentName) is a static method that only exists since API 34.
         */
        fun forceRebindNow(context: Context): Boolean {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.UPSIDE_DOWN_CAKE) return false
            val now = SystemClock.elapsedRealtime()
            if (now - lastForceRebindAt < MIN_FORCE_REBIND_INTERVAL_MS) return false
            lastForceRebindAt = now
            lastRebindRequestAt = now
            val component = ComponentName(context, TransactionScannerService::class.java)
            return try {
                NotificationListenerService.requestUnbind(component)
                Thread.sleep(500)
                NotificationListenerService.requestRebind(component)
                Log.i(TAG, "Performed unbind/rebind cycle")
                true
            } catch (t: Throwable) {
                Log.e(TAG, "Unbind/rebind cycle failed", t)
                false
            }
        }

        /**
         * After the system unbinds the service, retry requestRebind with backoff intervals.
         * Retry only while "the permission is still granted"; do not rebind repeatedly when the user revoked it deliberately.
         */
        private fun scheduleRebind(context: Context) {
            if (!isAccessGranted(context)) return
            val handler = rebindHandler
                ?: Handler(Looper.getMainLooper()).also { rebindHandler = it }
            handler.removeCallbacksAndMessages(null)
            rebindAttempt = 0
            val appContext = context.applicationContext
            val retry = object : Runnable {
                override fun run() {
                    if (listenerConnected) return
                    if (!isAccessGranted(appContext)) return
                    requestRebindNow(appContext)
                    rebindAttempt += 1
                    if (rebindAttempt < REBIND_DELAYS_MS.size) {
                        handler.postDelayed(this, REBIND_DELAYS_MS[rebindAttempt])
                    }
                }
            }
            handler.postDelayed(retry, REBIND_DELAYS_MS[0])
        }
    }

    override fun onListenerConnected() {
        super.onListenerConnected()
        listenerConnected = true
        cancelRebindAttempts()
        Log.i(TAG, "Notification listener connected")
        // Stay resident as a foreground service: prevents power-saving on Chinese-vendor ROMs from freezing/killing the listener,
        // otherwise in the background "the first notification works, then it lags, and finally nothing is recognized"
        startKeepAliveForeground()
    }

    override fun onListenerDisconnected() {
        super.onListenerDisconnected()
        listenerConnected = false
        Log.w(TAG, "Notification listener disconnected; scheduling rebind")
        try {
            stopForegroundCompat()
        } catch (e: Exception) {
            Log.e(TAG, "stopForeground error", e)
        }
        // If permission is still granted but the system unbound the service (power saving/background cleanup/force stop), pull it back proactively
        scheduleRebind(applicationContext)
    }

    override fun onDestroy() {
        listenerConnected = false
        // Do not cancel rebind retries here: the system usually destroys the service right after unbinding,
        // and if cancelled nobody will bring the service back. The Handler only holds applicationContext, so the Service does not leak.
        super.onDestroy()
    }

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        if (sbn == null) return
        // Filter out this app's own notifications to avoid listening loops
        if (sbn.packageName == OWN_PACKAGE) return
        // After the listener rebinds, the system may replay active notifications in the shade;
        // skip old notifications posted more than 60 seconds ago to avoid a flood of prompts on recovery
        val postedAt = sbn.notification?.`when` ?: 0L
        if (postedAt > 0 && System.currentTimeMillis() - postedAt > 60_000L) return
        Thread { handleNotification(applicationContext, sbn) }.start()
    }

    private fun startKeepAliveForeground() {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                // Users who installed an older version may already have an IMPORTANCE_MIN channel; Android does not allow changing an existing channel's importance directly,
                // so delete the old channel and recreate it with IMPORTANCE_NONE, otherwise the persistent notification stays visible after upgrade
                val existingChannel = nm.getNotificationChannel(KEEPALIVE_CHANNEL_ID)
                if (existingChannel != null && existingChannel.importance != NotificationManager.IMPORTANCE_NONE) {
                    nm.deleteNotificationChannel(KEEPALIVE_CHANNEL_ID)
                }
                // IMPORTANCE_NONE: the persistent notification is fully invisible (no status bar icon, not in the shade),
                // while the foreground service keep-alive effect is unchanged. Detection prompts use a separate high-priority channel and are unaffected.
                val channel = NotificationChannel(
                    KEEPALIVE_CHANNEL_ID,
                    getString(R.string.scanner_channel_name),
                    NotificationManager.IMPORTANCE_NONE,
                ).apply {
                    description = getString(R.string.scanner_channel_description)
                    setShowBadge(false)
                }
                nm.createNotificationChannel(channel)
            }
            val contentIntent = PendingIntent.getActivity(
                this,
                0,
                Intent(this, MainActivity::class.java),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Notification.Builder(this, KEEPALIVE_CHANNEL_ID)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(this)
            }
            builder.setSmallIcon(R.drawable.notification_icon_android2)
                .setContentTitle("Kashew")
                .setContentText(getString(R.string.scanner_running))
                .setContentIntent(contentIntent)
                .setOngoing(true)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                startForeground(
                    KEEPALIVE_NOTIFICATION_ID,
                    builder.build(),
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE,
                )
            } else {
                startForeground(KEEPALIVE_NOTIFICATION_ID, builder.build())
            }
        } catch (e: Exception) {
            Log.e(TAG, "startKeepAliveForeground error", e)
        }
    }

    private fun stopForegroundCompat() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
    }

    private fun handleNotification(context: Context, sbn: StatusBarNotification) {
        try {
            val message = buildMessage(sbn)
            val templates = loadTemplates(context)
            for (template in templates) {
                if (template.ignore) continue
                if (!message.contains(template.contains)) continue

                val amount = getAmount(message, template.amountBefore, template.amountAfter)
                if (amount == null) break

                // Auto mode needs no title; other modes extract the title using before/after anchor strings
                val title = if (template.amountBefore == "auto" && template.amountAfter == "auto") {
                    null
                } else {
                    getTitle(message, template.titleBefore, template.titleAfter)
                }

                val key = "${template.pk}_${amount}_${message.hashCode()}"
                if (isDuplicate(key)) return
                markCaptured(key)

                showPromptNotification(context, template.pk, amount, title)
                break
            }
        } catch (e: Exception) {
            Log.e(TAG, "handleNotification error", e)
        }
    }

    private fun buildMessage(sbn: StatusBarNotification): String {
        val extras = sbn.notification?.extras
        val title = extras?.getCharSequence(Notification.EXTRA_TITLE)?.toString() ?: ""
        val content = extras?.getCharSequence(Notification.EXTRA_TEXT)?.toString() ?: ""
        return "Package name: ${sbn.packageName}\n" +
            "Notification removed: false\n" +
            "\n----\n\n" +
            "Notification Title: $title\n\n" +
            "Notification Content: $content"
    }

    private fun loadTemplates(context: Context): List<Template> {
        val dbDir = context.getDir("flutter", Context.MODE_PRIVATE)
        val dbFile = File(dbDir, DB_NAME)
        if (!dbFile.exists()) return emptyList()

        val list = ArrayList<Template>()
        var db: SQLiteDatabase? = null
        var cursor: Cursor? = null
        try {
            db = SQLiteDatabase.openDatabase(dbFile.absolutePath, null, SQLiteDatabase.OPEN_READONLY)
            cursor = db.rawQuery(
                "SELECT scanner_template_pk, contains, title_transaction_before, " +
                    "title_transaction_after, amount_transaction_before, amount_transaction_after, " +
                    "`ignore` FROM scanner_templates",
                null,
            )
            val idxPk = cursor.getColumnIndex("scanner_template_pk")
            val idxContains = cursor.getColumnIndex("contains")
            val idxTitleBefore = cursor.getColumnIndex("title_transaction_before")
            val idxTitleAfter = cursor.getColumnIndex("title_transaction_after")
            val idxAmountBefore = cursor.getColumnIndex("amount_transaction_before")
            val idxAmountAfter = cursor.getColumnIndex("amount_transaction_after")
            val idxIgnore = cursor.getColumnIndex("ignore")
            while (cursor.moveToNext()) {
                val pk = cursor.getString(idxPk) ?: continue
                val contains = cursor.getString(idxContains) ?: continue
                list.add(
                    Template(
                        pk = pk,
                        contains = contains,
                        titleBefore = cursor.getString(idxTitleBefore) ?: "",
                        titleAfter = cursor.getString(idxTitleAfter) ?: "",
                        amountBefore = cursor.getString(idxAmountBefore) ?: "",
                        amountAfter = cursor.getString(idxAmountAfter) ?: "",
                        ignore = cursor.getInt(idxIgnore) == 1,
                    ),
                )
            }
        } catch (e: Exception) {
            Log.e(TAG, "loadTemplates error", e)
        } finally {
            cursor?.close()
            db?.close()
        }
        return list
    }

    private fun getAmount(message: String, before: String, after: String): Double? {
        return try {
            if (before == "auto" && after == "auto") {
                var amount: Double? = null
                amount = parseAmount(Regex("[¥\$€£]\\s*([\\d,]+\\.?\\d*)").find(message)?.groupValues?.getOrNull(1))
                if (amount == null) {
                    amount = parseAmount(Regex("[¥\$€£]([\\d,]+\\.?\\d*)").find(message)?.groupValues?.getOrNull(1))
                }
                if (amount == null) {
                    amount = parseAmount(Regex("([\\d,]+\\.?\\d*)\\s*[¥\$€£元角分]").find(message)?.groupValues?.getOrNull(1))
                }
                amount
            } else {
                val start = message.indexOf(before) + before.length
                if (start < before.length) return null
                val end = message.indexOf(after, start)
                val amountString = message.substring(start, end)
                val clean = amountString
                    .replace(Regex("[\\s]"), "")
                    .replace(Regex("[¥\$€£]"), "")
                    .replace(",", "")
                clean.toDoubleOrNull()
            }
        } catch (e: Exception) {
            null
        }
    }

    private fun parseAmount(raw: String?): Double? {
        if (raw == null) return null
        return raw.replace(",", "").toDoubleOrNull()
    }

    private fun getTitle(message: String, before: String, after: String): String? {
        return try {
            val start = message.indexOf(before) + before.length
            val end = message.indexOf(after, start)
            var title = message.substring(start, end)
            title = title.replace("\n", "")
            title = title.lowercase()
            if (title.isNotEmpty()) {
                title = title.substring(0, 1).uppercase() + title.substring(1)
            }
            title
        } catch (e: Exception) {
            null
        }
    }

    private fun isDuplicate(key: String): Boolean {
        prune()
        return recentMatches.containsKey(key)
    }

    private fun markCaptured(key: String) {
        prune()
        recentMatches[key] = System.currentTimeMillis()
    }

    private fun prune() {
        val now = System.currentTimeMillis()
        val it = recentMatches.entries.iterator()
        while (it.hasNext()) {
            if (now - it.next().value > DEDUP_WINDOW_MS) it.remove()
        }
    }

    private fun showPromptNotification(context: Context, templatePk: String, amount: Double, title: String?) {
        val payload = JSONObject().apply {
            put("type", "addTransaction")
            put("amount", amount.toString())
            put("templatePk", templatePk)
            if (title != null) put("title", title)
        }
        val payloadJson = payload.toString()

        createChannel(context)

        val intent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
            putExtra(PAYLOAD_EXTRA, payloadJson)
        }
        val pendingIntent = PendingIntent.getActivity(
            context,
            System.currentTimeMillis().toInt(),
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }
        val amountString = String.format(Locale.US, "%.2f", amount)
        builder.setSmallIcon(R.drawable.notification_icon_android2)
            .setContentTitle(context.getString(R.string.scanner_detected_title))
            .setContentText(context.getString(R.string.scanner_detected_text, amountString))
            .setContentIntent(pendingIntent)
            .setAutoCancel(true)

        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            @Suppress("DEPRECATION")
            builder.setPriority(Notification.PRIORITY_HIGH)
        }

        val notificationId = System.currentTimeMillis().toInt()
        nm.notify(notificationId, builder.build())
    }

    private fun createChannel(context: Context) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val channel = NotificationChannel(
                CHANNEL_ID,
                "transaction_scan_channel",
                NotificationManager.IMPORTANCE_HIGH,
            )
            channel.description = context.getString(R.string.scanner_scan_channel_description)
            nm.createNotificationChannel(channel)
        }
    }
}

data class Template(
    val pk: String,
    val contains: String,
    val titleBefore: String,
    val titleAfter: String,
    val amountBefore: String,
    val amountAfter: String,
    val ignore: Boolean,
)
