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
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.itshuaan.wol/storage")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "getFilesDir" -> result.success(applicationContext.filesDir.absolutePath)
                        "getCacheDir" -> result.success(applicationContext.cacheDir.absolutePath)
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
                            val path = call.argument<String>("path")
                                ?: throw IllegalArgumentException("APK path is missing")
                            val apkFile = File(path).canonicalFile
                            val updatesDirectory = File(cacheDir, "updates").canonicalFile
                            if (!apkFile.path.startsWith(updatesDirectory.path + File.separator) ||
                                !apkFile.isFile || apkFile.length() == 0L
                            ) {
                                throw IllegalArgumentException("APK file is invalid")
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
    }
}
