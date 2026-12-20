package com.itshuaan.wol

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private var widgetWakeChannel: MethodChannel? = null
    private var pendingWidgetWakeDeviceId: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        captureWidgetWakeRequest(intent)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.itshuaan.wol/storage")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "getFilesDir" -> result.success(applicationContext.filesDir.absolutePath)
                        "getCacheDir" -> result.success(applicationContext.cacheDir.absolutePath)
                        "verifyReleaseManifest" -> {
                            val manifest = call.argument<ByteArray>("manifest")
                                ?: throw IllegalArgumentException("Release manifest is missing")
                            val signature = call.argument<ByteArray>("signature")
                                ?: throw IllegalArgumentException("Release signature is missing")
                            result.success(
                                ReleaseArtifactVerifier.verifyReleaseManifest(
                                    applicationContext,
                                    manifest,
                                    signature,
                                ),
                            )
                        }
                        "verifyUpdateApk" -> {
                            val apkFile = validatedUpdateApk(call.argument("path"))
                            result.success(verifyUpdateApk(apkFile, call))
                        }
                        "refreshDeviceWidgets" -> {
                            DeviceWakeWidgetProvider.updateAll(applicationContext)
                            result.success(null)
                        }
                        "getAppInfo" -> {
                            @Suppress("DEPRECATION")
                            val packageInfo = packageManager.getPackageInfo(packageName, 0)
                            @Suppress("DEPRECATION")
                            val versionCode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                                packageInfo.longVersionCode
                            } else {
                                packageInfo.versionCode.toLong()
                            }
                            result.success(
                                mapOf(
                                    "versionName" to (packageInfo.versionName ?: "0.0.0"),
                                    "versionCode" to versionCode,
                                ),
                            )
                        }
                        "canInstallPackages" -> result.success(
                            Build.VERSION.SDK_INT < Build.VERSION_CODES.O ||
                                packageManager.canRequestPackageInstalls(),
                        )
                        "openInstallPermissionSettings" -> {
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                val intent = Intent(
                                    Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                    Uri.parse("package:$packageName"),
                                )
                                startActivity(intent)
                            }
                            result.success(null)
                        }
                        "installApk" -> {
                            val apkFile = validatedUpdateApk(call.argument("path"))
                            if (!verifyUpdateApk(apkFile, call)) {
                                throw SecurityException("APK release verification failed")
                            }
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                                !packageManager.canRequestPackageInstalls()
                            ) {
                                result.success(false)
                            } else {
                                val apkUri = FileProvider.getUriForFile(
                                    this,
                                    "$packageName.fileprovider",
                                    apkFile,
                                )
                                val installIntent = Intent(Intent.ACTION_INSTALL_PACKAGE).apply {
                                    setDataAndType(apkUri, "application/vnd.android.package-archive")
                                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                }
                                startActivity(installIntent)
                                result.success(true)
                            }
                        }
                        else -> result.notImplemented()
                    }
                } catch (error: Exception) {
                    result.error("APP_UPDATE_ERROR", error.message, null)
                }
            }

        widgetWakeChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.itshuaan.wol/widget_wake",
        ).also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "consumeWakeRequest" -> {
                        result.success(pendingWidgetWakeDeviceId)
                        pendingWidgetWakeDeviceId = null
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (captureWidgetWakeRequest(intent)) {
            widgetWakeChannel?.invokeMethod("wakeRequestAvailable", null)
        }
    }

    private fun captureWidgetWakeRequest(intent: Intent?): Boolean {
        if (intent?.action != DeviceWakeWidgetProvider.ACTION_WAKE_DEVICE) return false
        val deviceId = intent.getStringExtra(DeviceWakeWidgetProvider.EXTRA_DEVICE_ID)
        val isValidRequest = DeviceWakeWidgetProvider.isValidWakeRequest(
            applicationContext,
            intent.getIntExtra(
                DeviceWakeWidgetProvider.EXTRA_APP_WIDGET_ID,
                android.appwidget.AppWidgetManager.INVALID_APPWIDGET_ID,
            ),
            deviceId,
            intent.getStringExtra(DeviceWakeWidgetProvider.EXTRA_WAKE_TOKEN),
        )
        setIntent(Intent(intent).apply {
            action = null
            removeExtra(DeviceWakeWidgetProvider.EXTRA_APP_WIDGET_ID)
            removeExtra(DeviceWakeWidgetProvider.EXTRA_DEVICE_ID)
            removeExtra(DeviceWakeWidgetProvider.EXTRA_WAKE_TOKEN)
        })
        pendingWidgetWakeDeviceId = deviceId.takeIf { isValidRequest }
        return isValidRequest
    }

    private fun validatedUpdateApk(path: String?): File {
        if (path.isNullOrBlank()) throw IllegalArgumentException("APK path is missing")
        val apkFile = File(path).canonicalFile
        val updatesDirectory = File(cacheDir, "updates").canonicalFile
        if (!apkFile.path.startsWith(updatesDirectory.path + File.separator) ||
            !apkFile.isFile || apkFile.length() == 0L
        ) {
            throw IllegalArgumentException("APK file is invalid")
        }
        return apkFile
    }

    private fun verifyUpdateApk(apkFile: File, call: io.flutter.plugin.common.MethodCall): Boolean {
        val expectedSha256 = call.argument<String>("sha256") ?: return false
        val expectedVersion = call.argument<String>("version") ?: return false
        val expectedVersionCode = call.argument<Number>("versionCode")?.toLong() ?: return false
        return ReleaseArtifactVerifier.verifyUpdateApk(
            applicationContext,
            apkFile,
            expectedSha256,
            expectedVersion,
            expectedVersionCode,
        )
    }
}
