package com.kinostream.kinostream

import android.content.Context
import android.content.pm.PackageManager
import android.media.AudioManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "com.kinostream/platform"
    private var updaterBridge: ApkUpdaterBridge? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        updaterBridge = ApkUpdaterBridge(this, flutterEngine.dartExecutor.binaryMessenger)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isAndroidTv" -> {
                        val isTv = packageManager.hasSystemFeature(PackageManager.FEATURE_LEANBACK)
                        result.success(isTv)
                    }
                    "getDeviceModel" -> {
                        result.success("${Build.MANUFACTURER} ${Build.MODEL}".trim())
                    }
                    "getBrightness" -> {
                        val b = window.attributes.screenBrightness
                        result.success(if (b < 0f) 0.5 else b.toDouble())
                    }
                    "setBrightness" -> {
                        val value = (call.argument<Double>("value") ?: 0.5).toFloat().coerceIn(0.01f, 1.0f)
                        val attrs = window.attributes
                        attrs.screenBrightness = value
                        window.attributes = attrs
                        result.success(null)
                    }
                    "getVolume" -> {
                        val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
                        val max = am.getStreamMaxVolume(AudioManager.STREAM_MUSIC).coerceAtLeast(1)
                        val cur = am.getStreamVolume(AudioManager.STREAM_MUSIC)
                        result.success(cur.toDouble() / max.toDouble())
                    }
                    "setVolume" -> {
                        val value = (call.argument<Double>("value") ?: 0.5).coerceIn(0.0, 1.0)
                        val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
                        val max = am.getStreamMaxVolume(AudioManager.STREAM_MUSIC).coerceAtLeast(1)
                        val target = (value * max).toInt().coerceIn(0, max)
                        am.setStreamVolume(AudioManager.STREAM_MUSIC, target, 0)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onDestroy() {
        updaterBridge?.shutdown()
        updaterBridge = null
        super.onDestroy()
    }
}
