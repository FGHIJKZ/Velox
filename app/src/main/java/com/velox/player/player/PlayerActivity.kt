package com.velox.player.player

import android.app.PictureInPictureParams
import android.content.Context
import android.graphics.Color as AndroidColor
import android.graphics.Typeface
import android.media.AudioManager
import android.os.BatteryManager
import android.os.Build
import android.os.Bundle
import android.util.Rational
import android.view.SurfaceHolder
import android.view.SurfaceView
import android.view.WindowManager
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.annotation.OptIn
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.gestures.detectVerticalDragGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.AspectRatio
import androidx.compose.material.icons.rounded.Brightness6
import androidx.compose.material.icons.rounded.ClosedCaption
import androidx.compose.material.icons.rounded.FastForward
import androidx.compose.material.icons.rounded.FastRewind
import androidx.compose.material.icons.rounded.Lock
import androidx.compose.material.icons.rounded.LockOpen
import androidx.compose.material.icons.rounded.MusicNote
import androidx.compose.material.icons.rounded.Pause
import androidx.compose.material.icons.rounded.PictureInPictureAlt
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.Remove
import androidx.compose.material.icons.rounded.VolumeUp
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat
import androidx.media3.common.C
import androidx.media3.common.MediaItem as Media3Item
import androidx.media3.common.PlaybackParameters
import androidx.media3.common.Player
import androidx.media3.common.TrackSelectionOverride
import androidx.media3.common.util.UnstableApi
import androidx.media3.datasource.DefaultHttpDataSource
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.source.DefaultMediaSourceFactory
import androidx.media3.ui.AspectRatioFrameLayout
import androidx.media3.ui.CaptionStyleCompat
import androidx.media3.ui.PlayerView
import com.velox.player.VeloxApp
import com.velox.player.data.api.MediaServerApi
import com.velox.player.data.model.AppSettings
import com.velox.player.data.model.PlayerEngine
import com.velox.player.data.model.PlaybackResolution
import com.velox.player.ui.components.VeloxWavySeekbar
import com.velox.player.ui.components.YambyTrackPopup
import com.velox.player.ui.components.YambyTrackRow
import com.velox.player.ui.i18n.VeloxStrings
import com.velox.player.ui.i18n.formatYambyTrackLabels
import com.velox.player.ui.theme.VeloxColors
import com.velox.player.ui.theme.VeloxTheme
import dev.jdtech.mpv.MPVLib
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.booleanOrNull
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.intOrNull
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

data class PlayerTrackEntry(
    val id: String,
    val type: String, // "audio" | "sub"
    val title: String,
    val lang: String,
    val codec: String,
    val selected: Boolean,
    val groupIndex: Int = -1,
    val trackIndex: Int = -1,
)

class PlayerActivity : ComponentActivity() {
    companion object {
        const val EXTRA_ITEM_ID = "item_id"
        const val EXTRA_TITLE = "title"
        const val EXTRA_SOURCE_ID = "source_id"
        const val EXTRA_ENGINE = "engine"
        const val EXTRA_START_MS = "start_ms"
    }

    private var inPipState = mutableStateOf(false)

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        hideSystemBars()

        val itemId = intent.getStringExtra(EXTRA_ITEM_ID).orEmpty()
        val title = intent.getStringExtra(EXTRA_TITLE).orEmpty()
        val sourceId = intent.getStringExtra(EXTRA_SOURCE_ID)?.takeIf { it.isNotBlank() }
        val engine = runCatching { PlayerEngine.valueOf(intent.getStringExtra(EXTRA_ENGINE).orEmpty()) }
            .getOrDefault(PlayerEngine.MPV)
        val startMs = intent.getLongExtra(EXTRA_START_MS, 0L)
        val prefs = (application as VeloxApp).prefs

        setContent {
            VeloxTheme {
                DualEnginePlayerScreen(
                    activity = this,
                    prefs = prefs,
                    itemId = itemId,
                    title = title,
                    preferredSourceId = sourceId,
                    initialEngine = engine,
                    startMs = startMs,
                    inPipMode = inPipState.value,
                    onEnterPip = { enterPipIfSupported() },
                    onExit = { finish() },
                )
            }
        }
    }

    override fun onPictureInPictureModeChanged(isInPictureInPictureMode: Boolean) {
        super.onPictureInPictureModeChanged(isInPictureInPictureMode)
        inPipState.value = isInPictureInPictureMode
    }

    private fun enterPipIfSupported() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            runCatching {
                val params = PictureInPictureParams.Builder()
                    .setAspectRatio(Rational(16, 9))
                    .build()
                enterPictureInPictureMode(params)
            }
        }
    }

    private fun hideSystemBars() {
        WindowCompat.setDecorFitsSystemWindows(window, false)
        val controller = WindowCompat.getInsetsController(window, window.decorView)
        controller.systemBarsBehavior = WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
        controller.hide(WindowInsetsCompat.Type.systemBars())
    }
}

@OptIn(UnstableApi::class)
@Composable
private fun DualEnginePlayerScreen(
    activity: PlayerActivity,
    prefs: com.velox.player.data.storage.VeloxPrefs,
    itemId: String,
    title: String,
    preferredSourceId: String?,
    initialEngine: PlayerEngine,
    startMs: Long,
    inPipMode: Boolean,
    onEnterPip: () -> Unit,
    onExit: () -> Unit,
) {
    val scope = rememberCoroutineScope()
    var settings by remember { mutableStateOf(AppSettings()) }
    var api by remember { mutableStateOf<MediaServerApi?>(null) }
    var resolved by remember { mutableStateOf<PlaybackResolution?>(null) }
    var loadError by remember { mutableStateOf<String?>(null) }

    var isPlaying by remember { mutableStateOf(false) }
    var isBuffering by remember { mutableStateOf(true) }
    var positionMs by remember { mutableLongStateOf(startMs) }
    var durationMs by remember { mutableLongStateOf(0L) }
    var speed by remember { mutableFloatStateOf(1.0f) }
    var holding2x by remember { mutableStateOf(false) }
    var preHoldSpeed by remember { mutableFloatStateOf(1.0f) }
    var aspectMode by remember { mutableIntStateOf(0) } // 0=Fit, 1=Fill, 2=Stretch

    var osdVisible by remember { mutableStateOf(true) }
    var locked by remember { mutableStateOf(false) }
    var osdTick by remember { mutableIntStateOf(0) }

    var tracks by remember { mutableStateOf<List<PlayerTrackEntry>>(emptyList()) }
    var openPopup by remember { mutableStateOf<String?>(null) } // "audio" | "sub" | null

    var hudType by remember { mutableStateOf<String?>(null) } // "brightness" | "volume" | "seek" | "toast"
    var hudValue by remember { mutableFloatStateOf(0.5f) }
    var hudText by remember { mutableStateOf("") }

    var clockText by remember { mutableStateOf("") }
    var batteryPct by remember { mutableIntStateOf(-1) }

    // Engine handles
    var exoPlayer by remember { mutableStateOf<ExoPlayer?>(null) }
    var mpvReady by remember { mutableStateOf(false) }

    val strings = remember(settings.language) { VeloxStrings(settings.language == "th") }
    val audioMgr = remember { activity.getSystemService(Context.AUDIO_SERVICE) as AudioManager }
    val batteryMgr = remember { activity.getSystemService(Context.BATTERY_SERVICE) as BatteryManager }
    val speedSteps = remember { listOf(0.5f, 0.75f, 1.0f, 1.25f, 1.5f, 2.0f, 2.5f, 3.0f) }

    fun bumpOsd() {
        osdVisible = true
        osdTick++
    }

    // Load settings, active server & playback URL
    LaunchedEffect(itemId) {
        val st = prefs.getSettings()
        settings = st
        val srv = prefs.getActiveServer()
        if (srv == null) {
            loadError = "ไม่พบเซิร์ฟเวอร์ที่เชื่อมต่อ"
            return@LaunchedEffect
        }
        val a = MediaServerApi(srv)
        api = a
        runCatching { a.resolvePlayback(itemId, preferredSourceId) }
            .onSuccess { resolved = it }
            .onFailure { loadError = it.message ?: "ไม่สามารถเปิดไฟล์วิดีโอได้" }
    }

    // Auto-hide OSD after 4 seconds
    LaunchedEffect(osdVisible, osdTick, openPopup, locked) {
        if (osdVisible && openPopup == null && !locked) {
            delay(4000)
            osdVisible = false
        }
    }

    // Clock & Battery ticker
    LaunchedEffect(Unit) {
        val fmt = SimpleDateFormat("HH:mm", Locale.getDefault())
        while (true) {
            clockText = fmt.format(Date())
            batteryPct = batteryMgr.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY)
            delay(15_000)
        }
    }

    // Report playback progress every 15s
    LaunchedEffect(resolved) {
        val res = resolved ?: return@LaunchedEffect
        val a = api ?: return@LaunchedEffect
        while (true) {
            delay(15_000)
            if (positionMs > 0) {
                a.reportProgress(itemId, res.mediaSourceId, res.playSessionId, positionMs * 10_000L, !isPlaying, false)
            }
        }
    }

    // Engine control helpers
    fun togglePlayPause() {
        if (initialEngine == PlayerEngine.EXO) {
            exoPlayer?.let { if (it.isPlaying) it.pause() else it.play() }
        } else if (mpvReady) {
            val paused = MPVLib.getPropertyBoolean("pause") ?: false
            MPVLib.setPropertyBoolean("pause", !paused)
        }
        bumpOsd()
    }

    fun seekToMs(targetMs: Long) {
        val clamped = targetMs.coerceIn(0L, durationMs.coerceAtLeast(targetMs))
        positionMs = clamped
        if (initialEngine == PlayerEngine.EXO) {
            exoPlayer?.seekTo(clamped)
        } else if (mpvReady) {
            MPVLib.command(arrayOf("seek", (clamped / 1000.0).toString(), "absolute"))
        }
    }

    fun setPlaybackRate(rate: Float) {
        val r = rate.coerceIn(0.25f, 3.0f)
        speed = r
        if (initialEngine == PlayerEngine.EXO) {
            exoPlayer?.playbackParameters = PlaybackParameters(r)
        } else if (mpvReady) {
            MPVLib.setPropertyDouble("speed", r.toDouble())
        }
    }

    fun refreshMpvTracks() {
        if (!mpvReady) return
        val raw = runCatching { MPVLib.getPropertyString("track-list") }.getOrNull().orEmpty()
        if (raw.isBlank()) return
        runCatching {
            val arr = Json.parseToJsonElement(raw).jsonArray
            tracks = arr.mapNotNull { el ->
                val o = el.jsonObject
                val t = o["type"]?.jsonPrimitive?.contentOrNull.orEmpty()
                if (t != "audio" && t != "sub") return@mapNotNull null
                PlayerTrackEntry(
                    id = o["id"]?.jsonPrimitive?.intOrNull?.toString() ?: return@mapNotNull null,
                    type = t,
                    title = o["title"]?.jsonPrimitive?.contentOrNull.orEmpty(),
                    lang = o["lang"]?.jsonPrimitive?.contentOrNull.orEmpty(),
                    codec = o["codec"]?.jsonPrimitive?.contentOrNull.orEmpty(),
                    selected = o["selected"]?.jsonPrimitive?.booleanOrNull ?: false,
                )
            }
        }
    }

    fun refreshExoTracks(player: ExoPlayer) {
        val list = mutableListOf<PlayerTrackEntry>()
        val groups = player.currentTracks.groups
        for (gi in 0 until groups.size) {
            val g = groups[gi]
            val typeStr = when (g.type) {
                C.TRACK_TYPE_AUDIO -> "audio"
                C.TRACK_TYPE_TEXT -> "sub"
                else -> continue
            }
            for (ti in 0 until g.length) {
                val fmt = g.getTrackFormat(ti)
                list.add(
                    PlayerTrackEntry(
                        id = "$gi:$ti",
                        type = typeStr,
                        title = fmt.label.orEmpty(),
                        lang = fmt.language.orEmpty(),
                        codec = fmt.sampleMimeType.orEmpty(),
                        selected = g.isTrackSelected(ti),
                        groupIndex = gi,
                        trackIndex = ti,
                    ),
                )
            }
        }
        tracks = list
    }

    // Poll MPV position / duration / pause / buffering
    LaunchedEffect(mpvReady) {
        if (initialEngine != PlayerEngine.MPV || !mpvReady) return@LaunchedEffect
        var tickCount = 0
        while (true) {
            val pos = runCatching { MPVLib.getPropertyDouble("time-pos") }.getOrNull()
            val dur = runCatching { MPVLib.getPropertyDouble("duration") }.getOrNull()
            val paused = runCatching { MPVLib.getPropertyBoolean("pause") }.getOrNull()
            val cachePause = runCatching { MPVLib.getPropertyBoolean("paused-for-cache") }.getOrNull()
            if (pos != null && pos >= 0) positionMs = (pos * 1000).toLong()
            if (dur != null && dur > 0) durationMs = (dur * 1000).toLong()
            if (paused != null) isPlaying = !paused
            isBuffering = (cachePause == true) || (durationMs == 0L)
            if (tickCount % 4 == 0) refreshMpvTracks()
            tickCount++
            delay(400)
        }
    }

    // Poll ExoPlayer position / duration / state
    LaunchedEffect(exoPlayer) {
        val p = exoPlayer ?: return@LaunchedEffect
        while (true) {
            positionMs = p.currentPosition.coerceAtLeast(0L)
            if (p.duration > 0L) durationMs = p.duration
            isPlaying = p.isPlaying
            isBuffering = p.playbackState == Player.STATE_BUFFERING
            delay(400)
        }
    }

    // Cleanup & final progress report
    DisposableEffect(Unit) {
        onDispose {
            val res = resolved
            val a = api
            if (res != null && a != null && positionMs > 0) {
                scope.launch {
                    a.reportProgress(itemId, res.mediaSourceId, res.playSessionId, positionMs * 10_000L, true, true)
                }
            }
            exoPlayer?.release()
            exoPlayer = null
            if (mpvReady) {
                runCatching { MPVLib.destroy() }
                mpvReady = false
            }
        }
    }

    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(Color.Black),
    ) {
        val activeRes = resolved
        val activeApi = api

        // Video Engine Surface
        if (activeRes != null && activeApi != null) {
            if (initialEngine == PlayerEngine.EXO) {
                AndroidView(
                    modifier = Modifier.fillMaxSize(),
                    factory = { ctx ->
                        val httpFactory = DefaultHttpDataSource.Factory()
                            .setUserAgent("Velox/2.0")
                            .setDefaultRequestProperties(activeApi.authHeaders)
                            .setAllowCrossProtocolRedirects(true)
                        val player = ExoPlayer.Builder(ctx)
                            .setMediaSourceFactory(DefaultMediaSourceFactory(httpFactory))
                            .build().apply {
                                val mediaItem = Media3Item.fromUri(activeRes.streamUrl)
                                setMediaItem(mediaItem, startMs)
                                playWhenReady = true
                                addListener(object : Player.Listener {
                                    override fun onTracksChanged(t: androidx.media3.common.Tracks) {
                                        refreshExoTracks(this@apply)
                                    }
                                })
                                prepare()
                            }
                        exoPlayer = player
                        PlayerView(ctx).apply {
                            this.player = player
                            useController = false
                            setBackgroundColor(AndroidColor.BLACK)
                            resizeMode = AspectRatioFrameLayout.RESIZE_MODE_FIT
                            subtitleView?.apply {
                                setApplyEmbeddedStyles(true)
                                setApplyEmbeddedFontSizes(false)
                                setFractionalTextSize((settings.subFontSize / 950f).coerceIn(0.035f, 0.08f))
                                setBottomPaddingFraction((settings.subBottomMargin / 260f).coerceIn(0.04f, 0.25f))
                                setStyle(
                                    CaptionStyleCompat(
                                        AndroidColor.WHITE,
                                        AndroidColor.TRANSPARENT,
                                        AndroidColor.TRANSPARENT,
                                        CaptionStyleCompat.EDGE_TYPE_OUTLINE,
                                        AndroidColor.BLACK,
                                        Typeface.DEFAULT_BOLD,
                                    ),
                                )
                            }
                        }
                    },
                    update = { pv ->
                        pv.resizeMode = when (aspectMode) {
                            1 -> AspectRatioFrameLayout.RESIZE_MODE_ZOOM
                            2 -> AspectRatioFrameLayout.RESIZE_MODE_FILL
                            else -> AspectRatioFrameLayout.RESIZE_MODE_FIT
                        }
                    },
                )
            } else {
                // Native libmpv SurfaceView with exact Yamby libass & Turbo MKV tuning!
                AndroidView(
                    modifier = Modifier.fillMaxSize(),
                    factory = { ctx ->
                        SurfaceView(ctx).apply {
                            holder.addCallback(object : SurfaceHolder.Callback {
                                override fun surfaceCreated(holder: SurfaceHolder) {
                                    if (!mpvReady) {
                                        runCatching {
                                            MPVLib.create(ctx.applicationContext)
                                            // Yamby Turbo MKV Startup & 25% Backward RAM Buffer
                                            if (settings.mpvTurboStartup) {
                                                MPVLib.setOptionString("profile", "fast")
                                                MPVLib.setOptionString("demuxer-lavf-probescore", "15")
                                                MPVLib.setOptionString("demuxer-mkv-probe-start-time", "no")
                                                MPVLib.setOptionString("demuxer-mkv-probe-video-duration", "no")
                                                val maxBytes = settings.mpvCacheMb * 1048576
                                                MPVLib.setOptionString("cache", "yes")
                                                MPVLib.setOptionString("cache-pause", "yes")
                                                MPVLib.setOptionString("demuxer-max-bytes", "$maxBytes")
                                                MPVLib.setOptionString("demuxer-max-back-bytes", "${maxBytes / 4}")
                                            }
                                            MPVLib.setOptionString("vo", if (settings.mpvGpuNext) "gpu-next" else "gpu")
                                            MPVLib.setOptionString("gpu-context", "android")
                                            MPVLib.setOptionString("opengl-es", "yes")
                                            MPVLib.setOptionString("hwdec", settings.mpvHwdec)
                                            MPVLib.setOptionString("hwdec-codecs", "h264,hevc,mpeg4,mpeg2video,vp8,vp9,av1")
                                            MPVLib.setOptionString("ao", "audiotrack,opensles")
                                            MPVLib.setOptionString("tls-verify", "no")
                                            if (settings.mpvForceStereo) {
                                                MPVLib.setOptionString("audio-channels", "stereo")
                                            }
                                            // Exact Yamby libass subtitle styling!
                                            MPVLib.setOptionString("sub-ass", "yes")
                                            MPVLib.setOptionString("sub-scale-with-window", "no")
                                            MPVLib.setOptionString("sub-scale-by-window", "yes")
                                            MPVLib.setOptionString("sub-font-size", settings.subFontSize.toInt().toString())
                                            MPVLib.setOptionString("sub-border-size", String.format(Locale.US, "%.1f", settings.subBorderSize))
                                            MPVLib.setOptionString("sub-shadow-offset", String.format(Locale.US, "%.1f", settings.subShadowOffset))
                                            MPVLib.setOptionString("sub-shadow-color", "#000000")
                                            MPVLib.setOptionString("sub-margin-y", settings.subBottomMargin.toInt().toString())
                                            MPVLib.setOptionString("stretch-image-subs-to-screen", "yes")
                                            MPVLib.setOptionString("alang", settings.preferredAudioLang)
                                            MPVLib.setOptionString("slang", settings.preferredSubLang)
                                            if (startMs > 0L) {
                                                MPVLib.setOptionString("start", String.format(Locale.US, "%.2f", startMs / 1000.0))
                                            }
                                            MPVLib.init()
                                            MPVLib.attachSurface(holder.surface)
                                            MPVLib.command(arrayOf("loadfile", activeRes.streamUrl))
                                            activeRes.externalSubtitles.forEach { (url, st) ->
                                                MPVLib.command(arrayOf("sub-add", url, "auto", st.bestTitle, st.language ?: "und"))
                                            }
                                            mpvReady = true
                                        }.onFailure { e ->
                                            loadError = "MPV Error: ${e.message}"
                                        }
                                    } else {
                                        MPVLib.attachSurface(holder.surface)
                                    }
                                }

                                override fun surfaceChanged(holder: SurfaceHolder, format: Int, width: Int, height: Int) {
                                    if (mpvReady) {
                                        MPVLib.setPropertyString("android-surface-size", "${width}x${height}")
                                    }
                                }

                                override fun surfaceDestroyed(holder: SurfaceHolder) {
                                    if (mpvReady) {
                                        MPVLib.detachSurface()
                                    }
                                }
                            })
                        }
                    },
                    update = {
                        if (mpvReady) {
                            when (aspectMode) {
                                1 -> {
                                    MPVLib.setPropertyString("panscan", "1.0")
                                    MPVLib.setPropertyString("video-aspect-override", "-1")
                                }
                                2 -> {
                                    MPVLib.setPropertyString("panscan", "0.0")
                                    MPVLib.setPropertyString("video-aspect-override", "16:9")
                                }
                                else -> {
                                    MPVLib.setPropertyString("panscan", "0.0")
                                    MPVLib.setPropertyString("video-aspect-override", "-1")
                                }
                            }
                        }
                    },
                )
            }
        }

        // Fullscreen Gesture Layer (Tap, Double-Tap, Left Brightness, Right Volume, Horizontal Seek, Long-Press 2x)
        if (!inPipMode) {
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .pointerInput(locked, durationMs, positionMs) {
                        detectTapGestures(
                            onTap = {
                                if (openPopup != null) openPopup = null
                                else {
                                    osdVisible = !osdVisible
                                    if (osdVisible) osdTick++
                                }
                            },
                            onDoubleTap = { offset ->
                                if (locked) return@detectTapGestures
                                val delta = if (offset.x < size.width / 2f) -settings.seekStepSeconds * 1000L else settings.seekStepSeconds * 1000L
                                seekToMs(positionMs + delta)
                                hudType = "toast"
                                hudText = if (delta > 0) "+${settings.seekStepSeconds}s" else "-${settings.seekStepSeconds}s"
                                scope.launch { delay(700); if (hudType == "toast") hudType = null }
                            },
                            onLongPress = {
                                if (locked) return@detectTapGestures
                                preHoldSpeed = speed
                                holding2x = true
                                setPlaybackRate(settings.longPressSpeed)
                            },
                            onPress = {
                                tryAwaitRelease()
                                if (holding2x) {
                                    holding2x = false
                                    setPlaybackRate(preHoldSpeed)
                                }
                            },
                        )
                    }
                    .pointerInput(locked) {
                        var isLeft = true
                        var curVal = 0.5f
                        detectVerticalDragGestures(
                            onDragStart = { start ->
                                if (locked) return@detectVerticalDragGestures
                                isLeft = start.x < size.width / 2f
                                curVal = if (isLeft) {
                                    activity.window.attributes.screenBrightness.let { if (it < 0f) 0.5f else it }
                                } else {
                                    val max = audioMgr.getStreamMaxVolume(AudioManager.STREAM_MUSIC).coerceAtLeast(1)
                                    audioMgr.getStreamVolume(AudioManager.STREAM_MUSIC).toFloat() / max
                                }
                                hudType = if (isLeft) "brightness" else "volume"
                                hudValue = curVal
                            },
                            onVerticalDrag = { change, dragAmount ->
                                if (locked) return@detectVerticalDragGestures
                                change.consume()
                                curVal = (curVal - dragAmount / 520f).coerceIn(0.01f, 1f)
                                hudValue = curVal
                                if (isLeft) {
                                    val lp = activity.window.attributes
                                    lp.screenBrightness = curVal
                                    activity.window.attributes = lp
                                } else {
                                    val max = audioMgr.getStreamMaxVolume(AudioManager.STREAM_MUSIC).coerceAtLeast(1)
                                    audioMgr.setStreamVolume(AudioManager.STREAM_MUSIC, (curVal * max).toInt(), 0)
                                }
                            },
                            onDragEnd = { hudType = null },
                            onDragCancel = { hudType = null },
                        )
                    }
                    .pointerInput(locked, durationMs) {
                        var seekTarget = 0L
                        detectHorizontalDragGestures(
                            onDragStart = {
                                if (locked || durationMs <= 0L) return@detectHorizontalDragGestures
                                seekTarget = positionMs
                                hudType = "seek"
                                hudText = "${formatMs(seekTarget)} / ${formatMs(durationMs)}"
                            },
                            onHorizontalDrag = { change, dragAmount ->
                                if (locked || durationMs <= 0L) return@detectHorizontalDragGestures
                                change.consume()
                                seekTarget = (seekTarget + (dragAmount * 140).toLong()).coerceIn(0L, durationMs)
                                hudText = "${formatMs(seekTarget)} / ${formatMs(durationMs)}"
                            },
                            onDragEnd = {
                                if (hudType == "seek") {
                                    seekToMs(seekTarget)
                                    hudType = null
                                }
                            },
                            onDragCancel = { if (hudType == "seek") hudType = null },
                        )
                    },
            )
        }

        // Buffering Loader
        if (isBuffering && loadError == null) {
            CircularProgressIndicator(
                color = VeloxColors.SkyAccent,
                modifier = Modifier.align(Alignment.Center),
            )
        }

        // Error state
        if (loadError != null) {
            Column(
                modifier = Modifier
                    .align(Alignment.Center)
                    .padding(24.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                Text(loadError!!, color = VeloxColors.Destructive, fontSize = 15.sp, fontWeight = FontWeight.SemiBold)
                Spacer(Modifier.height(12.dp))
                Text(
                    text = if (strings.isThai) "แตะเพื่อกลับ" else "Tap to go back",
                    color = VeloxColors.SkyAccent,
                    modifier = Modifier.clickable { onExit() },
                )
            }
        }

        // Holding 2.0x Pill
        if (holding2x) {
            Box(
                modifier = Modifier
                    .align(Alignment.TopCenter)
                    .padding(top = 24.dp)
                    .clip(CircleShape)
                    .background(Color(0xCC0D1117))
                    .padding(horizontal = 16.dp, vertical = 7.dp),
            ) {
                Text("${settings.longPressSpeed}x >>", color = VeloxColors.SkyAccent, fontWeight = FontWeight.Bold, fontSize = 14.sp)
            }
        }

        // Opposite-side Yamby Vertical Pill HUD (Brightness on Right, Volume on Left)
        if (hudType == "brightness" || hudType == "volume") {
            val isBright = hudType == "brightness"
            Box(
                modifier = Modifier
                    .align(if (isBright) Alignment.CenterEnd else Alignment.CenterStart)
                    .padding(horizontal = 32.dp)
                    .width(34.dp)
                    .height(168.dp)
                    .clip(CircleShape)
                    .background(Color(0xC814171F))
                    .border(0.8.dp, Color(0x28FFFFFF), CircleShape)
                    .padding(vertical = 10.dp),
                contentAlignment = Alignment.BottomCenter,
            ) {
                Box(
                    modifier = Modifier
                        .width(8.dp)
                        .fillMaxHeight(0.76f)
                        .clip(CircleShape)
                        .background(Color(0x33FFFFFF)),
                    contentAlignment = Alignment.BottomCenter,
                ) {
                    Box(
                        modifier = Modifier
                            .fillMaxWidth()
                            .fillMaxHeight(hudValue.coerceIn(0.02f, 1f))
                            .clip(CircleShape)
                            .background(VeloxColors.SkyAccent),
                    )
                }
                Icon(
                    imageVector = if (isBright) Icons.Rounded.Brightness6 else Icons.Rounded.VolumeUp,
                    contentDescription = null,
                    tint = Color.White,
                    modifier = Modifier
                        .align(Alignment.TopCenter)
                        .size(16.dp),
                )
            }
        } else if (hudType == "seek" || hudType == "toast") {
            Box(
                modifier = Modifier
                    .align(Alignment.TopCenter)
                    .padding(top = 26.dp)
                    .clip(CircleShape)
                    .background(Color(0xCC0D1117))
                    .padding(horizontal = 16.dp, vertical = 7.dp),
            ) {
                Text(hudText, color = Color.White, fontWeight = FontWeight.Bold, fontSize = 14.sp)
            }
        }

        // Yamby Fullscreen OSD Overlay
        AnimatedVisibility(
            visible = osdVisible && !inPipMode && loadError == null,
            enter = fadeIn(),
            exit = fadeOut(),
        ) {
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .background(
                        Brush.verticalGradient(
                            0f to Color(0xB8000000),
                            0.25f to Color.Transparent,
                            0.72f to Color.Transparent,
                            1f to Color(0xCC000000),
                        ),
                    ),
            ) {
                if (locked) {
                    PlayerCircleIcon(
                        icon = Icons.Rounded.Lock,
                        modifier = Modifier
                            .align(Alignment.CenterStart)
                            .padding(start = 22.dp),
                        onClick = { locked = false; bumpOsd() },
                    )
                } else {
                    // Top Bar
                    Row(
                        modifier = Modifier
                            .align(Alignment.TopCenter)
                            .fillMaxWidth()
                            .padding(horizontal = 18.dp, vertical = 14.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        PlayerCircleIcon(icon = Icons.AutoMirrored.Rounded.ArrowBack, onClick = onExit)
                        Spacer(Modifier.width(12.dp))
                        Column(modifier = Modifier.weight(1f)) {
                            Text(
                                text = title,
                                color = Color.White,
                                fontSize = 16.sp,
                                fontWeight = FontWeight.Bold,
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis,
                            )
                            Text(
                                text = initialEngine.label,
                                color = VeloxColors.SkyAccent,
                                fontSize = 11.5.sp,
                                fontWeight = FontWeight.SemiBold,
                            )
                        }
                        PlayerCircleIcon(icon = Icons.Rounded.PictureInPictureAlt, onClick = onEnterPip)
                        Spacer(Modifier.width(8.dp))
                        PlayerCircleIcon(
                            icon = Icons.Rounded.AspectRatio,
                            onClick = {
                                aspectMode = (aspectMode + 1) % 3
                                bumpOsd()
                            },
                        )
                        Spacer(Modifier.width(10.dp))
                        if (batteryPct in 0..100) {
                            Box(
                                modifier = Modifier
                                    .clip(RoundedCornerShape(6.dp))
                                    .background(Color(0xFF16A34A))
                                    .padding(horizontal = 6.dp, vertical = 2.dp),
                            ) {
                                Text("$batteryPct", color = Color.White, fontSize = 11.sp, fontWeight = FontWeight.Bold)
                            }
                            Spacer(Modifier.width(8.dp))
                        }
                        Text(clockText, color = Color.White, fontSize = 13.sp, fontWeight = FontWeight.SemiBold)
                    }

                    // Left Center: Lock button
                    PlayerCircleIcon(
                        icon = Icons.Rounded.LockOpen,
                        modifier = Modifier
                            .align(Alignment.CenterStart)
                            .padding(start = 20.dp),
                        onClick = { locked = true; osdVisible = false },
                    )

                    // Right Center: Yamby Vertical Speed Control (- / 1.0x / +)
                    Column(
                        horizontalAlignment = Alignment.CenterHorizontally,
                        modifier = Modifier
                            .align(Alignment.CenterEnd)
                            .padding(end = 18.dp),
                    ) {
                        PlayerCircleIcon(
                            icon = Icons.Rounded.Remove,
                            size = 34.dp,
                            onClick = {
                                val idx = speedSteps.indexOfFirst { it >= speed }.coerceAtLeast(1)
                                setPlaybackRate(speedSteps[(idx - 1).coerceAtLeast(0)])
                                bumpOsd()
                            },
                        )
                        Text(
                            text = "${speed}x",
                            color = Color.White,
                            fontSize = 12.5.sp,
                            fontWeight = FontWeight.Bold,
                            modifier = Modifier
                                .clickable { setPlaybackRate(1.0f); bumpOsd() }
                                .padding(vertical = 8.dp),
                        )
                        PlayerCircleIcon(
                            icon = Icons.Rounded.Add,
                            size = 34.dp,
                            onClick = {
                                val idx = speedSteps.indexOfLast { it <= speed }.coerceAtLeast(0)
                                setPlaybackRate(speedSteps[(idx + 1).coerceAtMost(speedSteps.lastIndex)])
                                bumpOsd()
                            },
                        )
                    }

                    // Screen-Centered Play / Pause / Seek
                    Row(
                        modifier = Modifier.align(Alignment.Center),
                        horizontalArrangement = Arrangement.spacedBy(28.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        PlayerCircleIcon(
                            icon = Icons.Rounded.FastRewind,
                            size = 48.dp,
                            onClick = { seekToMs(positionMs - settings.seekStepSeconds * 1000L); bumpOsd() },
                        )
                        PlayerCircleIcon(
                            icon = if (isPlaying) Icons.Rounded.Pause else Icons.Rounded.PlayArrow,
                            size = 62.dp,
                            onClick = { togglePlayPause() },
                        )
                        PlayerCircleIcon(
                            icon = Icons.Rounded.FastForward,
                            size = 48.dp,
                            onClick = { seekToMs(positionMs + settings.seekStepSeconds * 1000L); bumpOsd() },
                        )
                    }

                    // Bottom Bar: Time + Yamby Wavy Seekbar + Audio / Subtitle Buttons
                    Row(
                        modifier = Modifier
                            .align(Alignment.BottomCenter)
                            .fillMaxWidth()
                            .padding(horizontal = 20.dp, vertical = 14.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Text(
                            text = "${formatMs(positionMs)} / ${formatMs(durationMs)}",
                            color = Color.White,
                            fontSize = 12.5.sp,
                            fontWeight = FontWeight.Medium,
                        )
                        Spacer(Modifier.width(12.dp))
                        VeloxWavySeekbar(
                            progress = if (durationMs > 0L) positionMs.toFloat() / durationMs.toFloat() else 0f,
                            isPlaying = isPlaying,
                            onSeek = { frac ->
                                if (durationMs > 0L) seekToMs((durationMs * frac).toLong())
                                bumpOsd()
                            },
                            modifier = Modifier.weight(1f),
                        )
                        Spacer(Modifier.width(12.dp))
                        PlayerCircleIcon(
                            icon = Icons.Rounded.MusicNote,
                            onClick = {
                                if (initialEngine == PlayerEngine.MPV) refreshMpvTracks()
                                openPopup = "audio"
                            },
                        )
                        Spacer(Modifier.width(10.dp))
                        PlayerCircleIcon(
                            icon = Icons.Rounded.ClosedCaption,
                            onClick = {
                                if (initialEngine == PlayerEngine.MPV) refreshMpvTracks()
                                openPopup = "sub"
                            },
                        )
                    }
                }
            }
        }

        // Yamby Auto-Height 2-Line Audio / Subtitle Popup
        if (openPopup == "audio") {
            val audioList = tracks.filter { it.type == "audio" }
            val rows = buildList<YambyTrackRow<PlayerTrackEntry?>> {
                add(YambyTrackRow<PlayerTrackEntry?>(null, strings.audioOff, null, audioList.none { it.selected }))
                audioList.forEach { t ->
                    val (pri, sec) = formatYambyTrackLabels(t.lang, t.title, t.codec, strings.isThai, "Audio #${t.id}")
                    add(YambyTrackRow<PlayerTrackEntry?>(t, pri, sec, t.selected))
                }
            }
            YambyTrackPopup<PlayerTrackEntry?>(
                rows = rows,
                onDismiss = { openPopup = null; bumpOsd() },
                onSelect = { chosen ->
                    if (initialEngine == PlayerEngine.MPV && mpvReady) {
                        MPVLib.setPropertyString("aid", chosen?.id ?: "no")
                        refreshMpvTracks()
                    } else if (initialEngine == PlayerEngine.EXO) {
                        exoPlayer?.let { p ->
                            val builder = p.trackSelectionParameters.buildUpon()
                            if (chosen == null) {
                                builder.setTrackTypeDisabled(C.TRACK_TYPE_AUDIO, true)
                            } else {
                                builder.setTrackTypeDisabled(C.TRACK_TYPE_AUDIO, false)
                                val g = p.currentTracks.groups.getOrNull(chosen.groupIndex)
                                if (g != null) builder.setOverrideForType(TrackSelectionOverride(g.mediaTrackGroup, chosen.trackIndex))
                            }
                            p.trackSelectionParameters = builder.build()
                            refreshExoTracks(p)
                        }
                    }
                    if (chosen != null && chosen.lang.isNotBlank()) {
                        scope.launch { prefs.updateSettings { it.copy(preferredAudioLang = chosen.lang) } }
                    }
                },
            )
        } else if (openPopup == "sub") {
            val subList = tracks.filter { it.type == "sub" }
            val rows = buildList<YambyTrackRow<PlayerTrackEntry?>> {
                add(YambyTrackRow<PlayerTrackEntry?>(null, strings.subOff, null, subList.none { it.selected }))
                subList.forEach { t ->
                    val (pri, sec) = formatYambyTrackLabels(t.lang, t.title, t.codec, strings.isThai, "Subtitle #${t.id}")
                    add(YambyTrackRow<PlayerTrackEntry?>(t, pri, sec, t.selected))
                }
            }
            YambyTrackPopup<PlayerTrackEntry?>(
                rows = rows,
                onDismiss = { openPopup = null; bumpOsd() },
                onSelect = { chosen ->
                    if (initialEngine == PlayerEngine.MPV && mpvReady) {
                        MPVLib.setPropertyString("sid", chosen?.id ?: "no")
                        refreshMpvTracks()
                    } else if (initialEngine == PlayerEngine.EXO) {
                        exoPlayer?.let { p ->
                            val builder = p.trackSelectionParameters.buildUpon()
                            if (chosen == null) {
                                builder.setTrackTypeDisabled(C.TRACK_TYPE_TEXT, true)
                            } else {
                                builder.setTrackTypeDisabled(C.TRACK_TYPE_TEXT, false)
                                val g = p.currentTracks.groups.getOrNull(chosen.groupIndex)
                                if (g != null) builder.setOverrideForType(TrackSelectionOverride(g.mediaTrackGroup, chosen.trackIndex))
                            }
                            p.trackSelectionParameters = builder.build()
                            refreshExoTracks(p)
                        }
                    }
                    if (chosen != null && chosen.lang.isNotBlank()) {
                        scope.launch { prefs.updateSettings { it.copy(preferredSubLang = chosen.lang) } }
                    }
                },
            )
        }
    }
}

@Composable
private fun PlayerCircleIcon(
    icon: ImageVector,
    modifier: Modifier = Modifier,
    size: androidx.compose.ui.unit.Dp = 40.dp,
    onClick: () -> Unit,
) {
    Box(
        modifier = modifier
            .size(size)
            .clip(CircleShape)
            .background(Color(0x66000000))
            .clickable(onClick = onClick),
        contentAlignment = Alignment.Center,
    ) {
        Icon(icon, contentDescription = null, tint = Color.White, modifier = Modifier.size(size * 0.54f))
    }
}

private fun formatMs(ms: Long): String {
    val totalSec = (ms / 1000L).coerceAtLeast(0L)
    val h = totalSec / 3600
    val m = (totalSec % 3600) / 60
    val s = totalSec % 60
    return if (h > 0) String.format(Locale.US, "%d:%02d:%02d", h, m, s)
    else String.format(Locale.US, "%02d:%02d", m, s)
}
