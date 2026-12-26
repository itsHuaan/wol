package com.itshuaan.wol

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.Intent
import android.content.res.ColorStateList
import android.os.Bundle
import android.view.Gravity
import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import android.widget.Button
import android.widget.FrameLayout
import android.widget.ImageButton
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.SeekBar
import android.widget.Switch
import android.widget.TextView
import android.widget.Toast
import androidx.core.content.ContextCompat
import androidx.core.view.ViewCompat
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat

class DeviceWakeWidgetConfigureActivity : Activity() {
    private var appWidgetId = AppWidgetManager.INVALID_APPWIDGET_ID
    private var selectedDeviceId: String? = null
    private var showHost: Boolean = true
    private var showBackground: Boolean = true
    private var backgroundOpacity: Int = 100
    private var fullMode: Boolean = false
    private var isReconfiguring: Boolean = false
    private var initialLayout: WidgetLayout = WidgetLayout.COMPACT
    private var previewLayout: WidgetLayout = WidgetLayout.COMPACT
    private var devices: List<WidgetDevice> = emptyList()

    private lateinit var rootView: View
    private lateinit var eyebrowText: TextView
    private lateinit var titleText: TextView
    private lateinit var openAppLink: TextView
    private lateinit var previewChips: LinearLayout
    private lateinit var previewStage: FrameLayout
    private lateinit var deviceList: LinearLayout
    private lateinit var emptyState: View
    private lateinit var optionsCard: View
    private lateinit var showHostSwitch: Switch
    private lateinit var backgroundCard: View
    private lateinit var backgroundToggleRow: View
    private lateinit var showBackgroundSwitch: Switch
    private lateinit var backgroundOpacitySeekBar: SeekBar
    private lateinit var backgroundOpacityLabel: TextView
    private lateinit var modeCard: View
    private lateinit var fullModeSwitch: Switch
    private lateinit var modeDescription: TextView
    private lateinit var confirmButton: Button

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        appWidgetId = intent.getIntExtra(
            AppWidgetManager.EXTRA_APPWIDGET_ID,
            AppWidgetManager.INVALID_APPWIDGET_ID,
        )
        if (!isValidWidgetId()) {
            finish()
            return
        }
        setResult(RESULT_CANCELED, resultIntent())

        val existingDeviceId = DeviceWakeWidgetProvider.currentDeviceId(this, appWidgetId)
        isReconfiguring = existingDeviceId != null
        selectedDeviceId = existingDeviceId
        showHost = DeviceWakeWidgetProvider.shouldShowHost(this, appWidgetId)
        showBackground = DeviceWakeWidgetProvider.shouldShowBackground(this, appWidgetId)
        backgroundOpacity = DeviceWakeWidgetProvider.backgroundOpacity(this, appWidgetId)
        fullMode = DeviceWakeWidgetProvider.shouldUseFullMode(this, appWidgetId)
        initialLayout = DeviceWakeWidgetProvider.resolveLayout(
            AppWidgetManager.getInstance(this),
            appWidgetId,
        )
        previewLayout = initialLayout

        setupUi()
        loadDevices()
    }

    override fun onResume() {
        super.onResume()
        if (::rootView.isInitialized) loadDevices()
    }

    private fun isValidWidgetId(): Boolean {
        if (appWidgetId == AppWidgetManager.INVALID_APPWIDGET_ID) return false
        return DeviceWakeWidgetProvider.isActiveWidget(this, appWidgetId)
    }

    private fun setupUi() {
        setContentView(R.layout.activity_device_wake_widget_configure)
        rootView = findViewById(R.id.config_root)
        eyebrowText = findViewById(R.id.config_eyebrow)
        titleText = findViewById(R.id.config_title)
        openAppLink = findViewById(R.id.config_open_app_link)
        previewChips = findViewById(R.id.config_preview_chips)
        previewStage = findViewById(R.id.config_preview_stage)
        deviceList = findViewById(R.id.config_device_list)
        emptyState = findViewById(R.id.config_empty_state)
        optionsCard = findViewById(R.id.config_options_card)
        showHostSwitch = findViewById(R.id.config_show_host_switch)
        backgroundCard = findViewById(R.id.config_background_card)
        backgroundToggleRow = findViewById(R.id.config_background_toggle_row)
        showBackgroundSwitch = findViewById(R.id.config_show_background_switch)
        backgroundOpacitySeekBar = findViewById(R.id.config_background_opacity_seekbar)
        backgroundOpacityLabel = findViewById(R.id.config_background_opacity_label)
        modeCard = findViewById(R.id.config_mode_card)
        fullModeSwitch = findViewById(R.id.config_full_mode_switch)
        modeDescription = findViewById(R.id.config_mode_description)
        confirmButton = findViewById(R.id.config_confirm_button)

        val isDark = (resources.configuration.uiMode and 0x30) == 0x20
        WindowCompat.setDecorFitsSystemWindows(window, false)
        WindowInsetsControllerCompat(window, window.decorView).apply {
            isAppearanceLightStatusBars = !isDark
            isAppearanceLightNavigationBars = !isDark
        }
        val bgColor = ContextCompat.getColor(this, R.color.widget_config_background)
        @Suppress("DEPRECATION")
        window.statusBarColor = bgColor
        @Suppress("DEPRECATION")
        window.navigationBarColor = bgColor

        ViewCompat.setOnApplyWindowInsetsListener(rootView) { view, insets ->
            val systemBars = insets.getInsets(WindowInsetsCompat.Type.systemBars())
            view.setPadding(0, systemBars.top, 0, systemBars.bottom)
            insets
        }

        if (isReconfiguring) {
            eyebrowText.text = "EDIT WIDGET"
            titleText.text = "Switch device"
            confirmButton.text = "Save changes"
        } else {
            eyebrowText.text = "HOME WIDGET"
            titleText.text = "Choose a device"
            confirmButton.text = "Add widget"
        }

        findViewById<ImageButton>(R.id.config_back_button).setOnClickListener {
            finish()
        }
        val openWol = View.OnClickListener {
            packageManager.getLaunchIntentForPackage(packageName)?.let(::startActivity)
        }
        openAppLink.setOnClickListener(openWol)
        findViewById<Button>(R.id.config_empty_open_button).setOnClickListener(openWol)

        showHostSwitch.isChecked = showHost
        optionsCard.setOnClickListener {
            showHost = !showHost
            showHostSwitch.isChecked = showHost
            renderPreview()
        }
        fullModeSwitch.isChecked = fullMode
        renderModeDescription()
        modeCard.setOnClickListener {
            fullMode = !fullMode
            fullModeSwitch.isChecked = fullMode
            renderModeDescription()
        }

        showBackgroundSwitch.isChecked = showBackground
        backgroundOpacitySeekBar.max = 100
        backgroundOpacitySeekBar.progress = backgroundOpacity
        backgroundOpacitySeekBar.isEnabled = showBackground
        backgroundOpacityLabel.text = "$backgroundOpacity%"
        backgroundToggleRow.setOnClickListener {
            showBackground = !showBackground
            showBackgroundSwitch.isChecked = showBackground
            backgroundOpacitySeekBar.isEnabled = showBackground
            updatePreviewBackground()
        }
        backgroundOpacitySeekBar.setOnSeekBarChangeListener(
            object : SeekBar.OnSeekBarChangeListener {
                override fun onProgressChanged(
                    seekBar: SeekBar?,
                    progress: Int,
                    fromUser: Boolean,
                ) {
                    backgroundOpacity = progress
                    backgroundOpacityLabel.text = "$progress%"
                    updatePreviewBackground()
                }

                override fun onStartTrackingTouch(seekBar: SeekBar?) = Unit

                override fun onStopTrackingTouch(seekBar: SeekBar?) = Unit
            },
        )

        confirmButton.setOnClickListener { confirmSelection() }
        renderPreviewChips()
    }

    private fun loadDevices() {
        devices = DeviceWakeWidgetProvider.readDevices(this)
        if (selectedDeviceId !in devices.map { it.id }) {
            selectedDeviceId = devices.firstOrNull()?.id
        }
        renderDevices()
        renderPreview()
    }

    private fun renderPreviewChips() {
        previewChips.removeAllViews()
        val choices = buildList {
            add(WidgetLayout.SMALL to "1×1")
            add(WidgetLayout.TALL to "1×2")
            add(WidgetLayout.COMPACT to "2×1")
            add(WidgetLayout.WIDE to "4×1")
            add(WidgetLayout.SQUARE to "2×2")
            add(WidgetLayout.LARGE to "3×2")
        }

        val onPrimaryContainer = ContextCompat.getColor(this, R.color.widget_on_primary_container)
        val secondaryColor = ContextCompat.getColor(this, R.color.widget_text_secondary)

        choices.forEachIndexed { index, (layoutOption, caption) ->
            val selected = layoutOption == previewLayout
            val chip = TextView(this).apply {
                text = caption
                textSize = 11f
                includeFontPadding = false
                setPadding(dp(8), dp(5), dp(8), dp(5))
                setBackgroundResource(
                    if (selected) R.drawable.widget_config_chip_selected_bg
                    else R.drawable.widget_config_chip_bg,
                )
                setTextColor(if (selected) onPrimaryContainer else secondaryColor)
                if (selected) {
                    typeface = android.graphics.Typeface.create("sans-serif-medium", android.graphics.Typeface.NORMAL)
                }
                isClickable = true
                isFocusable = true
                setOnClickListener {
                    if (previewLayout != layoutOption) {
                        previewLayout = layoutOption
                        renderPreviewChips()
                        renderPreview()
                    }
                }
            }
            val lp = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT,
                ViewGroup.LayoutParams.WRAP_CONTENT,
            ).apply {
                if (index > 0) marginStart = dp(5)
            }
            previewChips.addView(chip, lp)
        }
    }

    private fun renderDevices() {
        deviceList.removeAllViews()
        val hasDevices = devices.isNotEmpty()
        emptyState.visibility = if (hasDevices) View.GONE else View.VISIBLE
        optionsCard.visibility = if (hasDevices) View.VISIBLE else View.GONE
        backgroundCard.visibility = if (hasDevices) View.VISIBLE else View.GONE
        modeCard.visibility = if (hasDevices) View.VISIBLE else View.GONE
        openAppLink.visibility = if (hasDevices) View.VISIBLE else View.GONE

        if (!hasDevices) {
            updateConfirmButton(enabled = false)
            return
        }

        val inflater = LayoutInflater.from(this)
        val primaryColor = ContextCompat.getColor(this, R.color.widget_primary)
        val outlineColor = ContextCompat.getColor(this, R.color.widget_outline)

        devices.forEachIndexed { index, device ->
            val selected = device.id == selectedDeviceId
            val card = inflater.inflate(R.layout.item_widget_config_device, deviceList, false)
            card.setBackgroundResource(
                if (selected) R.drawable.widget_config_card_selected_bg
                else R.drawable.widget_config_card_bg,
            )

            card.findViewById<TextView>(R.id.item_name).text = device.name
            card.findViewById<TextView>(R.id.item_scope).text = if (device.internalNetwork) "LAN" else "WAN"
            val targetText = DeviceWakeWidgetProvider.formatTarget(device, showHost = true)
            card.findViewById<TextView>(R.id.item_target).text =
                if (device.packetCount > 1) "$targetText · ${device.packetCount}×" else targetText

            val lastWake = DeviceWakeWidgetProvider.formatLastWoken(this, device.lastWokenAtMs)
            val metaParts = buildList {
                if (device.macAddress.isNotEmpty()) add(device.macAddress)
                if (lastWake != null) add("Last: $lastWake")
            }
            val metaView = card.findViewById<TextView>(R.id.item_meta)
            if (metaParts.isEmpty()) {
                metaView.visibility = View.GONE
            } else {
                metaView.visibility = View.VISIBLE
                metaView.text = metaParts.joinToString(" · ")
            }

            val check = card.findViewById<ImageView>(R.id.item_check)
            check.setImageResource(
                if (selected) R.drawable.ic_widget_check_circle else R.drawable.ic_widget_unselected,
            )
            check.imageTintList = ColorStateList.valueOf(if (selected) primaryColor else outlineColor)
            check.contentDescription = if (selected) "Selected" else "Select ${device.name}"

            card.setOnClickListener {
                if (selectedDeviceId != device.id) {
                    selectedDeviceId = device.id
                    renderDevices()
                    renderPreview()
                }
            }

            val lp = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT,
            ).apply {
                if (index < devices.lastIndex) bottomMargin = dp(10)
            }
            deviceList.addView(card, lp)
        }

        updateConfirmButton(enabled = selectedDeviceId != null)
    }

    private fun updateConfirmButton(enabled: Boolean) {
        confirmButton.isEnabled = enabled
        val textColor = ContextCompat.getColor(
            this,
            if (enabled) R.color.widget_on_primary else R.color.widget_text_tertiary,
        )
        confirmButton.setTextColor(textColor)
    }

    private fun renderModeDescription() {
        modeDescription.text = if (fullMode) {
            "Full mode · sync router port forwarding first"
        } else {
            "Magic packet only"
        }
    }

    private fun renderPreview() {
        previewStage.removeAllViews()

        val (widthDp, heightDp, stageHeightDp) = when (previewLayout) {
            WidgetLayout.SMALL -> Triple(76, 76, 120)
            WidgetLayout.TALL -> Triple(84, 140, 176)
            WidgetLayout.COMPACT -> Triple(184, 72, 116)
            WidgetLayout.WIDE -> Triple(ViewGroup.LayoutParams.MATCH_PARENT, 74, 118)
            WidgetLayout.SQUARE -> Triple(168, 138, 174)
            WidgetLayout.LARGE -> Triple(ViewGroup.LayoutParams.MATCH_PARENT, 154, 190)
        }

        previewStage.layoutParams = previewStage.layoutParams.apply {
            height = dp(stageHeightDp)
        }

        val widgetView = LayoutInflater.from(this).inflate(previewLayout.layoutRes, previewStage, false)
        val previewParams = FrameLayout.LayoutParams(
            if (widthDp == ViewGroup.LayoutParams.MATCH_PARENT) ViewGroup.LayoutParams.MATCH_PARENT else dp(widthDp),
            dp(heightDp),
            Gravity.CENTER,
        )
        bindPreviewView(widgetView, previewLayout, devices.firstOrNull { it.id == selectedDeviceId })
        previewStage.addView(widgetView, previewParams)
        updatePreviewBackground()
    }

    private fun updatePreviewBackground() {
        if (!::previewStage.isInitialized) return
        previewStage.findViewById<ImageView>(R.id.widget_background_surface)?.setImageAlpha(
            if (showBackground) backgroundOpacity * 255 / 100 else 0,
        )
    }

    private fun bindPreviewView(view: View, layout: WidgetLayout, device: WidgetDevice?) {
        val onPrimaryColor = ContextCompat.getColor(this, R.color.widget_on_primary)
        val onPrimaryContainer = ContextCompat.getColor(this, R.color.widget_on_primary_container)
        val secondaryText = ContextCompat.getColor(this, R.color.widget_text_secondary)

        val titleView = view.findViewById<TextView>(R.id.widget_title)
        val badgeView = view.findViewById<TextView>(R.id.widget_badge)
        val subtitleView = view.findViewById<TextView>(R.id.widget_subtitle)
        val targetView = view.findViewById<TextView>(R.id.widget_target)
        val metaView = view.findViewById<TextView>(R.id.widget_meta)
        val tuneIcon = view.findViewById<View>(R.id.widget_tune_icon)
        val deviceIcon = view.findViewById<ImageView>(R.id.widget_device_icon)
        val actionIcon = view.findViewById<ImageView>(R.id.widget_action_icon)
        val actionLabel = view.findViewById<TextView>(R.id.widget_action_label)
        val actionContainer = view.findViewById<View>(R.id.widget_action_container)

        deviceIcon?.setImageResource(R.drawable.ic_widget_computer_primary)

        if (device == null) {
            tuneIcon?.visibility = View.GONE
            val isPill = layout == WidgetLayout.SQUARE || layout == WidgetLayout.LARGE
            actionContainer?.setBackgroundResource(
                if (isPill) R.drawable.device_wake_widget_button_pill_tonal
                else R.drawable.device_wake_widget_button_circle_tonal,
            )
            actionIcon?.setImageResource(R.drawable.ic_widget_settings_tonal)
            titleView?.text = if (layout == WidgetLayout.SMALL) "Set up" else "Your device"
            badgeView?.text = "SETUP"
            badgeView?.setBackgroundResource(R.drawable.device_wake_widget_badge_pill_neutral)
            badgeView?.setTextColor(secondaryText)
            subtitleView?.text = "Tap to choose"
            targetView?.text = "No device linked"
            metaView?.text = ""
            actionLabel?.text = if (layout == WidgetLayout.SQUARE) "Select" else "Choose device"
            actionLabel?.setTextColor(onPrimaryContainer)
            return
        }

        tuneIcon?.visibility = View.VISIBLE
        val scope = if (device.internalNetwork) "LAN" else "WAN"
        val targetDisplay = DeviceWakeWidgetProvider.formatTarget(device, showHost)
        val lastWake = DeviceWakeWidgetProvider.formatLastWoken(this, device.lastWokenAtMs)

        titleView?.text = device.name
        badgeView?.text = scope
        badgeView?.setBackgroundResource(R.drawable.device_wake_widget_badge_pill)
        badgeView?.setTextColor(onPrimaryContainer)
        actionIcon?.setImageResource(R.drawable.ic_widget_power_on_primary)

        if (layout == WidgetLayout.LARGE) {
            targetView?.text = if (device.packetCount > 1) {
                "$targetDisplay · ${device.packetCount}×"
            } else {
                targetDisplay
            }
            subtitleView?.text = "Ready to wake"
            metaView?.text = if (lastWake != null) "Last: $lastWake" else "Not sent yet"
            actionLabel?.text = "Wake device"
        } else {
            val idleSubtitle = when {
                layout == WidgetLayout.WIDE && lastWake != null -> "$targetDisplay · $lastWake"
                !showHost && lastWake != null -> lastWake
                else -> targetDisplay
            }
            subtitleView?.text = idleSubtitle
            actionLabel?.text = "Wake"
        }
        actionLabel?.setTextColor(onPrimaryColor)
    }

    private fun confirmSelection() {
        val deviceId = selectedDeviceId ?: return
        if (!DeviceWakeWidgetProvider.saveConfiguration(
                this,
                appWidgetId,
                deviceId,
                showHost,
                fullMode,
                showBackground,
                backgroundOpacity,
            )
        ) {
            Toast.makeText(this, "That device is no longer saved. Refreshing list.", Toast.LENGTH_SHORT).show()
            loadDevices()
            return
        }
        DeviceWakeWidgetProvider.updateWidget(
            this,
            AppWidgetManager.getInstance(this),
            appWidgetId,
        )
        setResult(RESULT_OK, resultIntent())
        finish()
    }

    private fun resultIntent() = Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId)

    private fun dp(value: Int) = (value * resources.displayMetrics.density).toInt()
}
