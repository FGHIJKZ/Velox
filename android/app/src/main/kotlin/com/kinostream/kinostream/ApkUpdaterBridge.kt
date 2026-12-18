package com.kinostream.kinostream

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.Executors

class ApkUpdaterBridge(
    private val activity: Activity,
    messenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

    private val mainHandler = Handler(Looper.getMainLooper())
    private val executor = Executors.newSingleThreadExecutor()

    @Volatile
    private var eventSink: EventChannel.EventSink? = null

    init {
        MethodChannel(messenger, "velox/updater").setMethodCallHandler(this)
        EventChannel(messenger, "velox/updater_progress").setStreamHandler(this)
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
    }

    override fun onCancel(arguments: Any?) {
        eventSink = null
    }

    private fun emitProgress(progress: Double, status: String) {
        mainHandler.post {
            eventSink?.success(mapOf("progress" to progress, "status" to status))
        }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "downloadAndInstall" -> {
                val url = call.argument<String>("url")
                if (url.isNullOrBlank()) {
                    result.error("ARG", "Missing url", null)
                    return
                }
                downloadAndInstall(url, result)
            }
            else -> result.notImplemented()
        }
    }

    @Suppress("DEPRECATION")
    private fun isValidCachedApk(file: File): Boolean {
        if (!file.exists() || file.length() < 1_000_000L) return false
        return try {
            activity.packageManager.getPackageArchiveInfo(file.absolutePath, 0) != null
        } catch (_: Exception) {
            false
        }
    }

    private fun launchInstaller(apkFile: File, result: MethodChannel.Result) {
        emitProgress(1.0, "installing")
        mainHandler.post {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                !activity.packageManager.canRequestPackageInstalls()
            ) {
                val permIntent = Intent(
                    Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                    Uri.parse("package:${activity.packageName}"),
                ).apply { addFlags(Intent.FLAG_ACTIVITY_NEW_TASK) }
                activity.startActivity(permIntent)
                result.success("NEED_PERMISSION")
                return@post
            }

            val uri = FileProvider.getUriForFile(
                activity,
                "${activity.packageName}.fileprovider",
                apkFile,
            )
            val installIntent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "application/vnd.android.package-archive")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            activity.startActivity(installIntent)
            result.success("INSTALLING")
        }
    }

    private fun downloadAndInstall(apkUrl: String, result: MethodChannel.Result) {
        executor.execute {
            try {
                val dir = File(activity.cacheDir, "updates").apply { mkdirs() }
                val cacheKey = apkUrl.hashCode().toUInt().toString(16)
                val apkFile = File(dir, "velox_$cacheKey.apk")

                if (isValidCachedApk(apkFile)) {
                    launchInstaller(apkFile, result)
                    return@execute
                }

                dir.listFiles()?.forEach { old ->
                    if (old.name != apkFile.name) old.delete()
                }

                emitProgress(0.02, "downloading")
                val tmpFile = File(dir, "velox_$cacheKey.tmp")
                if (tmpFile.exists()) tmpFile.delete()

                var currentUrl = apkUrl
                var conn: HttpURLConnection? = null
                var redirects = 0
                while (redirects < 5) {
                    val c = (URL(currentUrl).openConnection() as HttpURLConnection).apply {
                        connectTimeout = 15000
                        readTimeout = 60000
                        instanceFollowRedirects = true
                        setRequestProperty("User-Agent", "Velox/1.0")
                    }
                    val code = c.responseCode
                    if (code in 300..399) {
                        val loc = c.getHeaderField("Location")
                        c.disconnect()
                        if (loc.isNullOrBlank()) throw Exception("Redirect missing Location")
                        currentUrl = loc
                        redirects++
                    } else {
                        conn = c
                        break
                    }
                }
                val connection = conn ?: throw Exception("Too many redirects")
                try {
                    if (connection.responseCode != HttpURLConnection.HTTP_OK) {
                        throw Exception("HTTP ${connection.responseCode}")
                    }
                    val total = connection.contentLengthLong
                    var downloaded = 0L
                    var lastEmit = 0L

                    connection.inputStream.use { input ->
                        FileOutputStream(tmpFile).use { output ->
                            val buf = ByteArray(16384)
                            while (true) {
                                val read = input.read(buf)
                                if (read <= 0) break
                                output.write(buf, 0, read)
                                downloaded += read
                                val now = System.currentTimeMillis()
                                if (now - lastEmit >= 100 || (total > 0 && downloaded >= total)) {
                                    lastEmit = now
                                    val p = if (total > 0) {
                                        (downloaded.toDouble() / total.toDouble()).coerceIn(0.0, 1.0)
                                    } else {
                                        0.5
                                    }
                                    emitProgress(p, "downloading")
                                }
                            }
                        }
                    }
                    if (total > 0 && downloaded < total) {
                        tmpFile.delete()
                        throw Exception("ดาวน์โหลดไม่สมบูรณ์")
                    }
                } finally {
                    connection.disconnect()
                }

                if (apkFile.exists()) apkFile.delete()
                if (!tmpFile.renameTo(apkFile)) {
                    tmpFile.copyTo(apkFile, overwrite = true)
                    tmpFile.delete()
                }
                if (!isValidCachedApk(apkFile)) {
                    apkFile.delete()
                    throw Exception("ไฟล์ติดตั้งเสียหาย กรุณาลองใหม่")
                }

                launchInstaller(apkFile, result)
            } catch (e: Exception) {
                emitProgress(0.0, "error")
                mainHandler.post {
                    result.error("DOWNLOAD_FAILED", e.message ?: "ดาวน์โหลดไม่สำเร็จ", null)
                }
            }
        }
    }

    fun shutdown() {
        executor.shutdownNow()
    }
}
