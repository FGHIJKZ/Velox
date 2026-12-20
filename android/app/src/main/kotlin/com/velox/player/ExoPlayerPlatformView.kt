package com.velox.player

import android.content.Context
import android.graphics.Color
import android.graphics.Typeface
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.view.View
import androidx.annotation.OptIn
import androidx.media3.common.C
import androidx.media3.common.MediaItem
import androidx.media3.common.PlaybackException
import androidx.media3.common.PlaybackParameters
import androidx.media3.common.Player
import androidx.media3.common.TrackSelectionOverride
import androidx.media3.common.Tracks
import androidx.media3.common.util.UnstableApi
import androidx.media3.datasource.DefaultHttpDataSource
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.source.DefaultMediaSourceFactory
import androidx.media3.ui.AspectRatioFrameLayout
import androidx.media3.ui.CaptionStyleCompat
import androidx.media3.ui.PlayerView
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory

class ExoPlayerViewFactory(
    private val messenger: BinaryMessenger
) : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
        return ExoPlayerPlatformView(context, messenger)
    }
}

@OptIn(UnstableApi::class)
class ExoPlayerPlatformView(
    private val context: Context,
    messenger: BinaryMessenger
) : PlatformView, MethodChannel.MethodCallHandler {

    private val playerView: PlayerView = PlayerView(context).apply {
        useController = false
        setBackgroundColor(Color.BLACK)
        resizeMode = AspectRatioFrameLayout.RESIZE_MODE_FIT
        subtitleView?.apply {
            val thaiTypeface = runCatching {
                Typeface.createFromAsset(
                    context.assets,
                    "flutter_assets/assets/fonts/NotoSansThai-Bold.ttf"
                )
            }.getOrDefault(Typeface.DEFAULT_BOLD)
            setApplyEmbeddedStyles(true)
            setApplyEmbeddedFontSizes(false)
            setFractionalTextSize(0.058f)
            setBottomPaddingFraction(0.095f)
            setStyle(
                CaptionStyleCompat(
                    Color.WHITE,
                    Color.TRANSPARENT,
                    Color.TRANSPARENT,
                    CaptionStyleCompat.EDGE_TYPE_OUTLINE,
                    Color.BLACK,
                    thaiTypeface
                )
            )
        }
    }

    private var player: ExoPlayer? = null
    private val methodChannel = MethodChannel(messenger, "com.velox.player/exo_control")
    private val eventChannel = EventChannel(messenger, "com.velox.player/exo_events")
    private var eventSink: EventChannel.EventSink? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    private var disposed = false

    private val pollRunnable = object : Runnable {
        override fun run() {
            if (disposed) return
            emitState()
            mainHandler.postDelayed(this, 400)
        }
    }

    init {
        methodChannel.setMethodCallHandler(this)
        eventChannel.setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                eventSink = events
            }

            override fun onCancel(arguments: Any?) {
                eventSink = null
            }
        })
    }

    override fun getView(): View = playerView

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "load" -> {
                val url = call.argument<String>("url") ?: ""
                val headers = call.argument<Map<String, String>>("headers") ?: emptyMap()
                val startMs = (call.argument<Number>("startMs") ?: 0L).toLong()
                val prefAudio = call.argument<String>("preferredAudioLang") ?: "tha"
                val prefSub = call.argument<String>("preferredSubLang") ?: "tha"
                loadMedia(url, headers, startMs, prefAudio, prefSub)
                result.success(true)
            }
            "play" -> {
                player?.play()
                result.success(null)
            }
            "pause" -> {
                player?.pause()
                result.success(null)
            }
            "togglePlayPause" -> {
                player?.let { if (it.isPlaying) it.pause() else it.play() }
                result.success(null)
            }
            "seek" -> {
                val ms = (call.argument<Number>("ms") ?: 0L).toLong().coerceAtLeast(0L)
                player?.seekTo(ms)
                emitState()
                result.success(null)
            }
            "setSpeed" -> {
                val speed = (call.argument<Number>("speed") ?: 1.0).toFloat().coerceIn(0.25f, 3.0f)
                player?.playbackParameters = PlaybackParameters(speed)
                result.success(null)
            }
            "setResizeMode" -> {
                val mode = call.argument<String>("mode") ?: "fit"
                playerView.resizeMode = when (mode) {
                    "fill" -> AspectRatioFrameLayout.RESIZE_MODE_ZOOM
                    "stretch" -> AspectRatioFrameLayout.RESIZE_MODE_FILL
                    else -> AspectRatioFrameLayout.RESIZE_MODE_FIT
                }
                result.success(null)
            }
            "setSubStyle" -> {
                val scale = (call.argument<Number>("scale") ?: 1.0).toFloat()
                val bg = call.argument<Boolean>("background") ?: false
                playerView.subtitleView?.apply {
                    setFractionalTextSize((0.052f * scale).coerceIn(0.03f, 0.11f))
                    setStyle(
                        CaptionStyleCompat(
                            Color.WHITE,
                            if (bg) Color.argb(166, 0, 0, 0) else Color.TRANSPARENT,
                            Color.TRANSPARENT,
                            CaptionStyleCompat.EDGE_TYPE_OUTLINE,
                            Color.BLACK,
                            null
                        )
                    )
                }
                result.success(null)
            }
            "getTracks" -> {
                result.success(collectTracks())
            }
            "selectTrack" -> {
                val type = call.argument<String>("type") ?: "audio"
                val groupIdx = call.argument<Int>("groupIndex") ?: -1
                val trackIdx = call.argument<Int>("trackIndex") ?: -1
                selectTrack(type, groupIdx, trackIdx)
                result.success(true)
            }
            else -> result.notImplemented()
        }
    }

    private fun loadMedia(
        url: String,
        headers: Map<String, String>,
        startMs: Long,
        prefAudio: String,
        prefSub: String
    ) {
        mainHandler.removeCallbacks(pollRunnable)
        player?.release()

        val httpFactory = DefaultHttpDataSource.Factory()
            .setAllowCrossProtocolRedirects(true)
            .setConnectTimeoutMs(20_000)
            .setReadTimeoutMs(30_000)
            .setDefaultRequestProperties(headers)

        val exo = ExoPlayer.Builder(context)
            .setMediaSourceFactory(DefaultMediaSourceFactory(context).setDataSourceFactory(httpFactory))
            .build()

        val trackParamsBuilder = exo.trackSelectionParameters.buildUpon()
        if (prefAudio.isNotEmpty()) {
            trackParamsBuilder.setPreferredAudioLanguages(prefAudio, "th", "en")
        }
        if (prefSub == "off") {
            trackParamsBuilder.setTrackTypeDisabled(C.TRACK_TYPE_TEXT, true)
        } else if (prefSub.isNotEmpty()) {
            trackParamsBuilder.setTrackTypeDisabled(C.TRACK_TYPE_TEXT, false)
            trackParamsBuilder.setPreferredTextLanguages(prefSub, "th")
        }
        exo.trackSelectionParameters = trackParamsBuilder.build()

        exo.addListener(object : Player.Listener {
            override fun onPlaybackStateChanged(state: Int) {
                emitState(completed = state == Player.STATE_ENDED)
            }

            override fun onIsPlayingChanged(isPlaying: Boolean) {
                emitState()
            }

            override fun onTracksChanged(tracks: Tracks) {
                emitState(tracksChanged = true)
            }

            override fun onPlayerError(error: PlaybackException) {
                eventSink?.success(
                    mapOf(
                        "type" to "error",
                        "message" to (error.message ?: "ExoPlayer playback error")
                    )
                )
            }
        })

        player = exo
        playerView.player = exo
        val mediaItem = MediaItem.fromUri(Uri.parse(url))
        exo.setMediaItem(mediaItem, startMs.coerceAtLeast(0L))
        exo.prepare()
        exo.playWhenReady = true
        mainHandler.post(pollRunnable)
    }

    private fun collectTracks(): List<Map<String, Any?>> {
        val exo = player ?: return emptyList()
        val out = mutableListOf<Map<String, Any?>>()
        val groups = exo.currentTracks.groups
        for (gIdx in groups.indices) {
            val group = groups[gIdx]
            val typeStr = when (group.type) {
                C.TRACK_TYPE_AUDIO -> "audio"
                C.TRACK_TYPE_TEXT -> "subtitle"
                else -> continue
            }
            for (tIdx in 0 until group.length) {
                val fmt = group.getTrackFormat(tIdx)
                out.add(
                    mapOf(
                        "type" to typeStr,
                        "groupIndex" to gIdx,
                        "trackIndex" to tIdx,
                        "label" to (fmt.label ?: ""),
                        "language" to (fmt.language ?: ""),
                        "codec" to (fmt.sampleMimeType ?: fmt.codecs ?: ""),
                        "selected" to group.isTrackSelected(tIdx)
                    )
                )
            }
        }
        return out
    }

    private fun selectTrack(type: String, groupIdx: Int, trackIdx: Int) {
        val exo = player ?: return
        val trackType = if (type == "audio") C.TRACK_TYPE_AUDIO else C.TRACK_TYPE_TEXT
        val builder = exo.trackSelectionParameters.buildUpon()
        if (groupIdx < 0 || trackIdx < 0) {
            builder.setTrackTypeDisabled(trackType, true)
            exo.trackSelectionParameters = builder.build()
            return
        }
        val groups = exo.currentTracks.groups
        if (groupIdx >= groups.size) return
        builder.setTrackTypeDisabled(trackType, false)
        builder.clearOverridesOfType(trackType)
        builder.addOverride(TrackSelectionOverride(groups[groupIdx].mediaTrackGroup, trackIdx))
        exo.trackSelectionParameters = builder.build()
    }

    private fun emitState(completed: Boolean = false, tracksChanged: Boolean = false) {
        val exo = player ?: return
        val dur = exo.duration.let { if (it == C.TIME_UNSET || it < 0) 0L else it }
        eventSink?.success(
            mapOf(
                "type" to "state",
                "positionMs" to exo.currentPosition.coerceAtLeast(0L),
                "durationMs" to dur,
                "playing" to exo.isPlaying,
                "buffering" to (exo.playbackState == Player.STATE_BUFFERING),
                "completed" to completed,
                "tracksChanged" to tracksChanged
            )
        )
    }

    override fun dispose() {
        disposed = true
        mainHandler.removeCallbacks(pollRunnable)
        methodChannel.setMethodCallHandler(null)
        eventChannel.setStreamHandler(null)
        player?.release()
        player = null
    }
}
