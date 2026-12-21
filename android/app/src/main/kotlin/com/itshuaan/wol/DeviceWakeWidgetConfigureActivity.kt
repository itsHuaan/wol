package com.itshuaan.wol

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Intent
import android.content.res.ColorStateList
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Bundle
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.widget.Button
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import androidx.core.content.ContextCompat
import androidx.core.view.ViewCompat
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat

class DeviceWakeWidgetConfigureActivity : Activity() {
    private var appWidgetId = AppWidgetManager.INVALID_APPWIDGET_ID
    private var selectedDeviceId: String? = null
    private var devices: List<WidgetDevice> = emptyList()
    private lateinit var content: LinearLayout
    private lateinit var list: LinearLayout
    private lateinit var confirmButton: Button
    private lateinit var preview: LinearLayout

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
        selectedDeviceId = DeviceWakeWidgetProvider.currentDeviceId(this, appWidgetId)
        buildScreen()
        loadDevices()
    }

    override fun onResume() {
        super.onResume()
        if (::content.isInitialized) loadDevices()
    }

    private fun isValidWidgetId(): Boolean {
        if (appWidgetId == AppWidgetManager.INVALID_APPWIDGET_ID) return false
        val provider = ComponentName(this, DeviceWakeWidgetProvider::class.java)
        return AppWidgetManager.getInstance(this).getAppWidgetInfo(appWidgetId)?.provider == provider
    }

    private fun buildScreen() {
        val colors = ConfigColors(this)
        WindowCompat.setDecorFitsSystemWindows(window, false)
        WindowInsetsControllerCompat(window, window.decorView).apply {
            isAppearanceLightStatusBars = !colors.isDark
            isAppearanceLightNavigationBars = !colors.isDark
        }
        window.statusBarColor = colors.background
        window.navigationBarColor = colors.surface

        content = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(colors.background)
        }
        ViewCompat.setOnApplyWindowInsetsListener(content) { view, insets ->
            val systemBars = insets.getInsets(WindowInsetsCompat.Type.systemBars())
            view.setPadding(0, systemBars.top, 0, systemBars.bottom)
            insets
        }

        val scroll = ScrollView(this).apply {
            clipToPadding = false
            isFillViewport = true
            setPadding(dp(22), dp(20), dp(22), dp(8))
        }
        val page = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
        }
        scroll.addView(page, ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT)

        val headerRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }
        val brandIcon = FrameLayout(this).apply {
            background = rounded(colors.primaryContainer, 18)
            addView(ImageView(this@DeviceWakeWidgetConfigureActivity).apply {
                setImageResource(R.drawable.ic_widget_power)
                imageTintList = ColorStateList.valueOf(colors.primary)
                scaleType = ImageView.ScaleType.CENTER_INSIDE
                contentDescription = null
            }, FrameLayout.LayoutParams(dp(25), dp(25), Gravity.CENTER))
        }
        headerRow.addView(brandIcon, LinearLayout.LayoutParams(dp(48), dp(48)))
        val headerText = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(13), 0, 0, 0)
        }
        headerText.addView(label("WoL home widget", 13f, colors.secondaryText, Typeface.BOLD))
        headerText.addView(label("Choose what this widget wakes", 16f, colors.text, Typeface.BOLD).apply {
            setPadding(0, dp(2), 0, 0)
        })
        headerRow.addView(headerText, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))
        page.addView(headerRow)
        page.addView(label(
            "Select a saved device. Its current destination and wake settings stay in sync with WoL.",
            14f,
            colors.secondaryText,
            Typeface.NORMAL,
        ).apply { setPadding(0, dp(14), 0, dp(20)) })

        page.addView(label("YOUR DEVICES", 11f, colors.secondaryText, Typeface.BOLD).apply {
            letterSpacing = 0.08f
            setPadding(dp(2), 0, 0, dp(8))
        })
        list = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        page.addView(list)

        page.addView(label("PREVIEW", 11f, colors.secondaryText, Typeface.BOLD).apply {
            letterSpacing = 0.08f
            setPadding(dp(2), dp(20), 0, dp(8))
        })
        preview = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            background = rounded(colors.surface, 22)
            setPadding(dp(15), dp(14), dp(15), dp(14))
            elevation = dp(1).toFloat()
        }
        page.addView(preview, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, dp(126)))
        page.addView(label("You can resize the widget any time after adding it.", 12f, colors.secondaryText).apply {
            setPadding(dp(2), dp(10), 0, dp(14))
        })

        content.addView(scroll, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f))
        confirmButton = Button(this).apply {
            text = "Add widget"
            isAllCaps = false
            textSize = 15f
            typeface = Typeface.create("sans-serif-medium", Typeface.NORMAL)
            setTextColor(colors.onPrimary)
            background = rounded(colors.primary, 18)
            minHeight = dp(52)
            setPadding(dp(18), 0, dp(18), 0)
            setOnClickListener { confirmSelection() }
        }
        content.addView(confirmButton, LinearLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT,
            dp(56),
        ).apply { setMargins(dp(22), dp(10), dp(22), dp(16)) })
        setContentView(content)
    }

    private fun loadDevices() {
        devices = DeviceWakeWidgetProvider.readDevices(this)
        if (selectedDeviceId !in devices.map { it.id }) selectedDeviceId = devices.firstOrNull()?.id
        renderDevices()
        renderPreview()
    }

    private fun renderDevices() {
        val colors = ConfigColors(this)
        list.removeAllViews()
        if (devices.isEmpty()) {
            val empty = LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL
                gravity = Gravity.CENTER
                background = rounded(colors.surface, 22)
                setPadding(dp(22), dp(24), dp(22), dp(22))
            }
            empty.addView(ImageView(this).apply {
                setImageResource(R.drawable.ic_widget_computer)
                imageTintList = ColorStateList.valueOf(colors.secondaryText)
                contentDescription = null
            }, LinearLayout.LayoutParams(dp(40), dp(40)))
            empty.addView(label("No saved devices yet", 17f, colors.text, Typeface.BOLD).apply {
                gravity = Gravity.CENTER
                setPadding(0, dp(10), 0, dp(4))
            })
            empty.addView(label("Add a computer in WoL, then come back here to finish setup.", 13f, colors.secondaryText).apply {
                gravity = Gravity.CENTER
            })
            val openButton = Button(this).apply {
                text = "Open WoL"
                isAllCaps = false
                setOnClickListener {
                    packageManager.getLaunchIntentForPackage(packageName)?.let(::startActivity)
                }
            }
            empty.addView(openButton, LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                dp(48),
            ).apply { topMargin = dp(14) })
            list.addView(empty)
            confirmButton.isEnabled = false
            confirmButton.alpha = 0.55f
            return
        }

        devices.forEach { device ->
            val selected = device.id == selectedDeviceId
            val borderColor = if (selected) colors.primary else colors.outline
            val card = LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                gravity = Gravity.CENTER_VERTICAL
                background = rounded(colors.surface, 18, borderColor, if (selected) dp(2) else dp(1))
                setPadding(dp(13), dp(12), dp(13), dp(12))
                isClickable = true
                isFocusable = true
                setOnClickListener {
                    selectedDeviceId = device.id
                    renderDevices()
                    renderPreview()
                }
            }
            val iconBox = FrameLayout(this).apply {
                background = rounded(colors.primaryContainer, 14)
                addView(ImageView(this@DeviceWakeWidgetConfigureActivity).apply {
                    setImageResource(R.drawable.ic_widget_computer)
                    imageTintList = ColorStateList.valueOf(colors.primary)
                    contentDescription = null
                }, FrameLayout.LayoutParams(dp(24), dp(24), Gravity.CENTER))
            }
            card.addView(iconBox, LinearLayout.LayoutParams(dp(42), dp(42)))

            val details = LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL
                setPadding(dp(12), 0, dp(8), 0)
            }
            details.addView(label(device.name, 15f, colors.text, Typeface.BOLD).apply { maxLines = 1; ellipsize = android.text.TextUtils.TruncateAt.END })
            val destination = "${device.host}:${device.port}"
            details.addView(label(destination, 12f, colors.secondaryText).apply {
                maxLines = 1
                ellipsize = android.text.TextUtils.TruncateAt.MIDDLE
                setPadding(0, dp(3), 0, 0)
            })
            details.addView(label(if (device.internalNetwork) "LAN destination" else "WAN destination", 11f, colors.secondaryText).apply {
                setPadding(0, dp(3), 0, 0)
            })
            card.addView(details, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))

            val selection = ImageView(this).apply {
                setImageResource(if (selected) R.drawable.ic_widget_check else R.drawable.ic_widget_unselected)
                imageTintList = ColorStateList.valueOf(if (selected) colors.primary else colors.outline)
                contentDescription = if (selected) "Selected" else "Select ${device.name}"
            }
            card.addView(selection, LinearLayout.LayoutParams(dp(22), dp(22)))
            list.addView(card, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT).apply {
                bottomMargin = dp(9)
            })
        }
        confirmButton.isEnabled = selectedDeviceId != null
        confirmButton.alpha = if (confirmButton.isEnabled) 1f else 0.55f
    }

    private fun renderPreview() {
        val colors = ConfigColors(this)
        preview.removeAllViews()
        val device = devices.firstOrNull { it.id == selectedDeviceId }
        val options = AppWidgetManager.getInstance(this).getAppWidgetOptions(appWidgetId)
        val widthDp = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 72)
        val heightDp = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 72)
        val isWide = widthDp >= 110
        val isLarge = isWide && heightDp >= 110
        val height = when {
            isLarge -> 180
            isWide -> 100
            else -> 160
        }
        preview.layoutParams = preview.layoutParams.apply { this.height = dp(height) }
        preview.orientation = LinearLayout.VERTICAL
        preview.gravity = if (!isWide) Gravity.CENTER else Gravity.CENTER_VERTICAL
        preview.background = rounded(if (isWide) colors.surface else colors.background, 22)

        fun computerIcon(size: Int) = FrameLayout(this).apply {
            background = rounded(colors.primaryContainer, 15)
            addView(ImageView(this@DeviceWakeWidgetConfigureActivity).apply {
                setImageResource(R.drawable.ic_widget_computer)
                imageTintList = ColorStateList.valueOf(colors.primary)
                contentDescription = null
            }, FrameLayout.LayoutParams(dp(size), dp(size), Gravity.CENTER))
        }

        fun powerButton(size: Int, wide: Boolean = false): View {
            val button = FrameLayout(this).apply {
                background = rounded(colors.primary, if (wide) 16 else size / 2)
                addView(ImageView(this@DeviceWakeWidgetConfigureActivity).apply {
                    setImageResource(R.drawable.ic_widget_power)
                    imageTintList = ColorStateList.valueOf(colors.onPrimary)
                    contentDescription = null
                }, FrameLayout.LayoutParams(dp(22), dp(22), Gravity.CENTER))
            }
            return button
        }

        val destination = device?.let {
            "${if (it.internalNetwork) "LAN" else "WAN"} · ${it.host}:${it.port}"
        } ?: "Power button and status"

        if (!isWide) {
            val tile = LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL
                gravity = Gravity.CENTER
                background = rounded(colors.surface, 20)
                setPadding(dp(12), dp(8), dp(12), dp(8))
            }
            tile.addView(computerIcon(22), LinearLayout.LayoutParams(dp(38), dp(34)))
            tile.addView(label(device?.name ?: "Your device", 11f, colors.text, Typeface.BOLD).apply {
                maxLines = 1
                ellipsize = android.text.TextUtils.TruncateAt.END
                gravity = Gravity.CENTER
                setPadding(0, dp(3), 0, dp(4))
            })
            tile.addView(powerButton(36), LinearLayout.LayoutParams(dp(36), dp(36)))
            preview.addView(tile, LinearLayout.LayoutParams(dp(116), dp(116)))
            return
        }

        val row = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }
        row.addView(computerIcon(if (isLarge) 25 else 23), LinearLayout.LayoutParams(dp(46), dp(46)))
        val details = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(12), 0, dp(9), 0)
        }
        details.addView(label(device?.name ?: "Your device", if (isLarge) 15f else 14f, colors.text, Typeface.BOLD).apply {
            maxLines = if (isLarge) 2 else 1
            ellipsize = android.text.TextUtils.TruncateAt.END
        })
        if (!isLarge) {
            details.addView(label(destination, 11f, colors.secondaryText).apply {
                maxLines = 1
                ellipsize = android.text.TextUtils.TruncateAt.END
                setPadding(0, dp(4), 0, 0)
            })
        }
        row.addView(details, LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f))
        if (!isLarge) row.addView(powerButton(46), LinearLayout.LayoutParams(dp(46), dp(46)))
        preview.addView(row)

        if (isLarge) {
            preview.addView(label("Ready to wake", 12f, colors.secondaryText).apply {
                setPadding(0, dp(8), 0, 0)
            })
            preview.addView(label(destination, 11f, colors.secondaryText).apply {
                maxLines = 1
                ellipsize = android.text.TextUtils.TruncateAt.MIDDLE
                setPadding(0, dp(3), 0, dp(10))
            })
            val largePower = LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                gravity = Gravity.CENTER
                background = rounded(colors.primary, 16)
                addView(ImageView(this@DeviceWakeWidgetConfigureActivity).apply {
                    setImageResource(R.drawable.ic_widget_power)
                    imageTintList = ColorStateList.valueOf(colors.onPrimary)
                    contentDescription = null
                }, LinearLayout.LayoutParams(dp(20), dp(20)))
                addView(label("Wake device", 13f, colors.onPrimary, Typeface.BOLD).apply {
                    setPadding(dp(8), 0, 0, 0)
                })
            }
            preview.addView(largePower, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, dp(44)))
        }
    }

    private fun confirmSelection() {
        val deviceId = selectedDeviceId ?: return
        if (!DeviceWakeWidgetProvider.saveDeviceId(this, appWidgetId, deviceId)) {
            android.widget.Toast.makeText(this, "That device is no longer saved. Refresh the list.", android.widget.Toast.LENGTH_SHORT).show()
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

    private fun label(
        value: String,
        size: Float,
        color: Int,
        style: Int = Typeface.NORMAL,
    ) = TextView(this).apply {
        text = value
        textSize = size
        setTextColor(color)
        typeface = Typeface.create("sans-serif", style)
        includeFontPadding = true
    }

    private fun rounded(color: Int, radius: Int, stroke: Int? = null, strokeWidth: Int = dp(1)) =
        GradientDrawable().apply {
            shape = GradientDrawable.RECTANGLE
            cornerRadius = dp(radius).toFloat()
            setColor(color)
            if (stroke != null) setStroke(strokeWidth, stroke)
        }

    private fun dp(value: Int) = (value * resources.displayMetrics.density).toInt()
}

private class ConfigColors(activity: Activity) {
    val background = ContextCompat.getColor(activity, R.color.widget_config_background)
    val surface = ContextCompat.getColor(activity, R.color.widget_surface)
    val primary = ContextCompat.getColor(activity, R.color.widget_primary)
    val primaryContainer = ContextCompat.getColor(activity, R.color.widget_primary_container)
    val text = ContextCompat.getColor(activity, R.color.widget_text)
    val secondaryText = ContextCompat.getColor(activity, R.color.widget_text_secondary)
    val outline = ContextCompat.getColor(activity, R.color.widget_outline)
    val onPrimary = ContextCompat.getColor(activity, R.color.widget_on_primary)
    val isDark = (activity.resources.configuration.uiMode and 0x30) == 0x20
}
