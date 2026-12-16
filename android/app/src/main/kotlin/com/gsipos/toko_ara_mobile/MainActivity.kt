package com.gsipos.toko_ara_mobile

import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.view.WindowManager
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.net.HttpURLConnection
import java.net.URL
import java.security.MessageDigest
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val channelName = "com.gsipos.toko_ara_mobile/updater"
    private val executor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    private fun isTrustedUpdateUrl(rawUrl: String): Boolean {
        return try {
            val uri = URL(rawUrl)
            val host = uri.host.lowercase()
            uri.protocol.equals("https", ignoreCase = true) &&
                (host == "adinnugraha.site" || host.endsWith(".adinnugraha.site"))
        } catch (_: Exception) {
            false
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "setScreenSecure" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    mainHandler.post {
                        if (enabled) {
                            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        } else {
                            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        }
                        result.success(true)
                    }
                }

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
                    val expectedSha256 = call.argument<String>("sha256")?.trim()?.lowercase()
                    if (apkUrl.isNullOrBlank() || !isTrustedUpdateUrl(apkUrl)) {
                        result.error("UNTRUSTED_URL", "Sumber update ditolak: wajib HTTPS resmi adinnugraha.site", null)
                        return@setMethodCallHandler
                    }
                    executor.execute {
                        val updatesDir = File(cacheDir, "updates")
                        val apkFile = File(updatesDir, "tokoara-update.apk")
                        try {
                            if (!updatesDir.exists()) updatesDir.mkdirs()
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
                            val digest = MessageDigest.getInstance("SHA-256")

                            conn.inputStream.use { input ->
                                FileOutputStream(apkFile).use { output ->
                                    val buffer = ByteArray(16 * 1024)
                                    while (true) {
                                        val read = input.read(buffer)
                                        if (read == -1) break
                                        output.write(buffer, 0, read)
                                        digest.update(buffer, 0, read)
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

                            // Verifikasi integritas SHA-256 file APK sebelum instalasi
                            if (!expectedSha256.isNullOrBlank()) {
                                val actualSha256 = digest.digest().joinToString("") { "%02x".format(it) }
                                if (actualSha256 != expectedSha256) {
                                    apkFile.delete()
                                    throw SecurityException("Verifikasi keamanan SHA-256 APK gagal! File dibatalkan.")
                                }
                            }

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
                            if (apkFile.exists()) apkFile.delete()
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
