package com.gsipos.toko_ara_mobile

import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val channelName = "com.gsipos.toko_ara_mobile/updater"
    private val executor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "getAppVersion" -> {
                    try {
                        val pkgInfo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            packageManager.getPackageInfo(packageName, PackageManager.PackageInfoFlags.of(0))
                        } else {
                            @Suppress("DEPRECATION")
                            packageManager.getPackageInfo(packageName, 0)
                        }
                        val versionCode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                            pkgInfo.longVersionCode.toInt()
                        } else {
                            @Suppress("DEPRECATION")
                            pkgInfo.versionCode
                        }
                        result.success(
                            mapOf(
                                "versionName" to (pkgInfo.versionName ?: "1.0.0"),
                                "versionCode" to versionCode
                            )
                        )
                    } catch (e: Exception) {
                        result.error("VERSION_ERR", e.message, null)
                    }
                }

                "downloadAndInstallApk" -> {
                    val apkUrl = call.argument<String>("url")
                    if (apkUrl.isNullOrBlank()) {
                        result.error("INVALID_URL", "URL APK kosong", null)
                        return@setMethodCallHandler
                    }
                    executor.execute {
                        try {
                            val updatesDir = File(cacheDir, "updates")
                            if (!updatesDir.exists()) updatesDir.mkdirs()
                            val apkFile = File(updatesDir, "tokoara-update.apk")
                            if (apkFile.exists()) apkFile.delete()

                            val conn = (URL(apkUrl).openConnection() as HttpURLConnection).apply {
                                connectTimeout = 15000
                                readTimeout = 60000
                                instanceFollowRedirects = true
                                requestMethod = "GET"
                            }
                            conn.connect()
                            if (conn.responseCode !in 200..299) {
                                throw RuntimeException("HTTP ${conn.responseCode}")
                            }

                            val totalBytes = conn.contentLengthLong
                            var downloaded = 0L
                            var lastPercent = -1

                            conn.inputStream.use { input ->
                                FileOutputStream(apkFile).use { output ->
                                    val buffer = ByteArray(16 * 1024)
                                    while (true) {
                                        val read = input.read(buffer)
                                        if (read == -1) break
                                        output.write(buffer, 0, read)
                                        downloaded += read
                                        if (totalBytes > 0) {
                                            val pct = ((downloaded * 100) / totalBytes).toInt().coerceIn(0, 100)
                                            if (pct != lastPercent) {
                                                lastPercent = pct
                                                mainHandler.post {
                                                    channel.invokeMethod("onDownloadProgress", pct)
                                                }
                                            }
                                        }
                                    }
                                    output.flush()
                                }
                            }
                            conn.disconnect()

                            val uri = FileProvider.getUriForFile(
                                this,
                                "$packageName.fileprovider",
                                apkFile
                            )
                            val installIntent = Intent(Intent.ACTION_VIEW).apply {
                                setDataAndType(uri, "application/vnd.android.package-archive")
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            mainHandler.post {
                                startActivity(installIntent)
                                result.success(true)
                            }
                        } catch (e: Exception) {
                            mainHandler.post {
                                result.error("UPDATE_FAILED", e.message ?: "Gagal mengunduh update", null)
                            }
                        }
                    }
                }

                else -> result.notImplemented()
            }
        }
    }
}
