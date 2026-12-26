package com.itshuaan.wol

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.text.format.DateFormat
import android.util.SizeF
import android.view.View
import android.widget.RemoteViews
import androidx.annotation.ColorRes
import androidx.annotation.LayoutRes
import androidx.core.content.ContextCompat
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.security.MessageDigest
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale
import java.util.TimeZone
import java.util.UUID

data class WidgetDevice(
    val id: String,
    val name: String,
    val macAddress: String,
    val host: String,
    val port: Int,
    val internalPort: Int?,
    val packetCount: Int,
    val internalNetwork: Boolean,
    val lastWokenAtMs: Long?,
)

enum class WidgetLayout(@LayoutRes val layoutRes: Int) {
    SMALL(R.layout.device_wake_widget_small),
    TALL(R.layout.device_wake_widget_tall),
    COMPACT(R.layout.device_wake_widget_compact),
    WIDE(R.layout.device_wake_widget_wide),
    SQUARE(R.layout.device_wake_widget_square),
    LARGE(R.layout.device_wake_widget_large),
}

enum class WidgetWakeState {
    IDLE,
    SENDING,
    SUCCESS,
    FAILURE,
}

open class DeviceWakeWidgetProvider : AppWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == ACTION_RESET_STATUS) {
            val appWidgetId = intent.getIntExtra(
                EXTRA_APP_WIDGET_ID,
                AppWidgetManager.INVALID_APPWIDGET_ID,
            )
            if (isActiveWidget(context, appWidgetId)) {
                val preferences = context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
                val status = preferences.getString(statusKey(appWidgetId), STATUS_IDLE) ?: STATUS_IDLE
                val writtenAt = preferences.getLong(statusTimeKey(appWidgetId), 0L)
                val elapsed = System.currentTimeMillis() - writtenAt
                val canExpireResult =
                    (status == STATUS_SUCCESS && elapsed >= RESULT_RESET_GRACE_MS) ||
                        (status == STATUS_FAILURE && elapsed >= FAILURE_RESET_GRACE_MS)
                if (canExpireResult) {
                    preferences.edit().putString(statusKey(appWidgetId), STATUS_IDLE).apply()
                    updateWidget(context, AppWidgetManager.getInstance(context), appWidgetId)
                }
            }
        }
    }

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
                if (preferences.contains(showHostKey(oldId))) {
                    putBoolean(showHostKey(newId), preferences.getBoolean(showHostKey(oldId), true))
                }
                if (preferences.contains(fullModeKey(oldId))) {
                    putBoolean(fullModeKey(newId), preferences.getBoolean(fullModeKey(oldId), false))
                }
                if (preferences.contains(showBackgroundKey(oldId))) {
                    putBoolean(showBackgroundKey(newId), preferences.getBoolean(showBackgroundKey(oldId), true))
                }
                if (preferences.contains(backgroundOpacityKey(oldId))) {
                    putInt(backgroundOpacityKey(newId), preferences.getInt(backgroundOpacityKey(oldId), 100))
                }
                putString(wakeTokenKey(newId), UUID.randomUUID().toString())
                putString(statusKey(newId), STATUS_IDLE)
                remove(statusTimeKey(newId))
                remove(deviceKey(oldId))
                remove(showHostKey(oldId))
                remove(fullModeKey(oldId))
                remove(showBackgroundKey(oldId))
                remove(backgroundOpacityKey(oldId))
                remove(wakeTokenKey(oldId))
                remove(statusKey(oldId))
                remove(statusTimeKey(oldId))
            }
        }.apply()
    }

    override fun onDeleted(context: Context, appWidgetIds: IntArray) {
        val preferences = context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
        preferences.edit().apply {
            appWidgetIds.forEach { id ->
                cancelStatusReset(context, id)
                remove(deviceKey(id))
                remove(showHostKey(id))
                remove(fullModeKey(id))
                remove(showBackgroundKey(id))
                remove(backgroundOpacityKey(id))
                remove(wakeTokenKey(id))
                remove(statusKey(id))
                remove(statusTimeKey(id))
            }
        }.apply()
    }

    companion object {
        const val ACTION_WAKE_DEVICE = "com.itshuaan.wol.action.WAKE_DEVICE_WIDGET"
        const val ACTION_RESET_STATUS = "com.itshuaan.wol.action.RESET_DEVICE_WIDGET_STATUS"
        const val EXTRA_APP_WIDGET_ID = "com.itshuaan.wol.extra.APP_WIDGET_ID"
        const val EXTRA_DEVICE_ID = "com.itshuaan.wol.extra.DEVICE_ID"
        const val EXTRA_WAKE_TOKEN = "com.itshuaan.wol.extra.WAKE_TOKEN"

        private const val PREFERENCES = "device_wake_widgets"
        private const val STATUS_IDLE = "idle"
        private const val STATUS_SENDING = "sending"
        private const val STATUS_SUCCESS = "success"
        private const val STATUS_FAILURE = "failure"
        private const val STALE_SENDING_MS = 180_000L
        private const val RESULT_SUCCESS_TTL_MS = 4_500L
        private const val RESULT_FAILURE_TTL_MS = 12_000L
        private const val RESULT_RESET_GRACE_MS = 3_500L
        private const val FAILURE_RESET_GRACE_MS = 10_000L
        private const val LARGE_STATUS_CARD_MIN_HEIGHT_DP = 148f
        private const val TWO_ROW_MIN_HEIGHT_DP = 170f
        private val WIDGET_PROVIDER_CLASSES = listOf(
            DeviceWakeWidgetProvider::class.java.name,
            DeviceWakeSmallWidgetProvider::class.java.name,
            DeviceWakeTallWidgetProvider::class.java.name,
            DeviceWakeWideWidgetProvider::class.java.name,
            DeviceWakeSquareWidgetProvider::class.java.name,
            DeviceWakeLargeWidgetProvider::class.java.name,
        )

        fun updateAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = WIDGET_PROVIDER_CLASSES.flatMap { className ->
                manager.getAppWidgetIds(ComponentName(context.packageName, className)).toList()
            }
            ids.forEach { updateWidget(context, manager, it) }
        }

        fun layoutForSize(widthDp: Float, heightDp: Float): WidgetLayout {
            val isTall = heightDp >= TWO_ROW_MIN_HEIGHT_DP
            return when {
                widthDp < 110f && isTall -> WidgetLayout.TALL
                widthDp < 110f -> WidgetLayout.SMALL
                widthDp < 210f && isTall -> WidgetLayout.SQUARE
                widthDp < 210f -> WidgetLayout.COMPACT
                isTall -> WidgetLayout.LARGE
                else -> WidgetLayout.WIDE
            }
        }

        fun resolveLayout(manager: AppWidgetManager, appWidgetId: Int): WidgetLayout {
            val options = manager.getAppWidgetOptions(appWidgetId)
            val widthDp = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 110).toFloat()
            val heightDp = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 56).toFloat()
            return layoutForSize(widthDp, heightDp)
        }

        fun updateWidget(context: Context, manager: AppWidgetManager, appWidgetId: Int) {
            val preferences = context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
            val devices = readDevices(context)
            val deviceId = preferences.getString(deviceKey(appWidgetId), null)
            val device = deviceId?.let { id -> devices.firstOrNull { it.id == id } }
            val showHost = preferences.getBoolean(showHostKey(appWidgetId), true)
            val showBackground = preferences.getBoolean(showBackgroundKey(appWidgetId), true)
            val backgroundOpacity = preferences.getInt(backgroundOpacityKey(appWidgetId), 100).coerceIn(0, 100)
            val hasDevices = devices.isNotEmpty()
            val options = manager.getAppWidgetOptions(appWidgetId)

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val sizes = readOptionSizes(options)
                if (!sizes.isNullOrEmpty()) {
                    val mapped = sizes.associateWith { size ->
                        buildRemoteViews(
                            context = context,
                            appWidgetId = appWidgetId,
                            layout = layoutForSize(size.width, size.height),
                            heightDp = size.height,
                            device = device,
                            preferences = preferences,
                            hasDevices = hasDevices,
                            showHost = showHost,
                            showBackground = showBackground,
                            backgroundOpacity = backgroundOpacity,
                        )
                    }
                    manager.updateAppWidget(appWidgetId, RemoteViews(mapped))
                    return
                }
            }

            val widthDp = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 110).toFloat()
            val heightDp = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 56).toFloat()
            val views = buildRemoteViews(
                context = context,
                appWidgetId = appWidgetId,
                layout = layoutForSize(widthDp, heightDp),
                heightDp = heightDp,
                device = device,
                preferences = preferences,
                hasDevices = hasDevices,
                showHost = showHost,
                showBackground = showBackground,
                backgroundOpacity = backgroundOpacity,
            )
            manager.updateAppWidget(appWidgetId, views)
        }

        @Suppress("DEPRECATION")
        private fun readOptionSizes(options: Bundle): ArrayList<SizeF>? {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return null
            return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                options.getParcelableArrayList(AppWidgetManager.OPTION_APPWIDGET_SIZES, SizeF::class.java)
            } else {
                options.getParcelableArrayList(AppWidgetManager.OPTION_APPWIDGET_SIZES)
            }
        }

        private fun buildRemoteViews(
            context: Context,
            appWidgetId: Int,
            layout: WidgetLayout,
            heightDp: Float,
            device: WidgetDevice?,
            preferences: SharedPreferences,
            hasDevices: Boolean,
            showHost: Boolean,
            showBackground: Boolean,
            backgroundOpacity: Int,
        ): RemoteViews {
            val views = RemoteViews(context.packageName, layout.layoutRes)
            if (device == null) {
                renderUnconfigured(context, views, layout, heightDp, appWidgetId, hasDevices)
            } else {
                val token = getOrCreateWakeToken(context, appWidgetId)
                val state = readStatus(preferences, appWidgetId)
                renderDevice(
                    context = context,
                    views = views,
                    layout = layout,
                    heightDp = heightDp,
                    device = device,
                    state = state,
                    appWidgetId = appWidgetId,
                    token = token,
                    showHost = showHost,
                )
            }
            views.setInt(
                R.id.widget_background_surface,
                "setImageAlpha",
                if (showBackground) backgroundOpacity * 255 / 100 else 0,
            )
            return views
        }

        private fun renderUnconfigured(
            context: Context,
            views: RemoteViews,
            layout: WidgetLayout,
            heightDp: Float,
            appWidgetId: Int,
            hasDevices: Boolean,
        ) {
            val title = if (layout == WidgetLayout.SMALL) {
                "Set up"
            } else if (hasDevices) {
                "Choose device"
            } else {
                "Add a device"
            }
            val subtitle = if (hasDevices) "Tap to select a PC" else "Open WoL to add"
            val actionLabel = when (layout) {
                WidgetLayout.SQUARE -> if (hasDevices) "Select" else "Open WoL"
                else -> if (hasDevices) "Choose device" else "Open WoL"
            }
            val configure = configurePendingIntent(context, appWidgetId)

            views.setImageViewResource(R.id.widget_background_surface, R.drawable.device_wake_widget_surface)
            views.setTextViewText(R.id.widget_title, title)
            views.setOnClickPendingIntent(android.R.id.background, configure)
            views.setOnClickPendingIntent(R.id.widget_action_container, configure)

            views.setViewVisibility(R.id.widget_action_progress, View.GONE)
            views.setViewVisibility(R.id.widget_action_icon, View.VISIBLE)
            views.setImageViewResource(R.id.widget_action_icon, R.drawable.ic_widget_settings_tonal)
            views.setContentDescription(R.id.widget_action_container, "$title. Tap to configure.")

            val isPill = layout == WidgetLayout.SQUARE || layout == WidgetLayout.LARGE
            views.setInt(
                R.id.widget_action_container,
                "setBackgroundResource",
                if (isPill) R.drawable.device_wake_widget_button_pill_tonal
                else R.drawable.device_wake_widget_button_circle_tonal,
            )

            if (layout != WidgetLayout.SMALL) {
                views.setTextViewText(R.id.widget_badge, "SETUP")
                views.setInt(R.id.widget_badge, "setBackgroundResource", R.drawable.device_wake_widget_badge_pill_neutral)
                setTextColorRes(context, views, R.id.widget_badge, R.color.widget_text_secondary)
                views.setOnClickPendingIntent(R.id.widget_edit_area, configure)
            }
            if (layout == WidgetLayout.TALL || layout == WidgetLayout.WIDE || layout == WidgetLayout.SQUARE || layout == WidgetLayout.LARGE) {
                views.setInt(R.id.widget_icon_container, "setBackgroundResource", R.drawable.device_wake_widget_icon_background)
                views.setImageViewResource(R.id.widget_device_icon, R.drawable.ic_widget_computer_primary)
            }
            if (layout == WidgetLayout.COMPACT || layout == WidgetLayout.WIDE || layout == WidgetLayout.SQUARE || layout == WidgetLayout.LARGE) {
                views.setTextViewText(R.id.widget_subtitle, subtitle)
                setTextColorRes(context, views, R.id.widget_subtitle, R.color.widget_text_secondary)
            }
            if (layout == WidgetLayout.SQUARE || layout == WidgetLayout.LARGE) {
                views.setTextViewText(R.id.widget_action_label, actionLabel)
                setTextColorRes(context, views, R.id.widget_action_label, R.color.widget_on_primary_container)
            }
            if (layout == WidgetLayout.LARGE) {
                val showStatusCard = heightDp >= LARGE_STATUS_CARD_MIN_HEIGHT_DP
                views.setViewVisibility(R.id.widget_tune_icon, View.GONE)
                views.setViewVisibility(
                    R.id.widget_status_card,
                    if (showStatusCard) View.VISIBLE else View.GONE,
                )
                views.setTextViewText(R.id.widget_target, if (showStatusCard) "No device linked" else subtitle)
                views.setTextViewText(R.id.widget_meta, "")
            }
        }

        private fun renderDevice(
            context: Context,
            views: RemoteViews,
            layout: WidgetLayout,
            heightDp: Float,
            device: WidgetDevice,
            state: WidgetWakeState,
            appWidgetId: Int,
            token: String,
            showHost: Boolean,
        ) {
            val scope = if (device.internalNetwork) "LAN" else "WAN"
            val targetDisplay = formatTarget(device, showHost)
            val lastWakeText = formatLastWoken(context, device.lastWokenAtMs)

            val wake = wakePendingIntent(context, appWidgetId, device.id, token)
            val configure = configurePendingIntent(context, appWidgetId)

            val isPill = layout == WidgetLayout.SQUARE || layout == WidgetLayout.LARGE
            val cardBg = if (layout == WidgetLayout.SMALL) {
                when (state) {
                    WidgetWakeState.SUCCESS -> R.drawable.device_wake_widget_background_success
                    WidgetWakeState.FAILURE -> R.drawable.device_wake_widget_background_error
                    else -> R.drawable.device_wake_widget_background
                }
            } else {
                R.drawable.device_wake_widget_background
            }
            views.setImageViewResource(R.id.widget_background_surface, cardBg)
            views.setTextViewText(R.id.widget_title, device.name)

            if (layout == WidgetLayout.SMALL) {
                views.setOnClickPendingIntent(android.R.id.background, wake)
                views.setOnClickPendingIntent(R.id.widget_action_container, wake)
            } else {
                views.setOnClickPendingIntent(R.id.widget_edit_area, configure)
                views.setOnClickPendingIntent(R.id.widget_action_container, wake)
            }

            val buttonBg = if (isPill) {
                when (state) {
                    WidgetWakeState.IDLE -> R.drawable.device_wake_widget_button_pill
                    WidgetWakeState.SENDING -> R.drawable.device_wake_widget_button_pill_sending
                    WidgetWakeState.SUCCESS -> R.drawable.device_wake_widget_button_pill_success
                    WidgetWakeState.FAILURE -> R.drawable.device_wake_widget_button_pill_error
                }
            } else {
                when (state) {
                    WidgetWakeState.IDLE -> R.drawable.device_wake_widget_button_circle
                    WidgetWakeState.SENDING -> R.drawable.device_wake_widget_button_circle_sending
                    WidgetWakeState.SUCCESS -> R.drawable.device_wake_widget_button_circle_success
                    WidgetWakeState.FAILURE -> R.drawable.device_wake_widget_button_circle_error
                }
            }
            views.setInt(R.id.widget_action_container, "setBackgroundResource", buttonBg)

            if (state == WidgetWakeState.SENDING) {
                views.setViewVisibility(R.id.widget_action_icon, View.GONE)
                views.setViewVisibility(R.id.widget_action_progress, View.VISIBLE)
            } else {
                views.setViewVisibility(R.id.widget_action_progress, View.GONE)
                views.setViewVisibility(R.id.widget_action_icon, View.VISIBLE)
                val actionIcon = when (state) {
                    WidgetWakeState.SUCCESS -> R.drawable.ic_widget_check_on_success
                    WidgetWakeState.FAILURE -> R.drawable.ic_widget_error_on_error
                    else -> R.drawable.ic_widget_power_on_primary
                }
                views.setImageViewResource(R.id.widget_action_icon, actionIcon)
            }

            val spoken = when (state) {
                WidgetWakeState.SENDING -> "Sending wake request to ${device.name}"
                WidgetWakeState.SUCCESS -> "Wake packet sent to ${device.name}"
                WidgetWakeState.FAILURE -> "Wake failed for ${device.name}. Tap to retry."
                WidgetWakeState.IDLE -> "Wake ${device.name}"
            }
            views.setContentDescription(R.id.widget_action_container, spoken)

            if (layout != WidgetLayout.SMALL) {
                views.setTextViewText(R.id.widget_badge, scope)
                views.setInt(R.id.widget_badge, "setBackgroundResource", R.drawable.device_wake_widget_badge_pill)
                setTextColorRes(context, views, R.id.widget_badge, R.color.widget_on_primary_container)
            }

            if (layout == WidgetLayout.TALL || layout == WidgetLayout.WIDE || layout == WidgetLayout.SQUARE || layout == WidgetLayout.LARGE) {
                val iconBg = when (state) {
                    WidgetWakeState.SUCCESS -> R.drawable.device_wake_widget_icon_background_success
                    WidgetWakeState.FAILURE -> R.drawable.device_wake_widget_icon_background_error
                    else -> R.drawable.device_wake_widget_icon_background
                }
                val computerIcon = when (state) {
                    WidgetWakeState.SUCCESS -> R.drawable.ic_widget_computer_success
                    WidgetWakeState.FAILURE -> R.drawable.ic_widget_computer_error
                    else -> R.drawable.ic_widget_computer_primary
                }
                views.setInt(R.id.widget_icon_container, "setBackgroundResource", iconBg)
                views.setImageViewResource(R.id.widget_device_icon, computerIcon)
            }

            if (layout == WidgetLayout.COMPACT || layout == WidgetLayout.WIDE || layout == WidgetLayout.SQUARE) {
                val idleText = when {
                    layout == WidgetLayout.WIDE && lastWakeText != null -> "$targetDisplay · $lastWakeText"
                    !showHost && lastWakeText != null -> lastWakeText
                    else -> targetDisplay
                }
                val subtitleText = when (state) {
                    WidgetWakeState.SENDING -> "Sending…"
                    WidgetWakeState.SUCCESS -> "Packet sent"
                    WidgetWakeState.FAILURE -> "Failed · Tap to retry"
                    WidgetWakeState.IDLE -> idleText
                }
                val subtitleColorRes = when (state) {
                    WidgetWakeState.SENDING -> R.color.widget_primary
                    WidgetWakeState.SUCCESS -> R.color.widget_success
                    WidgetWakeState.FAILURE -> R.color.widget_error
                    WidgetWakeState.IDLE -> R.color.widget_text_secondary
                }
                views.setTextViewText(R.id.widget_subtitle, subtitleText)
                setTextColorRes(context, views, R.id.widget_subtitle, subtitleColorRes)
            }

            if (layout == WidgetLayout.LARGE) {
                val showStatusCard = heightDp >= LARGE_STATUS_CARD_MIN_HEIGHT_DP
                views.setViewVisibility(R.id.widget_tune_icon, View.VISIBLE)
                views.setViewVisibility(
                    R.id.widget_status_card,
                    if (showStatusCard) View.VISIBLE else View.GONE,
                )

                val targetLine = if (device.packetCount > 1) {
                    "$targetDisplay · ${device.packetCount}×"
                } else {
                    targetDisplay
                }

                val statusText = when (state) {
                    WidgetWakeState.SENDING -> "Sending wake packet…"
                    WidgetWakeState.SUCCESS -> "Wake packet sent"
                    WidgetWakeState.FAILURE -> "Wake failed · Tap to retry"
                    WidgetWakeState.IDLE -> "Ready to wake"
                }
                val statusColorRes = when (state) {
                    WidgetWakeState.SENDING -> R.color.widget_primary
                    WidgetWakeState.SUCCESS -> R.color.widget_success
                    WidgetWakeState.FAILURE -> R.color.widget_error
                    WidgetWakeState.IDLE -> R.color.widget_text_secondary
                }

                if (showStatusCard) {
                    views.setTextViewText(R.id.widget_target, targetLine)
                    setTextColorRes(context, views, R.id.widget_target, R.color.widget_text_secondary)
                    views.setTextViewText(R.id.widget_subtitle, statusText)
                    setTextColorRes(context, views, R.id.widget_subtitle, statusColorRes)

                    val metaText = when (state) {
                        WidgetWakeState.SENDING -> ""
                        WidgetWakeState.SUCCESS -> "Just now"
                        WidgetWakeState.FAILURE -> ""
                        WidgetWakeState.IDLE -> if (lastWakeText != null) "Last: $lastWakeText" else "Not sent yet"
                    }
                    views.setTextViewText(R.id.widget_meta, metaText)
                    setTextColorRes(context, views, R.id.widget_meta, R.color.widget_text_tertiary)
                } else {
                    val compactTargetLine = when (state) {
                        WidgetWakeState.IDLE -> if (lastWakeText != null) "$targetLine · $lastWakeText" else targetLine
                        else -> statusText
                    }
                    views.setTextViewText(R.id.widget_target, compactTargetLine)
                    setTextColorRes(context, views, R.id.widget_target, statusColorRes)
                }
            }

            if (layout == WidgetLayout.SQUARE || layout == WidgetLayout.LARGE) {
                val buttonLabel = if (layout == WidgetLayout.SQUARE) {
                    when (state) {
                        WidgetWakeState.IDLE -> "Wake"
                        WidgetWakeState.SENDING -> "Sending…"
                        WidgetWakeState.SUCCESS -> "Sent"
                        WidgetWakeState.FAILURE -> "Retry"
                    }
                } else {
                    when (state) {
                        WidgetWakeState.IDLE -> "Wake device"
                        WidgetWakeState.SENDING -> "Sending…"
                        WidgetWakeState.SUCCESS -> "Packet sent"
                        WidgetWakeState.FAILURE -> "Try again"
                    }
                }
                val labelColorRes = when (state) {
                    WidgetWakeState.SENDING -> R.color.widget_on_primary_container
                    WidgetWakeState.SUCCESS -> R.color.widget_on_success
                    WidgetWakeState.FAILURE -> R.color.widget_on_error
                    WidgetWakeState.IDLE -> R.color.widget_on_primary
                }
                views.setTextViewText(R.id.widget_action_label, buttonLabel)
                setTextColorRes(context, views, R.id.widget_action_label, labelColorRes)
            }
        }

        private fun setTextColorRes(
            context: Context,
            views: RemoteViews,
            viewId: Int,
            @ColorRes colorRes: Int,
        ) {
            views.setTextColor(viewId, ContextCompat.getColor(context, colorRes))
        }

        fun formatTarget(device: WidgetDevice, showHost: Boolean): String {
            if (!showHost) return "Port ${device.port}"
            return if (device.host == "255.255.255.255") {
                "Broadcast :${device.port}"
            } else {
                "${device.host}:${device.port}"
            }
        }

        fun formatLastWoken(context: Context, epochMs: Long?): String? {
            if (epochMs == null || epochMs <= 0L) return null
            val now = System.currentTimeMillis()
            val diff = now - epochMs
            if (diff < -60_000L) return SimpleDateFormat("MMM d", Locale.getDefault()).format(Date(epochMs))

            val nowCal = Calendar.getInstance().apply { timeInMillis = now }
            val thenCal = Calendar.getInstance().apply { timeInMillis = epochMs }
            if (diff < 86_400_000L &&
                nowCal.get(Calendar.YEAR) == thenCal.get(Calendar.YEAR) &&
                nowCal.get(Calendar.DAY_OF_YEAR) == thenCal.get(Calendar.DAY_OF_YEAR)
            ) {
                return DateFormat.getTimeFormat(context).format(Date(epochMs))
            }
            return SimpleDateFormat("MMM d", Locale.getDefault()).format(Date(epochMs))
        }

        private fun readStatus(
            preferences: SharedPreferences,
            appWidgetId: Int,
        ): WidgetWakeState {
            val raw = preferences.getString(statusKey(appWidgetId), STATUS_IDLE) ?: STATUS_IDLE
            val writtenAt = preferences.getLong(statusTimeKey(appWidgetId), 0L)
            val elapsed = System.currentTimeMillis() - writtenAt

            if (raw == STATUS_SENDING && elapsed > STALE_SENDING_MS) {
                preferences.edit().putString(statusKey(appWidgetId), STATUS_IDLE).apply()
                return WidgetWakeState.IDLE
            }
            if (raw == STATUS_SUCCESS && elapsed >= RESULT_SUCCESS_TTL_MS) {
                preferences.edit().putString(statusKey(appWidgetId), STATUS_IDLE).apply()
                return WidgetWakeState.IDLE
            }
            if (raw == STATUS_FAILURE && elapsed >= RESULT_FAILURE_TTL_MS) {
                preferences.edit().putString(statusKey(appWidgetId), STATUS_IDLE).apply()
                return WidgetWakeState.IDLE
            }

            return when (raw) {
                STATUS_SENDING -> WidgetWakeState.SENDING
                STATUS_SUCCESS -> WidgetWakeState.SUCCESS
                STATUS_FAILURE -> WidgetWakeState.FAILURE
                else -> WidgetWakeState.IDLE
            }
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
                        val internalPort = if (item.has("internalPort") && !item.isNull("internalPort")) {
                            item.optInt("internalPort", -1).takeIf { it in 1..65535 }
                        } else {
                            null
                        }
                        val lastWokenRaw = item.optString("lastWokenAt", "").trim()
                        add(
                            WidgetDevice(
                                id = id,
                                name = name,
                                macAddress = item.optString("macAddress", "").trim(),
                                host = item.optString("host", "255.255.255.255").trim()
                                    .ifEmpty { "255.255.255.255" },
                                port = item.optInt("port", 9).takeIf { it in 1..65535 } ?: 9,
                                internalPort = internalPort,
                                packetCount = item.optInt("packetCount", 1).coerceAtLeast(1),
                                internalNetwork = item.optBoolean("internalNetwork", false),
                                lastWokenAtMs = parseIsoTimestampMs(lastWokenRaw),
                            ),
                        )
                    }
                }
            } catch (_: Exception) {
                emptyList()
            }
        }

        private fun parseIsoTimestampMs(raw: String): Long? {
            if (raw.isEmpty()) return null
            val match = ISO_TIMESTAMP_REGEX.matchEntire(raw) ?: return null
            val dateTime = match.groupValues[1]
            val fractionRaw = match.groupValues[2]
            val tzRaw = match.groupValues[3]

            val millis = if (fractionRaw.isEmpty()) {
                "000"
            } else {
                fractionRaw.padEnd(3, '0').substring(0, 3)
            }
            val normalized = "$dateTime.$millis"
            val timeZone = when {
                tzRaw.isEmpty() -> TimeZone.getDefault()
                tzRaw.equals("Z", ignoreCase = true) -> TimeZone.getTimeZone("UTC")
                else -> {
                    val cleanOffset = if (tzRaw.length == 5) {
                        "${tzRaw.substring(0, 3)}:${tzRaw.substring(3)}"
                    } else {
                        tzRaw
                    }
                    TimeZone.getTimeZone("GMT$cleanOffset")
                }
            }

            return try {
                SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss.SSS", Locale.US).apply {
                    isLenient = false
                    this.timeZone = timeZone
                }.parse(normalized)?.time
            } catch (_: Exception) {
                null
            }
        }

        fun saveConfiguration(
            context: Context,
            appWidgetId: Int,
            deviceId: String,
            showHost: Boolean,
            fullMode: Boolean,
            showBackground: Boolean = true,
            backgroundOpacity: Int = 100,
        ): Boolean {
            if (!isActiveWidget(context, appWidgetId) ||
                readDevices(context).none { it.id == deviceId }
            ) return false
            cancelStatusReset(context, appWidgetId)
            return context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE).edit()
                .putString(deviceKey(appWidgetId), deviceId)
                .putBoolean(showHostKey(appWidgetId), showHost)
                .putBoolean(fullModeKey(appWidgetId), fullMode)
                .putBoolean(showBackgroundKey(appWidgetId), showBackground)
                .putInt(backgroundOpacityKey(appWidgetId), backgroundOpacity.coerceIn(0, 100))
                .putString(wakeTokenKey(appWidgetId), UUID.randomUUID().toString())
                .putString(statusKey(appWidgetId), STATUS_IDLE)
                .remove(statusTimeKey(appWidgetId))
                .commit()
        }

        fun currentDeviceId(context: Context, appWidgetId: Int): String? =
            context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
                .getString(deviceKey(appWidgetId), null)

        fun shouldShowHost(context: Context, appWidgetId: Int): Boolean =
            context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
                .getBoolean(showHostKey(appWidgetId), true)

        fun shouldShowBackground(context: Context, appWidgetId: Int): Boolean =
            context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
                .getBoolean(showBackgroundKey(appWidgetId), true)

        fun backgroundOpacity(context: Context, appWidgetId: Int): Int =
            context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
                .getInt(backgroundOpacityKey(appWidgetId), 100).coerceIn(0, 100)

        fun shouldUseFullMode(context: Context, appWidgetId: Int): Boolean {
            val preferences = context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
            return if (preferences.contains(fullModeKey(appWidgetId))) {
                preferences.getBoolean(fullModeKey(appWidgetId), false)
            } else {
                readGlobalFullMode(context)
            }
        }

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
                cancelStatusReset(context, appWidgetId)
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
            scheduleStatusReset(
                context,
                appWidgetId,
                if (success) RESULT_SUCCESS_TTL_MS + 250L else RESULT_FAILURE_TTL_MS + 250L,
            )
        }

        private fun scheduleStatusReset(context: Context, appWidgetId: Int, delayMs: Long) {
            val alarmManager = context.getSystemService(AlarmManager::class.java) ?: return
            alarmManager.set(
                AlarmManager.RTC,
                System.currentTimeMillis() + delayMs,
                resetPendingIntent(context, appWidgetId),
            )
        }

        private fun cancelStatusReset(context: Context, appWidgetId: Int) {
            val alarmManager = context.getSystemService(AlarmManager::class.java) ?: return
            alarmManager.cancel(resetPendingIntent(context, appWidgetId))
        }

        private fun resetPendingIntent(context: Context, appWidgetId: Int): PendingIntent {
            val intent = Intent(context, DeviceWakeWidgetProvider::class.java).apply {
                action = ACTION_RESET_STATUS
                data = Uri.parse("wolwidget://reset/$appWidgetId")
                putExtra(EXTRA_APP_WIDGET_ID, appWidgetId)
            }
            return PendingIntent.getBroadcast(
                context,
                appWidgetId,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }

        fun isActiveWidget(context: Context, appWidgetId: Int): Boolean {
            if (appWidgetId == AppWidgetManager.INVALID_APPWIDGET_ID) return false
            val provider = AppWidgetManager.getInstance(context).getAppWidgetInfo(appWidgetId)?.provider
                ?: return false
            return provider.packageName == context.packageName &&
                provider.className in WIDGET_PROVIDER_CLASSES
        }

        private fun readGlobalFullMode(context: Context): Boolean = try {
            val settingsFile = File(context.filesDir, "wol_data/settings.json")
            settingsFile.isFile && JSONObject(settingsFile.readText()).optBoolean("syncArpWithWake", false)
        } catch (_: Exception) {
            false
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
            return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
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
        private val ISO_TIMESTAMP_REGEX =
            Regex("""^(\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2})(?:\.(\d+))?(Z|[+-]\d{2}:?\d{2})?$""")

        private fun deviceKey(id: Int) = "device_$id"
        private fun showHostKey(id: Int) = "show_host_$id"
        private fun wakeTokenKey(id: Int) = "wake_token_$id"
        private fun statusKey(id: Int) = "status_$id"
        private fun statusTimeKey(id: Int) = "status_time_$id"
        private fun fullModeKey(id: Int) = "full_mode_$id"
        private fun showBackgroundKey(id: Int) = "show_background_$id"
        private fun backgroundOpacityKey(id: Int) = "background_opacity_$id"
    }
}
