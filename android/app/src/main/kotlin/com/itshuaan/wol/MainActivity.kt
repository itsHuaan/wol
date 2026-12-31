package com.itshuaan.wol

import android.content.Intent
import android.net.Uri
import android.os.Bundle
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
    private var pendingDeviceFileResult: MethodChannel.Result? = null
    private var pendingDeviceExportJson: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (!updateFilesCleanedForProcess) {
            cleanupUpdateFiles()
            updateFilesCleanedForProcess = true
        }
    }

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
                        "exportDevices" -> {
                            val json = call.argument<String>("json")
                                ?: throw IllegalArgumentException("Device export data is missing")
                            beginDeviceFileRequest(result, json, REQUEST_EXPORT_DEVICES)
                        }
                        "importDevices" -> {
                            beginDeviceFileRequest(result, null, REQUEST_IMPORT_DEVICES)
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

    @Deprecated("Deprecated in Android SDK; kept for ACTION_OPEN_DOCUMENT compatibility")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != REQUEST_EXPORT_DEVICES && requestCode != REQUEST_IMPORT_DEVICES) {
            return
        }

        val result = pendingDeviceFileResult ?: return
        val exportJson = pendingDeviceExportJson
        pendingDeviceFileResult = null
        pendingDeviceExportJson = null

        if (resultCode != RESULT_OK) {
            result.success(if (requestCode == REQUEST_EXPORT_DEVICES) false else null)
            return
        }

        try {
            val uri = data?.data ?: throw IllegalArgumentException("No file was selected")
            if (requestCode == REQUEST_EXPORT_DEVICES) {
                val json = exportJson ?: throw IllegalStateException("Device export data was lost")
                val output = contentResolver.openOutputStream(uri, "wt")
                    ?: throw IllegalStateException("Could not open the selected file")
                output.use { it.write(json.toByteArray(Charsets.UTF_8)) }
                result.success(true)
            } else {
                val input = contentResolver.openInputStream(uri)
                    ?: throw IllegalStateException("Could not open the selected file")
                val json = input.bufferedReader(Charsets.UTF_8).use { it.readText() }
                result.success(json)
            }
        } catch (error: Exception) {
            result.error("DEVICE_FILE_ERROR", error.message, null)
        }
    }

    private fun beginDeviceFileRequest(
        result: MethodChannel.Result,
        exportJson: String?,
        requestCode: Int,
    ) {
        if (pendingDeviceFileResult != null) {
            throw IllegalStateException("Another device file request is already open")
        }

        val intent = if (requestCode == REQUEST_EXPORT_DEVICES) {
            Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                addCategory(Intent.CATEGORY_OPENABLE)
                type = "application/json"
                putExtra(Intent.EXTRA_TITLE, "wol-devices.json")
                addFlags(Intent.FLAG_GRANT_WRITE_URI_PERMISSION)
            }
        } else {
            Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                addCategory(Intent.CATEGORY_OPENABLE)
                type = "application/json"
                putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("application/json", "text/json", "text/plain"))
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
        }

        pendingDeviceFileResult = result
        pendingDeviceExportJson = exportJson
        try {
            startActivityForResult(intent, requestCode)
        } catch (error: Exception) {
            pendingDeviceFileResult = null
            pendingDeviceExportJson = null
            throw error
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
        val updatesDirectories = listOf(
            File(filesDir, "updates").canonicalFile,
            File(cacheDir, "updates").canonicalFile,
        )
        if (updatesDirectories.none {
                apkFile.path.startsWith(it.path + File.separator)
            } ||
            !apkFile.isFile || apkFile.length() == 0L
        ) {
            throw IllegalArgumentException("APK file is invalid")
        }
        return apkFile
    }

    @Suppress("DEPRECATION")
    private fun cleanupUpdateFiles() {
        val updatesDirectory = File(filesDir, "updates")
        if (!updatesDirectory.isDirectory) return

        val installedPackage = packageManager.getPackageInfo(packageName, 0)
        val installedVersionCode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            installedPackage.longVersionCode
        } else {
            installedPackage.versionCode.toLong()
        }

        updatesDirectory.listFiles()?.forEach { file ->
            if (!file.isFile || !file.name.endsWith(".apk", ignoreCase = true)) {
                file.deleteRecursively()
                return@forEach
            }

            val archive = packageManager.getPackageArchiveInfo(file.absolutePath, 0)
            val archiveVersionCode = if (archive == null) {
                0L
            } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                archive.longVersionCode
            } else {
                archive.versionCode.toLong()
            }
            if (archiveVersionCode <= installedVersionCode) file.delete()
        }

        if (updatesDirectory.listFiles().isNullOrEmpty()) updatesDirectory.delete()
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

    companion object {
        private var updateFilesCleanedForProcess = false
        private const val REQUEST_EXPORT_DEVICES = 7311
        private const val REQUEST_IMPORT_DEVICES = 7312
    }
}
