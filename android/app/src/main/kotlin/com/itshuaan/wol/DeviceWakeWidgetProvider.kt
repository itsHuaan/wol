package com.itshuaan.wol

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import org.json.JSONArray
import java.io.File

data class WidgetDevice(val id: String, val name: String, val macAddress: String)

class DeviceWakeWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        appWidgetIds.forEach { updateWidget(context, appWidgetManager, it) }
    }

    override fun onDeleted(context: Context, appWidgetIds: IntArray) {
        val preferences = context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
        preferences.edit().apply {
            appWidgetIds.forEach { remove(deviceKey(it)) }
        }.apply()
    }

    companion object {
        const val ACTION_WAKE_DEVICE = "com.itshuaan.wol.action.WAKE_DEVICE_WIDGET"
        const val EXTRA_DEVICE_ID = "com.itshuaan.wol.extra.DEVICE_ID"
        private const val PREFERENCES = "device_wake_widgets"

        fun updateAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val component = ComponentName(context, DeviceWakeWidgetProvider::class.java)
            val ids = manager.getAppWidgetIds(component)
            ids.forEach { updateWidget(context, manager, it) }
        }

        fun updateWidget(context: Context, manager: AppWidgetManager, appWidgetId: Int) {
            val views = RemoteViews(context.packageName, R.layout.device_wake_widget)
            val deviceId = context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
                .getString(deviceKey(appWidgetId), null)
            val devices = readDevices(context)
            val device = deviceId?.let { id -> devices.firstOrNull { it.id == id } }

            if (device == null) {
                val hasDevices = devices.isNotEmpty()
                views.setTextViewText(
                    R.id.widget_device_name,
                    if (hasDevices) "Choose a device" else "Add a computer",
                )
                views.setTextViewText(
                    R.id.widget_device_status,
                    if (hasDevices) "Select a saved computer" else "Open WoL to add a computer",
                )
                views.setTextViewText(
                    R.id.widget_wake_button,
                    if (hasDevices) "CHOOSE DEVICE" else "OPEN WoL",
                )
                val configureIntent = Intent(context, DeviceWakeWidgetConfigureActivity::class.java)
                    .putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId)
                views.setOnClickPendingIntent(
                    R.id.widget_wake_button,
                    PendingIntent.getActivity(
                        context,
                        appWidgetId,
                        configureIntent,
                        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                    ),
                )
                views.setOnClickPendingIntent(
                    R.id.widget_root,
                    PendingIntent.getActivity(
                        context,
                        appWidgetId,
                        configureIntent,
                        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                    ),
                )
            } else {
                views.setTextViewText(R.id.widget_device_name, device.name)
                views.setTextViewText(R.id.widget_device_status, "Tap to send a wake packet")
                views.setTextViewText(R.id.widget_wake_button, "WAKE PC")
                val wakeIntent = Intent(context, MainActivity::class.java).apply {
                    action = ACTION_WAKE_DEVICE
                    putExtra(EXTRA_DEVICE_ID, device.id)
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                }
                val wakePendingIntent = PendingIntent.getActivity(
                    context,
                    appWidgetId,
                    wakeIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                )
                views.setOnClickPendingIntent(R.id.widget_wake_button, wakePendingIntent)
                views.setOnClickPendingIntent(R.id.widget_root, wakePendingIntent)
            }
            manager.updateAppWidget(appWidgetId, views)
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
                        val mac = item.optString("macAddress").trim()
                        if (id.isNotEmpty() && name.isNotEmpty() && mac.isNotEmpty()) {
                            add(WidgetDevice(id, name, mac))
                        }
                    }
                }
            } catch (_: Exception) {
                emptyList()
            }
        }

        fun saveDeviceId(context: Context, appWidgetId: Int, deviceId: String) {
            context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
                .edit()
                .putString(deviceKey(appWidgetId), deviceId)
                .apply()
        }

        private fun deviceKey(appWidgetId: Int) = "device_$appWidgetId"
    }
}
