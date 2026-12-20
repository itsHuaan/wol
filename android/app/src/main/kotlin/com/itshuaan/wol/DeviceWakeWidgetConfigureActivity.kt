package com.itshuaan.wol

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Intent
import android.os.Bundle
import android.view.Gravity
import android.view.ViewGroup
import android.widget.ArrayAdapter
import android.widget.Button
import android.widget.LinearLayout
import android.widget.Spinner
import android.widget.TextView

class DeviceWakeWidgetConfigureActivity : Activity() {
    private var appWidgetId = AppWidgetManager.INVALID_APPWIDGET_ID

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        appWidgetId = intent.getIntExtra(
            AppWidgetManager.EXTRA_APPWIDGET_ID,
            AppWidgetManager.INVALID_APPWIDGET_ID,
        )
        if (appWidgetId == AppWidgetManager.INVALID_APPWIDGET_ID) {
            finish()
            return
        }

        val widgetProvider = ComponentName(this, DeviceWakeWidgetProvider::class.java)
        val configuredProvider = AppWidgetManager.getInstance(this)
            .getAppWidgetInfo(appWidgetId)?.provider
        if (configuredProvider != widgetProvider) {
            finish()
            return
        }
        setResult(RESULT_CANCELED, resultIntent())

        val devices = DeviceWakeWidgetProvider.readDevices(this)
        val content = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(24), dp(16), dp(24), dp(24))
        }

        content.addView(TextView(this).apply {
            text = "Choose a computer"
            textSize = 22f
            setTextColor(0xFF18191B.toInt())
        })
        content.addView(TextView(this).apply {
            text = "This widget will send a wake request to the selected device."
            textSize = 14f
            setTextColor(0xFF62666C.toInt())
            setPadding(0, dp(8), 0, dp(20))
        })

        if (devices.isEmpty()) {
            content.addView(TextView(this).apply {
                text = "No saved computers yet. Add one in WoL first."
                textSize = 15f
                setTextColor(0xFF35383C.toInt())
                setPadding(0, dp(8), 0, dp(20))
            })
            content.addView(Button(this).apply {
                text = "Open WoL"
                setOnClickListener {
                    packageManager.getLaunchIntentForPackage(packageName)?.let {
                        startActivity(it)
                    }
                    finish()
                }
            }, matchWidth())
        } else {
            val spinner = Spinner(this)
            val adapter = ArrayAdapter(
                this,
                android.R.layout.simple_spinner_item,
                devices.map { it.name },
            ).apply {
                setDropDownViewResource(android.R.layout.simple_spinner_dropdown_item)
            }
            spinner.adapter = adapter
            content.addView(spinner, matchWidth())
            content.addView(Button(this).apply {
                text = "Add widget"
                setOnClickListener {
                    val selectedDevice = devices[spinner.selectedItemPosition]
                    DeviceWakeWidgetProvider.saveDeviceId(
                        this@DeviceWakeWidgetConfigureActivity,
                        appWidgetId,
                        selectedDevice.id,
                    )
                    DeviceWakeWidgetProvider.updateWidget(
                        this@DeviceWakeWidgetConfigureActivity,
                        AppWidgetManager.getInstance(this@DeviceWakeWidgetConfigureActivity),
                        appWidgetId,
                    )
                    setResult(RESULT_OK, resultIntent())
                    finish()
                }
            }, matchWidth())
        }

        setContentView(content)
    }

    private fun resultIntent() = Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId)

    private fun matchWidth() = LinearLayout.LayoutParams(
        ViewGroup.LayoutParams.MATCH_PARENT,
        ViewGroup.LayoutParams.WRAP_CONTENT,
    ).apply { topMargin = dp(14) }

    private fun dp(value: Int) = (value * resources.displayMetrics.density).toInt()
}
