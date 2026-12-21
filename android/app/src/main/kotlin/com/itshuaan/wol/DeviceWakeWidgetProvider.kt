package com.itshuaan.wol

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.widget.RemoteViews
import org.json.JSONArray
import java.io.File
import java.security.MessageDigest
import java.util.UUID

data class WidgetDevice(
    val id: String,
    val name: String,
    val host: String,
    val port: Int,
    val internalNetwork: Boolean,
)

class DeviceWakeWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        appWidgetIds.forEach { updateWidget(context, appWidgetManager, it) }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        super.onAppWidgetOptionsChanged(context, appWidgetManager, appWidgetId, newOptions)
        updateWidget(context, appWidgetManager, appWidgetId)
    }

    override fun onRestored(context: Context, oldWidgetIds: IntArray, newWidgetIds: IntArray) {
        super.onRestored(context, oldWidgetIds, newWidgetIds)
        val preferences = context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
        preferences.edit().apply {
            oldWidgetIds.zip(newWidgetIds).forEach { (oldId, newId) ->
                preferences.getString(deviceKey(oldId), null)?.let { putString(deviceKey(newId), it) }
                putString(wakeTokenKey(newId), UUID.randomUUID().toString())
                putString(statusKey(newId), STATUS_IDLE)
                remove(statusTimeKey(newId))
                remove(deviceKey(oldId))
                remove(wakeTokenKey(oldId))
                remove(statusKey(oldId))
                remove(statusTimeKey(oldId))
            }
        }.commit()
    }

    override fun onDeleted(context: Context, appWidgetIds: IntArray) {
        context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE).edit().apply {
            appWidgetIds.forEach { id ->
                remove(deviceKey(id))
                remove(wakeTokenKey(id))
                remove(statusKey(id))
                remove(statusTimeKey(id))
            }
        }.apply()
    }

    companion object {
        const val ACTION_WAKE_DEVICE = "com.itshuaan.wol.action.WAKE_DEVICE_WIDGET"
        const val EXTRA_APP_WIDGET_ID = "com.itshuaan.wol.extra.APP_WIDGET_ID"
        const val EXTRA_DEVICE_ID = "com.itshuaan.wol.extra.DEVICE_ID"
        const val EXTRA_WAKE_TOKEN = "com.itshuaan.wol.extra.WAKE_TOKEN"
        private const val PREFERENCES = "device_wake_widgets"
        private const val STATUS_IDLE = "idle"
        private const val STATUS_SENDING = "sending"
        private const val STATUS_SUCCESS = "success"
        private const val STATUS_FAILURE = "failure"
        private const val STALE_SENDING_MS = 180_000L

        fun updateAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, DeviceWakeWidgetProvider::class.java),
            )
            ids.forEach { updateWidget(context, manager, it) }
        }

        fun updateWidget(context: Context, manager: AppWidgetManager, appWidgetId: Int) {
            val preferences = context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
            val deviceId = preferences.getString(deviceKey(appWidgetId), null)
            val device = deviceId?.let { id -> readDevices(context).firstOrNull { it.id == id } }
            val views = RemoteViews(context.packageName, R.layout.device_wake_widget)
            val size = manager.getAppWidgetOptions(appWidgetId)
            val widthDp = size.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 72)
            val heightDp = size.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 72)
            val isWide = widthDp >= 110
            val layout = when {
                isWide && heightDp >= 110 -> WidgetLayout.LARGE
                isWide -> WidgetLayout.MEDIUM
                else -> WidgetLayout.SMALL
            }
            views.setViewVisibility(R.id.widget_small, if (layout == WidgetLayout.SMALL) android.view.View.VISIBLE else android.view.View.GONE)
            views.setViewVisibility(R.id.widget_medium, if (layout == WidgetLayout.MEDIUM) android.view.View.VISIBLE else android.view.View.GONE)
            views.setViewVisibility(R.id.widget_large, if (layout == WidgetLayout.LARGE) android.view.View.VISIBLE else android.view.View.GONE)

            if (device == null) {
                renderUnconfigured(context, views, layout, appWidgetId, readDevices(context).isNotEmpty())
            } else {
                val token = getOrCreateWakeToken(context, appWidgetId)
                renderDevice(context, views, layout, device, preferences, appWidgetId, token)
            }
            manager.updateAppWidget(appWidgetId, views)
        }

        private fun renderUnconfigured(
            context: Context,
            views: RemoteViews,
            layout: WidgetLayout,
            appWidgetId: Int,
            hasDevices: Boolean,
        ) {
            val title = if (hasDevices) "Choose a device" else "Add a device"
            val detail = if (hasDevices) "Set up this widget" else "Open WoL to get started"
            val configure = configurePendingIntent(context, appWidgetId)
            when (layout) {
                WidgetLayout.SMALL -> {
                    views.setTextViewText(R.id.widget_small_name, title)
                    views.setContentDescription(R.id.widget_small_power, "$title. Tap to configure.")
                    views.setImageViewResource(R.id.widget_small_power, R.drawable.ic_widget_settings)
                    views.setInt(R.id.widget_small_power, "setBackgroundResource", R.drawable.device_wake_widget_button)
                    views.setOnClickPendingIntent(R.id.widget_small_power, configure)
                }
                WidgetLayout.MEDIUM -> {
                    views.setTextViewText(R.id.widget_medium_name, title)
                    views.setTextViewText(R.id.widget_medium_status, detail)
                    views.setImageViewResource(R.id.widget_medium_power, R.drawable.ic_widget_settings)
                    views.setContentDescription(R.id.widget_medium_power, "$title. Tap to configure.")
                }
                WidgetLayout.LARGE -> {
                    views.setTextViewText(R.id.widget_large_name, title)
                    views.setTextViewText(R.id.widget_large_status, detail)
                    views.setTextViewText(R.id.widget_large_mode, "DEVICE SETUP")
                    views.setTextViewText(R.id.widget_large_wake_label, if (hasDevices) "Choose device" else "Open WoL")
                    views.setImageViewResource(R.id.widget_large_power, R.drawable.ic_widget_settings)
                    views.setContentDescription(R.id.widget_large_wake, "$title. Tap to configure.")
                    views.setOnClickPendingIntent(R.id.widget_large_wake, configure)
                }
            }
            if (layout == WidgetLayout.MEDIUM) views.setOnClickPendingIntent(R.id.widget_medium_power, configure)
        }

        private fun renderDevice(
            context: Context,
            views: RemoteViews,
            layout: WidgetLayout,
            device: WidgetDevice,
            preferences: android.content.SharedPreferences,
            appWidgetId: Int,
            token: String,
        ) {
            val status = readStatus(preferences, appWidgetId)
            val mode = if (device.internalNetwork) "LAN" else "WAN"
            val target = "${device.host}:${device.port}"
            val statusText = when (status) {
                STATUS_SENDING -> "Sending wake request…"
                STATUS_SUCCESS -> "Wake packet sent"
                STATUS_FAILURE -> "Wake failed · tap to retry"
                else -> "$mode · $target"
            }
            val powerDrawable = when (status) {
                STATUS_SUCCESS -> R.drawable.ic_widget_check
                STATUS_FAILURE -> R.drawable.ic_widget_error
                else -> R.drawable.ic_widget_power
            }
            val buttonDrawable = when (status) {
                STATUS_SUCCESS -> R.drawable.device_wake_widget_button_success
                STATUS_FAILURE -> R.drawable.device_wake_widget_button_error
                else -> R.drawable.device_wake_widget_button
            }
            val spoken = when (status) {
                STATUS_SENDING -> "Sending wake request to ${device.name}"
                STATUS_SUCCESS -> "Wake packet sent to ${device.name}"
                STATUS_FAILURE -> "Wake failed for ${device.name}. Tap to retry."
                else -> "Wake ${device.name}"
            }
            val wake = wakePendingIntent(context, appWidgetId, device.id, token)
            val configure = configurePendingIntent(context, appWidgetId)

            when (layout) {
                WidgetLayout.SMALL -> {
                    views.setTextViewText(R.id.widget_small_name, device.name)
                    views.setImageViewResource(R.id.widget_small_power, powerDrawable)
                    views.setInt(R.id.widget_small_power, "setBackgroundResource", buttonDrawable)
                    views.setContentDescription(R.id.widget_small_power, spoken)
                    views.setOnClickPendingIntent(R.id.widget_small_power, wake)
                    views.setOnClickPendingIntent(R.id.widget_small_edit, configure)
                }
                WidgetLayout.MEDIUM -> {
                    views.setTextViewText(R.id.widget_medium_name, device.name)
                    views.setTextViewText(R.id.widget_medium_status, statusText)
                    views.setImageViewResource(R.id.widget_medium_power, powerDrawable)
                    views.setInt(R.id.widget_medium_power, "setBackgroundResource", buttonDrawable)
                    views.setContentDescription(R.id.widget_medium_power, spoken)
                    views.setOnClickPendingIntent(R.id.widget_medium_power, wake)
                    views.setOnClickPendingIntent(R.id.widget_medium_edit, configure)
                }
                WidgetLayout.LARGE -> {
                    views.setTextViewText(R.id.widget_large_name, device.name)
                    views.setTextViewText(R.id.widget_large_status, statusText)
                    views.setTextViewText(R.id.widget_large_mode, "$mode  ·  $target")
                    views.setTextViewText(
                        R.id.widget_large_wake_label,
                        when (status) {
                            STATUS_SENDING -> "Sending…"
                            STATUS_SUCCESS -> "Packet sent"
                            STATUS_FAILURE -> "Try again"
                            else -> "Wake device"
                        },
                    )
                    views.setImageViewResource(R.id.widget_large_power, powerDrawable)
                    views.setInt(R.id.widget_large_wake, "setBackgroundResource", buttonDrawable)
                    views.setContentDescription(R.id.widget_large_wake, spoken)
                    views.setOnClickPendingIntent(R.id.widget_large_wake, wake)
                    views.setOnClickPendingIntent(R.id.widget_large_edit, configure)
                }
            }
        }

        private fun readStatus(
            preferences: android.content.SharedPreferences,
            appWidgetId: Int,
        ): String {
            val status = preferences.getString(statusKey(appWidgetId), STATUS_IDLE) ?: STATUS_IDLE
            val writtenAt = preferences.getLong(statusTimeKey(appWidgetId), 0L)
            if (status == STATUS_SENDING && System.currentTimeMillis() - writtenAt > STALE_SENDING_MS) {
                preferences.edit().putString(statusKey(appWidgetId), STATUS_IDLE).apply()
                return STATUS_IDLE
            }
            return status
        }

        fun readDevices(context: Context): List<WidgetDevice> {
            return try {
                val devicesFile = File(context.filesDir, "wol_data/devices.json")
                if (!devicesFile.isFile) return emptyList()
                val array = JSONArray(devicesFile.readText())
                buildList {
                    for (index in 0 until array.length()) {
                        val item = array.optJSONObject(index) ?: continue
                        val id = item.optString("id").trim()
                        val name = item.optString("name").trim()
                        if (id.isEmpty() || name.isEmpty()) continue
                        add(
                            WidgetDevice(
                                id = id,
                                name = name,
                                host = item.optString("host", "255.255.255.255").trim()
                                    .ifEmpty { "255.255.255.255" },
                                port = item.optInt("port", 9).takeIf { it in 1..65535 } ?: 9,
                                internalNetwork = item.optBoolean("internalNetwork", false),
                            ),
                        )
                    }
                }
            } catch (_: Exception) {
                emptyList()
            }
        }

        fun saveDeviceId(context: Context, appWidgetId: Int, deviceId: String): Boolean {
            if (!isActiveWidget(context, appWidgetId) ||
                readDevices(context).none { it.id == deviceId }
            ) return false
            return context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE).edit()
                .putString(deviceKey(appWidgetId), deviceId)
                .putString(wakeTokenKey(appWidgetId), UUID.randomUUID().toString())
                .putString(statusKey(appWidgetId), STATUS_IDLE)
                .remove(statusTimeKey(appWidgetId))
                .commit()
        }

        fun currentDeviceId(context: Context, appWidgetId: Int): String? =
            context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
                .getString(deviceKey(appWidgetId), null)

        fun isValidWakeRequest(
            context: Context,
            appWidgetId: Int,
            deviceId: String?,
            wakeToken: String?,
        ): Boolean {
            if (appWidgetId == AppWidgetManager.INVALID_APPWIDGET_ID ||
                deviceId.isNullOrBlank() || wakeToken.isNullOrBlank() ||
                !isActiveWidget(context, appWidgetId)
            ) return false

            val preferences = context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
            if (preferences.getString(deviceKey(appWidgetId), null) != deviceId) return false
            val expectedToken = preferences.getString(wakeTokenKey(appWidgetId), null) ?: return false
            return MessageDigest.isEqual(
                expectedToken.toByteArray(Charsets.UTF_8),
                wakeToken.toByteArray(Charsets.UTF_8),
            )
        }

        fun beginWake(context: Context, appWidgetId: Int, deviceId: String, token: String): Boolean {
            if (!isValidWakeRequest(context, appWidgetId, deviceId, token)) return false
            val preferences = context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
            synchronized(wakeLock) {
                if (preferences.getString(statusKey(appWidgetId), STATUS_IDLE) == STATUS_SENDING &&
                    System.currentTimeMillis() - preferences.getLong(statusTimeKey(appWidgetId), 0L) < STALE_SENDING_MS
                ) return false
                return preferences.edit()
                    .putString(statusKey(appWidgetId), STATUS_SENDING)
                    .putLong(statusTimeKey(appWidgetId), System.currentTimeMillis())
                    .commit()
            }
        }

        fun completeWake(
            context: Context,
            appWidgetId: Int,
            deviceId: String,
            token: String,
            success: Boolean,
        ) {
            if (!isValidWakeRequest(context, appWidgetId, deviceId, token)) return
            val preferences = context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
            preferences.edit()
                .putString(statusKey(appWidgetId), if (success) STATUS_SUCCESS else STATUS_FAILURE)
                .putLong(statusTimeKey(appWidgetId), System.currentTimeMillis())
                .apply()
            updateWidget(context, AppWidgetManager.getInstance(context), appWidgetId)
        }

        private fun isActiveWidget(context: Context, appWidgetId: Int): Boolean {
            if (appWidgetId == AppWidgetManager.INVALID_APPWIDGET_ID) return false
            val provider = ComponentName(context, DeviceWakeWidgetProvider::class.java)
            val info = AppWidgetManager.getInstance(context).getAppWidgetInfo(appWidgetId)
            return info?.provider == provider
        }

        private fun getOrCreateWakeToken(context: Context, appWidgetId: Int): String {
            val preferences = context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
            preferences.getString(wakeTokenKey(appWidgetId), null)?.let { return it }
            return UUID.randomUUID().toString().also { token ->
                preferences.edit().putString(wakeTokenKey(appWidgetId), token).apply()
            }
        }

        private fun wakePendingIntent(
            context: Context,
            appWidgetId: Int,
            deviceId: String,
            token: String,
        ): PendingIntent {
            val intent = Intent(context, DeviceWakeWidgetWakeService::class.java).apply {
                action = ACTION_WAKE_DEVICE
                data = Uri.parse("wolwidget://wake/$appWidgetId")
                putExtra(EXTRA_APP_WIDGET_ID, appWidgetId)
                putExtra(EXTRA_DEVICE_ID, deviceId)
                putExtra(EXTRA_WAKE_TOKEN, token)
            }
            val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            return if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.O) {
                PendingIntent.getForegroundService(context, appWidgetId, intent, flags)
            } else {
                PendingIntent.getService(context, appWidgetId, intent, flags)
            }
        }

        private fun configurePendingIntent(context: Context, currentWidgetId: Int): PendingIntent {
            val intent = Intent(context, DeviceWakeWidgetConfigureActivity::class.java).apply {
                data = Uri.parse("wolwidget://configure/$currentWidgetId")
                if (currentWidgetId != AppWidgetManager.INVALID_APPWIDGET_ID) {
                    putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, currentWidgetId)
                }
            }
            return PendingIntent.getActivity(
                context,
                currentWidgetId,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }

        private val wakeLock = Any()
        private fun deviceKey(id: Int) = "device_$id"
        private fun wakeTokenKey(id: Int) = "wake_token_$id"
        private fun statusKey(id: Int) = "status_$id"
        private fun statusTimeKey(id: Int) = "status_time_$id"
    }
}

private enum class WidgetLayout { SMALL, MEDIUM, LARGE }
