package com.velox.player

import android.app.Application
import coil3.ImageLoader
import coil3.PlatformContext
import coil3.SingletonImageLoader
import coil3.network.okhttp.OkHttpNetworkFetcherFactory
import com.velox.player.data.api.buildVeloxOkHttpClient
import com.velox.player.data.storage.VeloxPrefs

class VeloxApp : Application(), SingletonImageLoader.Factory {
    lateinit var prefs: VeloxPrefs
        private set

    override fun onCreate() {
        super.onCreate()
        prefs = VeloxPrefs(this)
    }

    override fun newImageLoader(context: PlatformContext): ImageLoader {
        return ImageLoader.Builder(context)
            .components {
                add(OkHttpNetworkFetcherFactory(callFactory = { buildVeloxOkHttpClient(true) }))
            }
            .build()
    }
}
