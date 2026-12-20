package com.velox.player

import android.app.Application
import android.content.Context
import coil3.ImageLoader
import coil3.PlatformContext
import coil3.SingletonImageLoader
import coil3.disk.DiskCache
import coil3.network.okhttp.OkHttpNetworkFetcherFactory
import com.velox.player.data.api.buildVeloxOkHttpClient
import com.velox.player.data.storage.VeloxPrefs
import okio.Path.Companion.toOkioPath

class VeloxApp : Application(), SingletonImageLoader.Factory {
    lateinit var prefs: VeloxPrefs
        private set

    override fun onCreate() {
        super.onCreate()
        prefs = VeloxPrefs(this)
    }

    override fun newImageLoader(context: PlatformContext): ImageLoader {
        val boot = getSharedPreferences("velox_boot", Context.MODE_PRIVATE)
        val limitMb = boot.getInt("image_cache_limit_mb", 400).coerceIn(100, 4096)
        val ignoreSsl = boot.getBoolean("ignore_ssl_errors", true)
        return ImageLoader.Builder(context)
            .diskCache {
                DiskCache.Builder()
                    .directory(cacheDir.resolve("image_cache").toOkioPath())
                    .maxSizeBytes(limitMb.toLong() * 1024L * 1024L)
                    .build()
            }
            .components {
                add(OkHttpNetworkFetcherFactory(callFactory = { buildVeloxOkHttpClient(ignoreSsl) }))
            }
            .build()
    }
}
