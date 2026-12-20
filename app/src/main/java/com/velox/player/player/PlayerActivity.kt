package com.velox.player.player

import android.app.PictureInPictureParams
import android.content.Context
import android.content.Intent
import android.content.pm.ActivityInfo
import android.content.res.Configuration
import android.graphics.Color as AndroidColor
import android.graphics.Typeface
import android.media.AudioManager
import android.net.Uri
import android.os.BatteryManager
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.util.Rational
import android.view.SurfaceHolder
import android.view.SurfaceView
import android.view.WindowManager
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.annotation.OptIn
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.scaleOut
import androidx.compose.animation.slideInHorizontally
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutHorizontally
import androidx.compose.animation.slideOutVertically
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
import androidx.compose.material.icons.automirrored.rounded.VolumeUp
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.AspectRatio
import androidx.compose.material.icons.rounded.Brightness6
import androidx.compose.material.icons.rounded.CameraAlt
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
import androidx.compose.material.icons.rounded.SkipNext
import androidx.compose.material.icons.rounded.SkipPrevious
import androidx.compose.material.icons.rounded.Subtitles
import androidx.compose.material.icons.rounded.Tune
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Slider
import androidx.compose.material3.SliderDefaults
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
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.core.content.FileProvider
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat
import androidx.media3.common.C
import androidx.media3.common.MediaItem as Media3Item
import androidx.media3.common.MimeTypes
import androidx.media3.common.PlaybackParameters
import androidx.media3.common.Player
import androidx.media3.common.TrackSelectionOverride
import androidx.media3.common.util.UnstableApi
import androidx.media3.datasource.DefaultHttpDataSource
import androidx.media3.exoplayer.DefaultLoadControl
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.source.DefaultMediaSourceFactory
import androidx.media3.ui.AspectRatioFrameLayout
import androidx.media3.ui.CaptionStyleCompat
import androidx.media3.ui.PlayerView
import com.velox.player.VeloxApp
import com.velox.player.data.api.MediaServerApi
import com.velox.player.data.model.AppSettings
import com.velox.player.data.model.MediaItem
import com.velox.player.data.model.PlaybackResolution
import com.velox.player.data.model.PlayerEngine
import com.velox.player.ui.components.VeloxExpressiveLoader
import com.velox.player.ui.components.VeloxWavySeekbar
import com.velox.player.ui.components.YambyTrackPopup
import com.velox.player.ui.components.YambyTrackRow
import com.velox.player.ui.components.bounceClickable
import com.velox.player.ui.i18n.VeloxStrings
import com.velox.player.ui.i18n.formatYambyTrackLabels
import com.velox.player.ui.theme.LocalVeloxAccent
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
import java.io.File
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.concurrent.atomic.AtomicReference
import kotlin.math.roundToInt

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
        const val EXTRA_SERIES_ID = "series_id"
        const val EXTRA_SEASON_ID = "season_id"
        const val EXTRA_AUDIO_LANG = "audio_lang"
        const val EXTRA_SUB_LANG = "sub_lang"
    }

    private var inPipState = mutableStateOf(false)
    internal val latestSettingsRef = AtomicReference(AppSettings())
    internal var onPauseForLeave: (() -> Unit)? = null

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
        val seriesId = intent.getStringExtra(EXTRA_SERIES_ID)?.takeIf { it.isNotBlank() }
        val seasonId = intent.getStringExtra(EXTRA_SEASON_ID)?.takeIf { it.isNotBlank() }
        val audioLang = intent.getStringExtra(EXTRA_AUDIO_LANG)?.takeIf { it.isNotBlank() }
        val subLang = intent.getStringExtra(EXTRA_SUB_LANG)?.takeIf { it.isNotBlank() }
        val prefs = (application as VeloxApp).prefs

        setContent {
            VeloxTheme {
                DualEnginePlayerScreen(
                    activity = this,
                    prefs = prefs,
                    initialItemId = itemId,
                    initialTitle = title,
                    preferredSourceId = sourceId,
                    initialEngine = engine,
                    initialStartMs = startMs,
                    seriesId = seriesId,
                    seasonId = seasonId,
                    preselectedAudioLang = audioLang,
                    preselectedSubLang = subLang,
                    inPipMode = inPipState.value,
                    onEnterPip = { enterPipIfSupported() },
                    onExit = { finish() },
                )
            }
        }
    }

    override fun onPictureInPictureModeChanged(isInPictureInPictureMode: Boolean, newConfig: Configuration) {
        super.onPictureInPictureModeChanged(isInPictureInPictureMode, newConfig)
        inPipState.value = isInPictureInPictureMode
    }

    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        val st = latestSettingsRef.get()
        if (st.behaviorGoHome == "pip" && st.pipEnabled) {
            enterPipIfSupported()
        } else if (st.behaviorGoHome == "pause") {
            onPauseForLeave?.invoke()
        }
    }

    override fun onStop() {
        super.onStop()
        val st = latestSettingsRef.get()
        val inPip = Build.VERSION.SDK_INT >= Build.VERSION_CODES.N && isInPictureInPictureMode
        if (!inPip && st.behaviorGoHome == "pause") {
            onPauseForLeave?.invoke()
        }
    }

    internal fun applyPlayerDisplayPrefs(st: AppSettings) {
        requestedOrientation = when (st.playerOrient) {
            "landscape" -> ActivityInfo.SCREEN_ORIENTATION_LANDSCAPE
            "portrait" -> ActivityInfo.SCREEN_ORIENTATION_PORTRAIT
            "sensor" -> ActivityInfo.SCREEN_ORIENTATION_FULL_SENSOR
            else -> ActivityInfo.SCREEN_ORIENTATION_SENSOR_LANDSCAPE
        }
        if (st.forceHighRefreshRate) {
            runCatching {
                val disp = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) display else @Suppress("DEPRECATION") windowManager.defaultDisplay
                val best = disp?.supportedModes?.maxByOrNull { it.refreshRate }
                if (best != null) {
                    val lp = window.attributes
                    lp.preferredDisplayModeId = best.modeId
                    window.attributes = lp
                }
            }
        }
        if (st.resumeBrightness && st.savedBrightness in 0.05f..1f) {
            val lp = window.attributes
            lp.screenBrightness = st.savedBrightness
            window.attributes = lp
        }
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
@kotlin.OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun DualEnginePlayerScreen(
    activity: PlayerActivity,
    prefs: com.velox.player.data.storage.VeloxPrefs,
    initialItemId: String,
    initialTitle: String,
    preferredSourceId: String?,
    initialEngine: PlayerEngine,
    initialStartMs: Long,
    seriesId: String?,
    seasonId: String?,
    preselectedAudioLang: String?,
    preselectedSubLang: String?,
    inPipMode: Boolean,
    onEnterPip: () -> Unit,
    onExit: () -> Unit,
) {
    val scope = rememberCoroutineScope()
    var activeItemId by remember { mutableStateOf(initialItemId) }
    var activeTitle by remember { mutableStateOf(initialTitle) }
    var activeStartMs by remember { mutableLongStateOf(initialStartMs) }
    var siblingEpisodes by remember { mutableStateOf<List<MediaItem>>(emptyList()) }

    var settings by remember { mutableStateOf(AppSettings()) }
    var api by remember { mutableStateOf<MediaServerApi?>(null) }
    var resolved by remember { mutableStateOf<PlaybackResolution?>(null) }
    var loadError by remember { mutableStateOf<String?>(null) }

    var isPlaying by remember { mutableStateOf(false) }
    var isBuffering by remember { mutableStateOf(true) }
    var positionMs by remember { mutableLongStateOf(initialStartMs) }
    var durationMs by remember { mutableLongStateOf(0L) }
    var cacheSpeedText by remember { mutableStateOf("") }
    var nerdStatsText by remember { mutableStateOf("") }
    var speed by remember { mutableFloatStateOf(1.0f) }
    var holding2x by remember { mutableStateOf(false) }
    var preHoldSpeed by remember { mutableFloatStateOf(1.0f) }
    var aspectMode by remember { mutableIntStateOf(0) }

    var osdVisible by remember { mutableStateOf(true) }
    var locked by remember { mutableStateOf(false) }
    var osdTick by remember { mutableIntStateOf(0) }

    var tracks by remember { mutableStateOf<List<PlayerTrackEntry>>(emptyList()) }
    var secondarySubId by remember { mutableStateOf("no") }
    var openPopup by remember { mutableStateOf<String?>(null) } // "audio" | "sub" | "dual_sub" | null
    var showSubStyleSheet by remember { mutableStateOf(false) }

    var hudType by remember { mutableStateOf<String?>(null) }
    var hudValue by remember { mutableFloatStateOf(0.5f) }
    var hudText by remember { mutableStateOf("") }

    var clockText by remember { mutableStateOf("") }
    var batteryPct by remember { mutableIntStateOf(-1) }

    var exoPlayer by remember { mutableStateOf<ExoPlayer?>(null) }
    var exoPlayerView by remember { mutableStateOf<PlayerView?>(null) }
    var mpvReady by remember { mutableStateOf(false) }
    val latestResolvedRef = remember { AtomicReference<PlaybackResolution?>(null) }
    val mpvObserverRef = remember { AtomicReference<MPVLib.EventObserver?>(null) }

    val strings = remember(settings.language) { VeloxStrings(settings.language == "th") }
    val accent = LocalVeloxAccent.current
    val audioMgr = remember { activity.getSystemService(Context.AUDIO_SERVICE) as AudioManager }
    val batteryMgr = remember { activity.getSystemService(Context.BATTERY_SERVICE) as BatteryManager }
    val speedSteps = remember { listOf(0.5f, 0.75f, 1.0f, 1.25f, 1.5f, 2.0f, 2.5f, 3.0f) }

    val currentEpIndex = siblingEpisodes.indexOfFirst { it.id == activeItemId }
    val hasPrevEp = currentEpIndex > 0
    val hasNextEp = currentEpIndex >= 0 && currentEpIndex < siblingEpisodes.lastIndex

    fun bumpOsd() {
        osdVisible = true
        osdTick++
    }

    fun flashToast(msg: String) {
        hudType = "toast"
        hudText = msg
        scope.launch {
            delay(1100)
            if (hudType == "toast" && hudText == msg) hudType = null
        }
    }

    // Load settings, active server, sibling episodes & playback URL
    LaunchedEffect(activeItemId) {
        isBuffering = true
        loadError = null
        val st = prefs.getSettings()
        settings = st
        activity.latestSettingsRef.set(st)
        activity.applyPlayerDisplayPrefs(st)
        if (st.mpvForce169 && aspectMode == 0) aspectMode = 2
        val srv = prefs.getActiveServer()
        if (srv == null) {
            loadError = "ไม่พบเซิร์ฟเวอร์ที่เชื่อมต่อ"
            return@LaunchedEffect
        }
        val a = MediaServerApi(srv.copy(allowInsecureSsl = st.ignoreSslErrors))
        api = a
        if (siblingEpisodes.isEmpty() && !seriesId.isNullOrBlank()) {
            siblingEpisodes = runCatching { a.getEpisodes(seriesId, seasonId) }.getOrDefault(emptyList())
        }
        runCatching { a.resolvePlayback(activeItemId, if (activeItemId == initialItemId) preferredSourceId else null) }
            .onSuccess { res ->
                latestResolvedRef.set(res)
                resolved = res
                if (initialEngine == PlayerEngine.MPV && mpvReady) {
                    MPVLib.command(arrayOf("loadfile", res.streamUrl, "replace"))
                } else if (initialEngine == PlayerEngine.EXO && exoPlayer != null) {
                    exoPlayer?.setMediaItem(buildExoMediaItem(res), activeStartMs)
                    exoPlayer?.prepare()
                    exoPlayer?.play()
                }
            }
            .onFailure { loadError = it.message ?: "ไม่สามารถเปิดไฟล์วิดีโอได้" }
    }

    // Auto-hide OSD
    LaunchedEffect(osdVisible, osdTick, openPopup, showSubStyleSheet, locked) {
        if (osdVisible && openPopup == null && !showSubStyleSheet && !locked) {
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

    // Progress reporter
    LaunchedEffect(resolved, activeItemId) {
        val res = resolved ?: return@LaunchedEffect
        val a = api ?: return@LaunchedEffect
        while (true) {
            delay(15_000)
            if (positionMs > 0) {
                a.reportProgress(activeItemId, res.mediaSourceId, res.playSessionId, positionMs * 10_000L, !isPlaying, false)
            }
        }
    }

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

    fun takeScreenshot() {
        if (initialEngine != PlayerEngine.MPV || !mpvReady) {
            flashToast(if (strings.isThai) "แคปภาพรองรับบน MPV" else "Screenshot supported on MPV")
            return
        }
        if (settings.screenshotPause) {
            runCatching { MPVLib.setPropertyBoolean("pause", true) }
        }
        runCatching {
            val pubDir = File(Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_PICTURES), "Velox")
            val dir = if (pubDir.exists() || pubDir.mkdirs()) pubDir else File(activity.getExternalFilesDir(Environment.DIRECTORY_PICTURES), "Velox").apply { mkdirs() }
            val out = File(dir, "velox_${System.currentTimeMillis()}.png")
            val mode = if (settings.screenshotCut) "subtitles" else "window"
            MPVLib.command(arrayOf("screenshot-to-file", out.absolutePath, mode))
            flashToast(if (strings.isThai) "บันทึกภาพหน้าจอแล้ว" else "Screenshot saved")
            if (settings.screenshotShare) {
                scope.launch {
                    delay(300)
                    if (out.exists()) {
                        runCatching {
                            val uri = FileProvider.getUriForFile(activity, "${activity.packageName}.fileprovider", out)
                            val share = Intent(Intent.ACTION_SEND).apply {
                                type = "image/png"
                                putExtra(Intent.EXTRA_STREAM, uri)
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            }
                            activity.startActivity(Intent.createChooser(share, if (strings.isThai) "แชร์ภาพหน้าจอ" else "Share Screenshot"))
                        }
                    }
                }
            }
        }.onFailure {
            flashToast(if (strings.isThai) "บันทึกภาพไม่สำเร็จ" else "Screenshot failed")
        }
    }

    fun switchEpisode(ep: MediaItem) {
        activeItemId = ep.id
        activeTitle = "${ep.seriesName.orEmpty()} • ${ep.episodeCode} : ${ep.name}".trim(' ', '•')
        activeStartMs = 0L
        positionMs = 0L
        durationMs = 0L
        flashToast(ep.episodeCode.ifBlank { ep.name })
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

    // Poll MPV state + live cache-speed
    LaunchedEffect(mpvReady) {
        if (initialEngine != PlayerEngine.MPV || !mpvReady) return@LaunchedEffect
        var tickCount = 0
        while (true) {
            val pos = runCatching { MPVLib.getPropertyDouble("time-pos") }.getOrNull()
            val dur = runCatching { MPVLib.getPropertyDouble("duration") }.getOrNull()
            val paused = runCatching { MPVLib.getPropertyBoolean("pause") }.getOrNull()
            val cachePause = runCatching { MPVLib.getPropertyBoolean("paused-for-cache") }.getOrNull()
            val bps = runCatching { MPVLib.getPropertyDouble("cache-speed") }.getOrNull()
            if (pos != null && pos >= 0) positionMs = (pos * 1000).toLong()
            if (dur != null && dur > 0) durationMs = (dur * 1000).toLong()
            if (paused != null) isPlaying = !paused
            isBuffering = (cachePause == true) || (durationMs == 0L)
            if (bps != null && bps > 0) {
                cacheSpeedText = if (bps >= 1024 * 1024) {
                    String.format(Locale.US, "%.2f MB/s", bps / (1024 * 1024))
                } else {
                    "${(bps / 1024).roundToInt()} KB/s"
                }
            }
            if (settings.mpvDebugStats && tickCount % 2 == 0) {
                val vc = runCatching { MPVLib.getPropertyString("video-codec") }.getOrNull().orEmpty()
                val vw = runCatching { MPVLib.getPropertyInt("width") }.getOrNull() ?: 0
                val vh = runCatching { MPVLib.getPropertyInt("height") }.getOrNull() ?: 0
                val fps = runCatching { MPVLib.getPropertyDouble("estimated-vf-fps") }.getOrNull() ?: 0.0
                val hw = runCatching { MPVLib.getPropertyString("hwdec-current") }.getOrNull().orEmpty().ifBlank { "sw" }
                val ac = runCatching { MPVLib.getPropertyString("audio-codec-name") }.getOrNull().orEmpty()
                nerdStatsText = buildString {
                    append("MPV • $hw • ${vw}×${vh} @ ${String.format(Locale.US, "%.1f", fps)}fps\n")
                    append("V: $vc | A: $ac")
                    if (cacheSpeedText.isNotEmpty()) append(" | $cacheSpeedText")
                }
            }
            if (tickCount % 4 == 0) refreshMpvTracks()
            tickCount++
            delay(400)
        }
    }

    // Poll ExoPlayer state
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

    DisposableEffect(Unit) {
        activity.onPauseForLeave = {
            if (initialEngine == PlayerEngine.EXO) {
                exoPlayer?.pause()
            } else if (mpvReady) {
                runCatching { MPVLib.setPropertyBoolean("pause", true) }
            }
        }
        onDispose {
            activity.onPauseForLeave = null
            val res = resolved
            val a = api
            if (res != null && a != null && positionMs > 0) {
                scope.launch {
                    a.reportProgress(activeItemId, res.mediaSourceId, res.playSessionId, positionMs * 10_000L, true, true)
                }
            }
            exoPlayer?.release()
            exoPlayer = null
            if (mpvReady) {
                mpvObserverRef.getAndSet(null)?.let { runCatching { MPVLib.removeObserver(it) } }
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
                        val loadControl = DefaultLoadControl.Builder()
                            .setBufferDurationsMs(
                                15_000,
                                (settings.videoCacheTime * 1000).coerceIn(30_000, 180_000),
                                1500,
                                3000,
                            )
                            .build()
                        val player = ExoPlayer.Builder(ctx)
                            .setLoadControl(loadControl)
                            .setMediaSourceFactory(DefaultMediaSourceFactory(httpFactory))
                            .build().apply {
                                val prefAudio = expandLangList(preselectedAudioLang ?: settings.preferredAudioLang)
                                val prefSub = preselectedSubLang ?: settings.preferredSubLang
                                val paramsBuilder = trackSelectionParameters.buildUpon()
                                    .setPreferredAudioLanguages(*prefAudio.toTypedArray())
                                if (prefSub == "off") {
                                    paramsBuilder.setTrackTypeDisabled(C.TRACK_TYPE_TEXT, true)
                                } else {
                                    paramsBuilder
                                        .setTrackTypeDisabled(C.TRACK_TYPE_TEXT, false)
                                        .setPreferredTextLanguages(*expandLangList(prefSub).toTypedArray())
                                }
                                trackSelectionParameters = paramsBuilder.build()
                                setMediaItem(buildExoMediaItem(activeRes), activeStartMs)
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
                            exoPlayerView = this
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
                                        settings.subColorHex.toInt(),
                                        if (settings.subBackground) 0x99000000.toInt() else AndroidColor.TRANSPARENT,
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
                        pv.subtitleView?.setFractionalTextSize((settings.subFontSize / 950f).coerceIn(0.035f, 0.08f))
                        pv.subtitleView?.setBottomPaddingFraction((settings.subBottomMargin / 260f).coerceIn(0.04f, 0.25f))
                    },
                )
            } else {
                AndroidView(
                    modifier = Modifier.fillMaxSize(),
                    factory = { ctx ->
                        SurfaceView(ctx).apply {
                            holder.addCallback(object : SurfaceHolder.Callback {
                                override fun surfaceCreated(holder: SurfaceHolder) {
                                    if (!mpvReady) {
                                        runCatching {
                                            val mpvConfigDir = prepareMpvConfigDir(ctx.applicationContext)
                                            MPVLib.create(ctx.applicationContext)
                                            MPVLib.setOptionString("config", "yes")
                                            MPVLib.setOptionString("config-dir", mpvConfigDir.absolutePath)
                                            if (settings.mpvTurboStartup) {
                                                MPVLib.setOptionString("profile", "fast")
                                                MPVLib.setOptionString("demuxer-lavf-probescore", "15")
                                                MPVLib.setOptionString("demuxer-mkv-probe-start-time", "no")
                                                MPVLib.setOptionString("demuxer-mkv-probe-video-duration", "no")
                                                val maxBytes = settings.mpvCacheMb * 1048576
                                                MPVLib.setOptionString("cache", "yes")
                                                MPVLib.setOptionString("cache-pause", "yes")
                                                MPVLib.setOptionString("cache-secs", "${settings.videoCacheTime}")
                                                MPVLib.setOptionString("demuxer-max-bytes", "$maxBytes")
                                                MPVLib.setOptionString("demuxer-max-back-bytes", "${maxBytes / 4}")
                                            }
                                            MPVLib.setOptionString("vo", if (settings.mpvGpuNext) "gpu-next" else "gpu")
                                            MPVLib.setOptionString("gpu-context", "android")
                                            MPVLib.setOptionString("opengl-es", "yes")
                                            MPVLib.setOptionString("hwdec", settings.mpvHwdec)
                                            MPVLib.setOptionString("hwdec-codecs", "h264,hevc,mpeg4,mpeg2video,vp8,vp9,av1")
                                            MPVLib.setOptionString("ao", "audiotrack,opensles")
                                            MPVLib.setOptionString("tls-verify", if (settings.ignoreSslErrors) "no" else "yes")
                                            MPVLib.setOptionString("volume-max", "200")
                                            MPVLib.setOptionString("volume", "${(100 + settings.volumeBoost).coerceIn(100, 200)}")
                                            if (settings.mpvForceStereo) {
                                                MPVLib.setOptionString("audio-channels", "stereo")
                                            }
                                            if (settings.mpvDeband) {
                                                MPVLib.setOptionString("deband", "yes")
                                            }
                                            if (settings.mpvForce169) {
                                                MPVLib.setOptionString("video-aspect-override", "16:9")
                                            }
                                            MPVLib.setOptionString("sub-fonts-dir", "/system/fonts")
                                            MPVLib.setOptionString("sub-visibility", "yes")
                                            MPVLib.setOptionString("sub-auto", "fuzzy")
                                            MPVLib.setOptionString("sub-codepage", "utf8")
                                            MPVLib.setOptionString("sub-ass", "yes")
                                            MPVLib.setOptionString("sub-ass-force-margins", if (settings.mpvAssForceMargin) "yes" else "no")
                                            MPVLib.setOptionString("sub-scale-with-window", "no")
                                            MPVLib.setOptionString("sub-scale-by-window", "yes")
                                            MPVLib.setOptionString("sub-font-size", settings.subFontSize.toInt().toString())
                                            MPVLib.setOptionString("sub-color", String.format(Locale.US, "#%06X", settings.subColorHex and 0xFFFFFF))
                                            MPVLib.setOptionString("sub-back-color", if (settings.subBackground) "#99000000" else "#00000000")
                                            MPVLib.setOptionString("sub-border-size", String.format(Locale.US, "%.1f", settings.subBorderSize))
                                            MPVLib.setOptionString("sub-shadow-offset", String.format(Locale.US, "%.1f", settings.subShadowOffset))
                                            MPVLib.setOptionString("sub-shadow-color", "#000000")
                                            MPVLib.setOptionString("sub-margin-y", settings.subBottomMargin.toInt().toString())
                                            MPVLib.setOptionString("stretch-image-subs-to-screen", if (settings.mpvStretchImageSubs) "yes" else "no")
                                            MPVLib.setOptionString("alang", expandLangCodes(preselectedAudioLang ?: settings.preferredAudioLang))
                                            if (preselectedSubLang == "off") {
                                                MPVLib.setOptionString("sid", "no")
                                            } else {
                                                MPVLib.setOptionString("slang", expandLangCodes(preselectedSubLang ?: settings.preferredSubLang))
                                            }
                                            if (activeStartMs > 0L) {
                                                MPVLib.setOptionString("start", String.format(Locale.US, "%.2f", activeStartMs / 1000.0))
                                            }
                                            MPVLib.init()
                                            val observer = object : MPVLib.EventObserver {
                                                override fun eventProperty(property: String) {}
                                                override fun eventProperty(property: String, value: Long) {}
                                                override fun eventProperty(property: String, value: Boolean) {}
                                                override fun eventProperty(property: String, value: String) {}
                                                override fun eventProperty(property: String, value: Double) {}
                                                override fun event(eventId: Int) {
                                                    if (eventId == MPVLib.MPV_EVENT_FILE_LOADED) {
                                                        val curRes = latestResolvedRef.get()
                                                        curRes?.externalSubtitles?.forEach { (url, st) ->
                                                            runCatching {
                                                                MPVLib.command(arrayOf("sub-add", url, "auto", st.bestTitle, st.language ?: "und"))
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                            mpvObserverRef.set(observer)
                                            MPVLib.addObserver(observer)
                                            MPVLib.attachSurface(holder.surface)
                                            MPVLib.command(arrayOf("loadfile", activeRes.streamUrl))
                                            mpvReady = true
                                        }.onFailure { e ->
                                            loadError = "MPV Error: ${e.message}"
                                        }
                                    } else {
                                        MPVLib.attachSurface(holder.surface)
                                    }
                                }

                                override fun surfaceChanged(holder: SurfaceHolder, format: Int, width: Int, height: Int) {
                                    if (mpvReady) MPVLib.setPropertyString("android-surface-size", "${width}x${height}")
                                }

                                override fun surfaceDestroyed(holder: SurfaceHolder) {
                                    if (mpvReady) MPVLib.detachSurface()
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

        // Gesture Layer
        if (!inPipMode) {
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .pointerInput(locked, durationMs, positionMs, settings) {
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
                                val action = when {
                                    offset.x < size.width / 3f -> settings.doucliLeft
                                    offset.x > (size.width * 2f) / 3f -> settings.doucliRight
                                    else -> settings.doucliCenter
                                }
                                when (action) {
                                    "rewind" -> {
                                        seekToMs(positionMs - settings.rewindSeconds * 1000L)
                                        flashToast("-${settings.rewindSeconds}s")
                                    }
                                    "forward" -> {
                                        seekToMs(positionMs + settings.forwardSeconds * 1000L)
                                        flashToast("+${settings.forwardSeconds}s")
                                    }
                                    "pause" -> togglePlayPause()
                                }
                            },
                            onLongPress = {
                                if (locked || !settings.longPressSpeedup) return@detectTapGestures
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
                    .pointerInput(locked, settings.gestureLeft, settings.gestureRight, settings.resumeBrightness) {
                        var activeMode = "off"
                        var curVal = 0.5f
                        detectVerticalDragGestures(
                            onDragStart = { start ->
                                if (locked) return@detectVerticalDragGestures
                                activeMode = if (start.x < size.width / 2f) settings.gestureLeft else settings.gestureRight
                                if (activeMode == "off") return@detectVerticalDragGestures
                                curVal = if (activeMode == "brightness") {
                                    activity.window.attributes.screenBrightness.let { if (it < 0f) 0.5f else it }
                                } else {
                                    val max = audioMgr.getStreamMaxVolume(AudioManager.STREAM_MUSIC).coerceAtLeast(1)
                                    audioMgr.getStreamVolume(AudioManager.STREAM_MUSIC).toFloat() / max
                                }
                                hudType = activeMode
                                hudValue = curVal
                            },
                            onVerticalDrag = { change, dragAmount ->
                                if (locked || activeMode == "off") return@detectVerticalDragGestures
                                change.consume()
                                curVal = (curVal - dragAmount / 520f).coerceIn(0.01f, 1f)
                                hudValue = curVal
                                if (activeMode == "brightness") {
                                    val lp = activity.window.attributes
                                    lp.screenBrightness = curVal
                                    activity.window.attributes = lp
                                } else {
                                    val max = audioMgr.getStreamMaxVolume(AudioManager.STREAM_MUSIC).coerceAtLeast(1)
                                    audioMgr.setStreamVolume(AudioManager.STREAM_MUSIC, (curVal * max).toInt(), 0)
                                }
                            },
                            onDragEnd = {
                                if (activeMode == "brightness" && settings.resumeBrightness) {
                                    val saved = curVal.coerceIn(0.05f, 1f)
                                    scope.launch { prefs.updateSettings { it.copy(savedBrightness = saved) } }
                                }
                                hudType = null
                            },
                            onDragCancel = { hudType = null },
                        )
                    }
                    .pointerInput(locked, durationMs, settings.gestureProgress) {
                        var seekTarget = 0L
                        detectHorizontalDragGestures(
                            onDragStart = {
                                if (locked || !settings.gestureProgress || durationMs <= 0L) return@detectHorizontalDragGestures
                                seekTarget = positionMs
                                hudType = "seek"
                                hudText = "${formatMs(seekTarget)} / ${formatMs(durationMs)}"
                            },
                            onHorizontalDrag = { change, dragAmount ->
                                if (locked || !settings.gestureProgress || durationMs <= 0L) return@detectHorizontalDragGestures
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

        // Expressive 120FPS Buffering Loader
        if (isBuffering && loadError == null) {
            VeloxExpressiveLoader(
                dotSize = 10.dp,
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

        // Opposite-side Yamby Vertical Pill HUD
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
                    imageVector = if (isBright) Icons.Rounded.Brightness6 else Icons.AutoMirrored.Rounded.VolumeUp,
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

        // Background Scrim for OSD
        AnimatedVisibility(
            visible = osdVisible && !inPipMode && loadError == null && !locked,
            enter = fadeIn(tween(180)),
            exit = fadeOut(tween(180)),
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
            )
        }

        // Locked state button
        AnimatedVisibility(
            visible = osdVisible && !inPipMode && loadError == null && locked,
            enter = slideInHorizontally(tween(220)) { -it } + fadeIn(),
            exit = slideOutHorizontally(tween(200)) { -it } + fadeOut(),
            modifier = Modifier
                .align(Alignment.CenterStart)
                .padding(start = 22.dp),
        ) {
            PlayerCircleIcon(icon = Icons.Rounded.Lock, onClick = { locked = false; bumpOsd() })
        }

        val showUnlockedOsd = osdVisible && !inPipMode && loadError == null && !locked

        // 1. TOP BAR (slides down from top)
        AnimatedVisibility(
            visible = showUnlockedOsd,
            enter = slideInVertically(tween(220)) { -it } + fadeIn(tween(180)),
            exit = slideOutVertically(tween(200)) { -it } + fadeOut(tween(160)),
            modifier = Modifier.align(Alignment.TopCenter),
        ) {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 18.dp, vertical = 14.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                PlayerCircleIcon(icon = Icons.AutoMirrored.Rounded.ArrowBack, onClick = onExit)
                Spacer(Modifier.width(12.dp))
                Column(modifier = Modifier.weight(1f)) {
                    Text(
                        text = activeTitle,
                        color = Color.White,
                        fontSize = 15.5.sp,
                        fontWeight = FontWeight.Bold,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                    )
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        Text(initialEngine.label, color = accent, fontSize = 11.5.sp, fontWeight = FontWeight.SemiBold)
                        if (settings.showBufferSpeed && cacheSpeedText.isNotEmpty()) {
                            Text(cacheSpeedText, color = Color.White.copy(alpha = 0.78f), fontSize = 11.5.sp)
                        }
                    }
                }
                if (settings.pipEnabled) {
                    PlayerCircleIcon(icon = Icons.Rounded.PictureInPictureAlt, onClick = onEnterPip)
                    Spacer(Modifier.width(8.dp))
                }
                PlayerCircleIcon(
                    icon = Icons.Rounded.AspectRatio,
                    onClick = { aspectMode = (aspectMode + 1) % 3; bumpOsd() },
                )
                Spacer(Modifier.width(8.dp))
                PlayerCircleIcon(
                    icon = Icons.Rounded.Tune,
                    onClick = { showSubStyleSheet = true },
                )
                Spacer(Modifier.width(10.dp))
                if (settings.showBattery && batteryPct in 0..100) {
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
                if (settings.showTime) {
                    Text(clockText, color = Color.White, fontSize = 13.sp, fontWeight = FontWeight.SemiBold)
                }
            }
        }

        // 2. LEFT CENTER: Screenshot + Lock (slides in from left)
        AnimatedVisibility(
            visible = showUnlockedOsd,
            enter = slideInHorizontally(tween(220)) { -it } + fadeIn(tween(180)),
            exit = slideOutHorizontally(tween(200)) { -it } + fadeOut(tween(160)),
            modifier = Modifier
                .align(Alignment.CenterStart)
                .padding(start = 20.dp),
        ) {
            Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                PlayerCircleIcon(icon = Icons.Rounded.CameraAlt, onClick = { takeScreenshot() })
                PlayerCircleIcon(icon = Icons.Rounded.LockOpen, onClick = { locked = true; osdVisible = false })
            }
        }

        // 3. RIGHT CENTER: Yamby Vertical Speed Control (- / 1.0x / +) (slides in from right)
        AnimatedVisibility(
            visible = showUnlockedOsd,
            enter = slideInHorizontally(tween(220)) { it } + fadeIn(tween(180)),
            exit = slideOutHorizontally(tween(200)) { it } + fadeOut(tween(160)),
            modifier = Modifier
                .align(Alignment.CenterEnd)
                .padding(end = 18.dp),
        ) {
            Column(horizontalAlignment = Alignment.CenterHorizontally) {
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
        }

        // 4. SCREEN CENTER: Rewind / Play-Pause / Forward (scales + fades)
        AnimatedVisibility(
            visible = showUnlockedOsd,
            enter = scaleIn(tween(200), initialScale = 0.88f) + fadeIn(tween(180)),
            exit = scaleOut(tween(180), targetScale = 0.88f) + fadeOut(tween(160)),
            modifier = Modifier.align(Alignment.Center),
        ) {
            Row(
                horizontalArrangement = Arrangement.spacedBy(28.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                PlayerCircleIcon(
                    icon = Icons.Rounded.FastRewind,
                    size = 48.dp,
                    onClick = { seekToMs(positionMs - settings.rewindSeconds * 1000L); bumpOsd() },
                )
                PlayerCircleIcon(
                    icon = if (isPlaying) Icons.Rounded.Pause else Icons.Rounded.PlayArrow,
                    size = 62.dp,
                    onClick = { togglePlayPause() },
                )
                PlayerCircleIcon(
                    icon = Icons.Rounded.FastForward,
                    size = 48.dp,
                    onClick = { seekToMs(positionMs + settings.forwardSeconds * 1000L); bumpOsd() },
                )
            }
        }

        // Nerd Stats HUD overlay when mpvDebugStats is enabled
        if (settings.mpvDebugStats && initialEngine == PlayerEngine.MPV && nerdStatsText.isNotEmpty() && !inPipMode) {
            Box(
                modifier = Modifier
                    .align(Alignment.TopStart)
                    .padding(start = 18.dp, top = if (showUnlockedOsd) 68.dp else 18.dp)
                    .clip(RoundedCornerShape(8.dp))
                    .background(Color(0xB8000000))
                    .padding(horizontal = 10.dp, vertical = 6.dp),
            ) {
                Text(
                    text = nerdStatsText,
                    color = Color(0xFF86EFAC),
                    fontSize = 11.sp,
                    fontFamily = FontFamily.Monospace,
                    lineHeight = 14.sp,
                )
            }
        }

        // Skip Intro Floating Pill
        val showSkipIntroPill = !inPipMode && !locked && loadError == null &&
            settings.showSkipIntro && settings.skipIntroSec > 0 &&
            positionMs in 2_000L..(settings.skipIntroSec * 1000L)
        AnimatedVisibility(
            visible = showSkipIntroPill,
            enter = slideInHorizontally { it } + fadeIn(),
            exit = slideOutHorizontally { it } + fadeOut(),
            modifier = Modifier
                .align(Alignment.BottomEnd)
                .padding(end = 22.dp, bottom = if (showUnlockedOsd) 84.dp else 28.dp),
        ) {
            Row(
                modifier = Modifier
                    .clip(RoundedCornerShape(12.dp))
                    .background(Color(0xCC161B26))
                    .border(0.9.dp, accent.copy(alpha = 0.65f), RoundedCornerShape(12.dp))
                    .bounceClickable {
                        seekToMs(settings.skipIntroSec * 1000L)
                        flashToast(if (strings.isThai) "ข้ามช่วงแนะนำแล้ว" else "Skipped intro")
                    }
                    .padding(horizontal = 14.dp, vertical = 9.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(6.dp),
            ) {
                Text(
                    text = if (strings.isThai) "ข้ามช่วงแนะนำ" else "Skip Intro",
                    color = Color.White,
                    fontSize = 13.sp,
                    fontWeight = FontWeight.Bold,
                )
                Icon(Icons.Rounded.SkipNext, contentDescription = null, tint = accent, modifier = Modifier.size(18.dp))
            }
        }

        // Next Episode Floating Pill
        val showNextEpPill = !inPipMode && !locked && loadError == null &&
            hasNextEp && settings.nextUpSec > 0 && durationMs > 30_000L &&
            (durationMs - positionMs) in 1_000L..(settings.nextUpSec * 1000L)
        AnimatedVisibility(
            visible = showNextEpPill && !showSkipIntroPill,
            enter = slideInHorizontally { it } + fadeIn(),
            exit = slideOutHorizontally { it } + fadeOut(),
            modifier = Modifier
                .align(Alignment.BottomEnd)
                .padding(end = 22.dp, bottom = if (showUnlockedOsd) 84.dp else 28.dp),
        ) {
            Row(
                modifier = Modifier
                    .clip(RoundedCornerShape(12.dp))
                    .background(accent)
                    .bounceClickable { switchEpisode(siblingEpisodes[currentEpIndex + 1]) }
                    .padding(horizontal = 14.dp, vertical = 9.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(6.dp),
            ) {
                Text(
                    text = if (strings.isThai) "ตอนต่อไป" else "Next Episode",
                    color = VeloxColors.OnSkyAccent,
                    fontSize = 13.sp,
                    fontWeight = FontWeight.Bold,
                )
                Icon(Icons.Rounded.PlayArrow, contentDescription = null, tint = VeloxColors.OnSkyAccent, modifier = Modifier.size(18.dp))
            }
        }

        // 5. BOTTOM BAR (slides up from bottom) with Prev/Next Episode + Wavy Seekbar + Audio / Sub / Dual-Sub
        AnimatedVisibility(
            visible = showUnlockedOsd,
            enter = slideInVertically(tween(220)) { it } + fadeIn(tween(180)),
            exit = slideOutVertically(tween(200)) { it } + fadeOut(tween(160)),
            modifier = Modifier.align(Alignment.BottomCenter),
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 20.dp, vertical = 12.dp),
            ) {
                if (hasPrevEp || hasNextEp) {
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(8.dp),
                        modifier = Modifier.padding(bottom = 6.dp),
                    ) {
                        if (hasPrevEp) {
                            PlayerCircleIcon(
                                icon = Icons.Rounded.SkipPrevious,
                                size = 34.dp,
                                onClick = { switchEpisode(siblingEpisodes[currentEpIndex - 1]) },
                            )
                        }
                        if (hasNextEp) {
                            PlayerCircleIcon(
                                icon = Icons.Rounded.SkipNext,
                                size = 34.dp,
                                onClick = { switchEpisode(siblingEpisodes[currentEpIndex + 1]) },
                            )
                        }
                    }
                }
                Row(verticalAlignment = Alignment.CenterVertically) {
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
                    Spacer(Modifier.width(8.dp))
                    PlayerCircleIcon(
                        icon = Icons.Rounded.ClosedCaption,
                        onClick = {
                            if (initialEngine == PlayerEngine.MPV) refreshMpvTracks()
                            openPopup = "sub"
                        },
                    )
                    if (initialEngine == PlayerEngine.MPV) {
                        Spacer(Modifier.width(8.dp))
                        PlayerCircleIcon(
                            icon = Icons.Rounded.Subtitles,
                            onClick = {
                                refreshMpvTracks()
                                openPopup = "dual_sub"
                            },
                        )
                    }
                }
            }
        }

        // Yamby Auto-Height 2-Line Audio / Subtitle / Dual-Subtitle Popups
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
        } else if (openPopup == "dual_sub") {
            val subList = tracks.filter { it.type == "sub" }
            val rows = buildList<YambyTrackRow<String>> {
                add(YambyTrackRow<String>("no", if (strings.isThai) "ปิดซับ 2 ภาษา (ซับรอง)" else "Off (Dual Sub)", null, secondarySubId == "no"))
                subList.forEach { t ->
                    val (pri, sec) = formatYambyTrackLabels(t.lang, t.title, t.codec, strings.isThai, "Subtitle #${t.id}")
                    add(YambyTrackRow<String>(t.id, pri, sec, secondarySubId == t.id))
                }
            }
            YambyTrackPopup<String>(
                rows = rows,
                onDismiss = { openPopup = null; bumpOsd() },
                onSelect = { sid ->
                    secondarySubId = sid
                    if (mpvReady) MPVLib.setPropertyString("secondary-sid", sid)
                },
            )
        }

        // In-Player Subtitle Style Sheet (live MPV & ExoPlayer updates!)
        if (showSubStyleSheet) {
            ModalBottomSheet(
                onDismissRequest = { showSubStyleSheet = false; bumpOsd() },
                containerColor = VeloxColors.Surface,
            ) {
                Column(modifier = Modifier.padding(horizontal = 20.dp, vertical = 8.dp)) {
                    Text(
                        text = if (strings.isThai) "ปรับแต่งซับไตเติล" else "Subtitle Style",
                        color = Color.White,
                        fontSize = 17.sp,
                        fontWeight = FontWeight.Bold,
                    )
                    Spacer(Modifier.height(12.dp))
                    Text(
                        text = "${if (strings.isThai) "ขนาดตัวอักษร" else "Size"}: ${settings.subFontSize.roundToInt()}",
                        color = VeloxColors.SkyAccent,
                        fontSize = 13.5.sp,
                    )
                    Slider(
                        value = settings.subFontSize,
                        onValueChange = { v ->
                            settings = settings.copy(subFontSize = v)
                            if (mpvReady) MPVLib.setPropertyInt("sub-font-size", v.roundToInt())
                            exoPlayerView?.subtitleView?.setFractionalTextSize((v / 950f).coerceIn(0.035f, 0.08f))
                            scope.launch { prefs.updateSettings { it.copy(subFontSize = v) } }
                        },
                        valueRange = 28f..76f,
                        colors = SliderDefaults.colors(thumbColor = VeloxColors.SkyAccent, activeTrackColor = VeloxColors.SkyAccent),
                    )
                    Text(
                        text = "${if (strings.isThai) "ระยะขอบล่าง" else "Bottom Margin"}: ${settings.subBottomMargin.roundToInt()}",
                        color = VeloxColors.SkyAccent,
                        fontSize = 13.5.sp,
                    )
                    Slider(
                        value = settings.subBottomMargin,
                        onValueChange = { v ->
                            settings = settings.copy(subBottomMargin = v)
                            if (mpvReady) MPVLib.setPropertyInt("sub-margin-y", v.roundToInt())
                            exoPlayerView?.subtitleView?.setBottomPaddingFraction((v / 260f).coerceIn(0.04f, 0.25f))
                            scope.launch { prefs.updateSettings { it.copy(subBottomMargin = v) } }
                        },
                        valueRange = 8f..72f,
                        colors = SliderDefaults.colors(thumbColor = VeloxColors.SkyAccent, activeTrackColor = VeloxColors.SkyAccent),
                    )
                    Spacer(Modifier.height(18.dp))
                }
            }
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
            .bounceClickable(scaleDown = 0.88f, onClick = onClick),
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

/**
 * Android libmpv lacks fontconfig; libass requires config-dir/subfont.ttf + sub-fonts-dir=/system/fonts
 * to render SRT/ASS/VTT subtitles, using Android's native looped Thai system font.
 */
private fun prepareMpvConfigDir(context: Context): File {
    val dir = File(context.filesDir, "mpv").apply { mkdirs() }
    val subfont = File(dir, "subfont.ttf")
    if (!subfont.exists() || subfont.length() < 1024L) {
        val candidates = listOf(
            "/system/fonts/NotoSansThai-Regular.ttf",
            "/system/fonts/NotoSansThaiUI-Regular.ttf",
            "/system/fonts/DroidSansThai.ttf",
            "/system/fonts/NotoSerifThai-Regular.ttf",
            "/system/fonts/Roboto-Regular.ttf",
        )
        val src = candidates.map(::File).firstOrNull { it.exists() && it.canRead() && it.length() > 1024L }
            ?: File("/system/fonts").listFiles()?.firstOrNull {
                it.isFile && it.canRead() && it.name.endsWith(".ttf", ignoreCase = true) && it.length() > 1024L
            }
        if (src != null) {
            runCatching { src.copyTo(subfont, overwrite = true) }
        }
    }
    return dir
}

private fun expandLangList(raw: String): List<String> {
    val c = raw.trim().lowercase(Locale.US)
    return when (c) {
        "th", "tha", "thai" -> listOf("th", "tha", "thai")
        "en", "eng", "english" -> listOf("en", "eng")
        "ja", "jpn", "japanese" -> listOf("ja", "jpn")
        "zh", "zho", "chi", "chinese" -> listOf("zh", "zho", "chi")
        "ko", "kor", "korean" -> listOf("ko", "kor")
        "" -> listOf("th", "tha", "en", "eng")
        else -> listOf(c)
    }
}

private fun expandLangCodes(raw: String): String = expandLangList(raw).joinToString(",")

private fun buildExoMediaItem(res: PlaybackResolution): Media3Item {
    val subs = res.externalSubtitles.map { (url, st) ->
        val mime = when (st.codec?.lowercase(Locale.US)) {
            "ass", "ssa" -> MimeTypes.TEXT_SSA
            "vtt", "webvtt" -> MimeTypes.TEXT_VTT
            "ttml" -> MimeTypes.APPLICATION_TTML
            else -> MimeTypes.APPLICATION_SUBRIP
        }
        Media3Item.SubtitleConfiguration.Builder(Uri.parse(url))
            .setMimeType(mime)
            .setLanguage(st.language)
            .setLabel(st.bestTitle)
            .build()
    }
    return Media3Item.Builder()
        .setUri(res.streamUrl)
        .setSubtitleConfigurations(subs)
        .build()
}
