package com.itshuaan.wol

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.appwidget.AppWidgetManager
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.IBinder
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel

/** Runs a validated widget request through the app's existing Dart WoL service. */
class DeviceWakeWidgetWakeService : Service() {
    private data class WakeTask(
        val appWidgetId: Int,
        val deviceId: String,
        val token: String,
        val engine: FlutterEngine,
        var completed: Boolean = false,
        var timeout: Runnable? = null,
    )

    private val tasks = mutableMapOf<Int, WakeTask>()
    private val timeoutHandler = Handler(Looper.getMainLooper())

    override fun onCreate() {
        super.onCreate()
        createNotificationChannel()
        startForeground(FOREGROUND_NOTIFICATION_ID, foregroundNotification("Starting wake request…"))
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action != DeviceWakeWidgetProvider.ACTION_WAKE_DEVICE) {
            stopIfIdle(startId)
            return START_NOT_STICKY
        }

        val appWidgetId = intent.getIntExtra(
            DeviceWakeWidgetProvider.EXTRA_APP_WIDGET_ID,
            AppWidgetManager.INVALID_APPWIDGET_ID,
        )
        val deviceId = intent.getStringExtra(DeviceWakeWidgetProvider.EXTRA_DEVICE_ID)
        val token = intent.getStringExtra(DeviceWakeWidgetProvider.EXTRA_WAKE_TOKEN)
        if (!DeviceWakeWidgetProvider.isValidWakeRequest(this, appWidgetId, deviceId, token) ||
            deviceId == null || token == null
        ) {
            stopIfIdle(startId)
            return START_NOT_STICKY
        }
        if (!DeviceWakeWidgetProvider.beginWake(this, appWidgetId, deviceId, token)) {
            stopIfIdle(startId)
            return START_NOT_STICKY
        }

        DeviceWakeWidgetProvider.updateWidget(this, AppWidgetManager.getInstance(this), appWidgetId)
        try {
            startDartWake(
                appWidgetId,
                deviceId,
                token,
                DeviceWakeWidgetProvider.shouldUseFullMode(this, appWidgetId),
            )
        } catch (error: Exception) {
            finishTask(appWidgetId, deviceId, token, false, error.message ?: "Could not start WoL")
            stopIfIdle(startId)
        }
        return START_NOT_STICKY
    }

    private fun startDartWake(appWidgetId: Int, deviceId: String, token: String, fullMode: Boolean) {
        val loader = FlutterInjector.instance().flutterLoader()
        loader.startInitialization(applicationContext)
        loader.ensureInitializationComplete(applicationContext, null)

        val engine = FlutterEngine(applicationContext)
        val task = WakeTask(appWidgetId, deviceId, token, engine)
        tasks[appWidgetId] = task
        task.timeout = Runnable {
            if (!task.completed) {
                finishTask(appWidgetId, deviceId, token, false, "Wake request timed out")
            }
        }.also { timeoutHandler.postDelayed(it, WAKE_TIMEOUT_MS) }

        MethodChannel(engine.dartExecutor.binaryMessenger, STORAGE_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getFilesDir" -> result.success(filesDir.absolutePath)
                    "refreshDeviceWidgets" -> {
                        DeviceWakeWidgetProvider.updateAll(applicationContext)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }

        val wakeChannel = MethodChannel(engine.dartExecutor.binaryMessenger, WAKE_CHANNEL)
        wakeChannel.setMethodCallHandler { call, result ->
            if (call.method != "engineReady") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            result.success(null)
            wakeChannel.invokeMethod(
                "wakeDevice",
                mapOf("deviceId" to deviceId, "fullMode" to fullMode),
                object : MethodChannel.Result {
                    override fun success(value: Any?) {
                        val response = value as? Map<*, *>
                        val succeeded = response?.get("success") == true
                        val message = response?.get("message")?.toString()
                            ?: if (succeeded) "Wake packet sent" else "Wake request failed"
                        finishTask(appWidgetId, deviceId, token, succeeded, message)
                    }

                    override fun error(code: String, message: String?, details: Any?) {
                        finishTask(
                            appWidgetId,
                            deviceId,
                            token,
                            false,
                            message ?: "Wake request failed ($code)",
                        )
                    }

                    override fun notImplemented() {
                        finishTask(appWidgetId, deviceId, token, false, "Wake service unavailable")
                    }
                },
            )
        }

        engine.dartExecutor.executeDartEntrypoint(
            DartExecutor.DartEntrypoint(loader.findAppBundlePath(), "widgetWakeEntrypoint"),
        )
    }

    private fun finishTask(
        appWidgetId: Int,
        deviceId: String,
        token: String,
        success: Boolean,
        message: String,
    ) {
        val task = tasks[appWidgetId]
        if (task != null) {
            if (task.completed || task.deviceId != deviceId || task.token != token) return
            task.completed = true
            task.timeout?.let(timeoutHandler::removeCallbacks)
            tasks.remove(appWidgetId)
            task.engine.destroy()
        }

        DeviceWakeWidgetProvider.completeWake(this, appWidgetId, deviceId, token, success)
        postResultNotification(appWidgetId, success, message)
        if (tasks.isEmpty()) {
            stopForegroundCompat()
            stopSelf()
        } else if (canPostNotifications()) {
            getSystemService(NotificationManager::class.java).notify(
                FOREGROUND_NOTIFICATION_ID,
                foregroundNotification("Waking ${tasks.size} device${if (tasks.size == 1) "" else "s"}…"),
            )
        }
    }

    private fun postResultNotification(appWidgetId: Int, success: Boolean, message: String) {
        if (!canPostNotifications()) return
        val launchIntent = packageManager.getLaunchIntentForPackage(packageName)
        val contentIntent = launchIntent?.let {
            PendingIntent.getActivity(
                this,
                appWidgetId,
                it,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }
        val title = if (success) "Wake request sent" else "Wake request failed"
        val builder = NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(if (success) R.drawable.ic_widget_power else R.drawable.ic_widget_error)
            .setContentTitle(title)
            .setContentText(message.take(180))
            .setStyle(NotificationCompat.BigTextStyle().bigText(message.take(300)))
            .setAutoCancel(true)
            .setOnlyAlertOnce(true)
            .setContentIntent(contentIntent)
        if (success && Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            builder.setTimeoutAfter(4_000L)
        }
        getSystemService(NotificationManager::class.java)
            .notify(RESULT_NOTIFICATION_BASE + appWidgetId % 100_000, builder.build())
    }

    private fun foregroundNotification(message: String): Notification =
        NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_widget_power)
            .setContentTitle("WoL")
            .setContentText(message)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .build()

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            getSystemService(NotificationManager::class.java).createNotificationChannel(
                NotificationChannel(CHANNEL_ID, "Widget wake requests", NotificationManager.IMPORTANCE_LOW)
                    .apply { description = "Shows progress and results for home-screen wake requests." },
            )
        }
    }

    private fun stopIfIdle(startId: Int) {
        if (tasks.isEmpty()) {
            stopForegroundCompat()
            stopSelf(startId)
        }
    }

    private fun canPostNotifications(): Boolean {
        return Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
            ContextCompat.checkSelfPermission(
                this,
                android.Manifest.permission.POST_NOTIFICATIONS,
            ) == PackageManager.PERMISSION_GRANTED
    }

    private fun stopForegroundCompat() {
        stopForeground(STOP_FOREGROUND_REMOVE)
    }

    override fun onDestroy() {
        tasks.values.forEach { it.engine.destroy() }
        tasks.values.mapNotNull { it.timeout }.forEach(timeoutHandler::removeCallbacks)
        tasks.clear()
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    companion object {
        private const val STORAGE_CHANNEL = "com.itshuaan.wol/storage"
        private const val WAKE_CHANNEL = "com.itshuaan.wol/widget_background"
        private const val CHANNEL_ID = "widget_wake"
        private const val FOREGROUND_NOTIFICATION_ID = 4811
        private const val RESULT_NOTIFICATION_BASE = 50_000
        private const val WAKE_TIMEOUT_MS = 165_000L
    }
}
