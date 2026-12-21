package com.velox.player.ui.screens

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.os.Build
import android.widget.Toast
import androidx.activity.compose.BackHandler
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.core.CubicBezierEasing
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInHorizontally
import androidx.compose.animation.slideOutHorizontally
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material.icons.automirrored.rounded.VolumeUp
import androidx.compose.material.icons.rounded.Animation
import androidx.compose.material.icons.rounded.AspectRatio
import androidx.compose.material.icons.rounded.AutoAwesome
import androidx.compose.material.icons.rounded.Backup
import androidx.compose.material.icons.rounded.BatteryStd
import androidx.compose.material.icons.rounded.BlurOn
import androidx.compose.material.icons.rounded.Bolt
import androidx.compose.material.icons.rounded.Brightness6
import androidx.compose.material.icons.rounded.BrightnessAuto
import androidx.compose.material.icons.rounded.Cached
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.ClosedCaption
import androidx.compose.material.icons.rounded.ColorLens
import androidx.compose.material.icons.rounded.ContentCopy
import androidx.compose.material.icons.rounded.ContentPaste
import androidx.compose.material.icons.rounded.Crop
import androidx.compose.material.icons.rounded.DarkMode
import androidx.compose.material.icons.rounded.DeleteOutline
import androidx.compose.material.icons.rounded.Dns
import androidx.compose.material.icons.rounded.FastForward
import androidx.compose.material.icons.rounded.FastRewind
import androidx.compose.material.icons.rounded.FilterList
import androidx.compose.material.icons.rounded.FormatColorText
import androidx.compose.material.icons.rounded.FormatSize
import androidx.compose.material.icons.rounded.GraphicEq
import androidx.compose.material.icons.rounded.Home
import androidx.compose.material.icons.rounded.Image
import androidx.compose.material.icons.rounded.Info
import androidx.compose.material.icons.rounded.Language
import androidx.compose.material.icons.rounded.Layers
import androidx.compose.material.icons.rounded.LinearScale
import androidx.compose.material.icons.rounded.Memory
import androidx.compose.material.icons.rounded.Palette
import androidx.compose.material.icons.rounded.PauseCircleOutline
import androidx.compose.material.icons.rounded.PictureInPictureAlt
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.PlayCircleOutline
import androidx.compose.material.icons.rounded.QueryStats
import androidx.compose.material.icons.rounded.Restore
import androidx.compose.material.icons.rounded.Schedule
import androidx.compose.material.icons.rounded.ScreenRotation
import androidx.compose.material.icons.rounded.Screenshot
import androidx.compose.material.icons.rounded.Security
import androidx.compose.material.icons.rounded.Share
import androidx.compose.material.icons.rounded.SkipNext
import androidx.compose.material.icons.rounded.Speed
import androidx.compose.material.icons.rounded.StarOutline
import androidx.compose.material.icons.rounded.Subtitles
import androidx.compose.material.icons.rounded.Swipe
import androidx.compose.material.icons.rounded.SystemUpdate
import androidx.compose.material.icons.rounded.Timer
import androidx.compose.material.icons.rounded.TouchApp
import androidx.compose.material.icons.rounded.Tune
import androidx.compose.material.icons.rounded.VerticalAlignBottom
import androidx.compose.material.icons.rounded.VideoLibrary
import androidx.compose.material.icons.rounded.Wallpaper
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.RadioButton
import androidx.compose.material3.RadioButtonDefaults
import androidx.compose.material3.Slider
import androidx.compose.material3.SliderDefaults
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil3.SingletonImageLoader
import com.velox.player.BuildConfig
import com.velox.player.data.api.MediaServerApi
import com.velox.player.data.model.AppSettings
import com.velox.player.data.model.PlayerEngine
import com.velox.player.data.model.UpdateInfo
import com.velox.player.data.storage.VeloxPrefs
import com.velox.player.ui.components.VeloxExpressiveLoader
import com.velox.player.ui.components.VeloxUpdateDialog
import com.velox.player.ui.i18n.VeloxStrings
import com.velox.player.ui.theme.LocalVeloxAccent
import com.velox.player.ui.theme.LocalVeloxIsDark
import com.velox.player.ui.theme.themeAccentColor
import com.velox.player.ui.theme.yambySwitchColors
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.File
import java.util.Locale
import kotlin.math.roundToInt

private enum class SettingsPage {
    HUB,
    APPEARANCE,
    CACHE,
    LIBRARY,
    INTERACTIVE,
    PLAYER,
    MPV,
    SCREENSHOT,
    BACKUP,
    ABOUT,
}

private data class ChoiceOption<T>(
    val value: T,
    val label: String,
    val subtitle: String? = null,
)

private fun dirSizeBytes(dir: File): Long {
    if (!dir.exists()) return 0L
    if (dir.isFile) return dir.length()
    return dir.walkTopDown().filter { it.isFile }.sumOf { it.length() }
}

private fun cachedApksSizeBytes(cacheDir: File): Long =
    cacheDir.listFiles()
        ?.filter { it.isFile && it.name.startsWith("velox_v") && it.name.endsWith(".apk") }
        ?.sumOf { it.length() }
        ?: 0L

private fun formatMb(bytes: Long): String {
    val mb = bytes / (1024.0 * 1024.0)
    return String.format(Locale.US, "%.1f MB", mb)
}

@Composable
fun SettingsScreen(
    settings: AppSettings,
    prefs: VeloxPrefs,
    strings: VeloxStrings,
    onOpenServers: () -> Unit,
    onBack: () -> Unit,
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val accent = LocalVeloxAccent.current
    val isThai = strings.isThai
    val canMonet = Build.VERSION.SDK_INT >= Build.VERSION_CODES.S

    var page by remember { mutableStateOf(SettingsPage.HUB) }
    var checkingUpdate by remember { mutableStateOf(false) }
    var updateInfo by remember { mutableStateOf<UpdateInfo?>(null) }
    var updateMsg by remember { mutableStateOf<String?>(null) }

    // Cache stats
    var imageCacheBytes by remember { mutableLongStateOf(0L) }
    var apkCacheBytes by remember { mutableLongStateOf(0L) }
    var cacheCalculating by remember { mutableStateOf(false) }
    var showClearCacheConfirm by remember { mutableStateOf(false) }

    // Dialog states
    var showThemeDialog by remember { mutableStateOf(false) }
    var showNightModeDialog by remember { mutableStateOf(false) }
    var showLangDialog by remember { mutableStateOf(false) }
    var showLoadingStyleDialog by remember { mutableStateOf(false) }
    var showCacheLimitDialog by remember { mutableStateOf(false) }
    var showBlurRatingDialog by remember { mutableStateOf(false) }
    var showGestureLeftDialog by remember { mutableStateOf(false) }
    var showGestureRightDialog by remember { mutableStateOf(false) }
    var showDoucliLeftDialog by remember { mutableStateOf(false) }
    var showDoucliCenterDialog by remember { mutableStateOf(false) }
    var showDoucliRightDialog by remember { mutableStateOf(false) }
    var showGoHomeDialog by remember { mutableStateOf(false) }
    var showAudioLangDialog by remember { mutableStateOf(false) }
    var showSubLangDialog by remember { mutableStateOf(false) }
    var showOrientDialog by remember { mutableStateOf(false) }
    var showPreferSourceDialog by remember { mutableStateOf(false) }
    var showSubColorDialog by remember { mutableStateOf(false) }
    var showDefaultEngineDialog by remember { mutableStateOf(false) }
    var showHwdecDialog by remember { mutableStateOf(false) }
    var showExportWarnDialog by remember { mutableStateOf(false) }
    var exportedJson by remember { mutableStateOf<String?>(null) }
    var showImportDialog by remember { mutableStateOf(false) }
    var importText by remember { mutableStateOf("") }
    var showImportConfirm by remember { mutableStateOf(false) }

    BackHandler(enabled = page != SettingsPage.HUB) {
        page = SettingsPage.HUB
    }

    suspend fun refreshCacheStats() {
        cacheCalculating = true
        val (img, apk) = withContext(Dispatchers.IO) {
            dirSizeBytes(File(context.cacheDir, "image_cache")) to cachedApksSizeBytes(context.cacheDir)
        }
        imageCacheBytes = img
        apkCacheBytes = apk
        cacheCalculating = false
    }

    LaunchedEffect(page) {
        if (page == SettingsPage.CACHE || page == SettingsPage.HUB) {
            refreshCacheStats()
        }
    }

    fun update(transform: (AppSettings) -> AppSettings) {
        scope.launch { prefs.updateSettings(transform) }
    }

    fun toast(msg: String) {
        Toast.makeText(context, msg, Toast.LENGTH_SHORT).show()
    }

    val themeLabels = remember(isThai) {
        listOf(
            "sky" to if (isThai) "ฟ้าสกาย (ค่าเริ่มต้น)" else "Sky Blue (Default)",
            "indigo" to if (isThai) "ครามอินดิโก" else "Indigo",
            "emerald" to if (isThai) "เขียวมรกต" else "Emerald",
            "rose" to if (isThai) "ชมพูโรส" else "Rose",
            "amber" to if (isThai) "เหลืองอำพัน" else "Amber",
            "violet" to if (isThai) "ม่วงไวโอเล็ต" else "Violet",
        )
    }

    val nightModeOptions = remember(isThai) {
        listOf(
            ChoiceOption("dark", if (isThai) "มืด" else "Dark"),
            ChoiceOption("light", if (isThai) "สว่าง" else "Light"),
            ChoiceOption("system", if (isThai) "โหมดกลางคืนตามระบบ" else "Follow System"),
        )
    }

    val langOptions = remember {
        listOf(
            ChoiceOption("th", "ไทย", "Thai"),
            ChoiceOption("en", "English", "อังกฤษ"),
        )
    }

    val loadingStyleOptions = remember(isThai) {
        listOf(
            ChoiceOption("dots", if (isThai) "จุดเด้ง 4 จุด" else "4 Bouncing Dots"),
            ChoiceOption("ring", if (isThai) "วงแหวนหมุน" else "Spinning Ring"),
            ChoiceOption("wave", if (isThai) "คลื่นแท่งเสียง" else "Wave Bars"),
        )
    }

    val cacheLimitOptions = remember {
        listOf(200, 400, 600, 1000, 2000).map { ChoiceOption(it, "$it MB") }
    }

    val gestureOptions = remember(isThai) {
        listOf(
            ChoiceOption("brightness", if (isThai) "ปรับความสว่างหน้าจอ" else "Brightness"),
            ChoiceOption("volume", if (isThai) "ปรับระดับเสียงระบบ" else "System Volume"),
            ChoiceOption("off", if (isThai) "ปิด" else "Off"),
        )
    }

    val doubleTapOptions = remember(isThai) {
        listOf(
            ChoiceOption("rewind", if (isThai) "ย้อนกลับอย่างรวดเร็ว" else "Rewind"),
            ChoiceOption("forward", if (isThai) "ไปข้างหน้าอย่างรวดเร็ว" else "Forward"),
            ChoiceOption("pause", if (isThai) "เล่น/หยุดชั่วคราว" else "Play / Pause"),
            ChoiceOption("off", if (isThai) "ไม่มี" else "Off"),
        )
    }

    val goHomeOptions = remember(isThai) {
        listOf(
            ChoiceOption("pause", if (isThai) "หยุดวิดีโอชั่วคราว" else "Pause Video"),
            ChoiceOption("pip", if (isThai) "เล่นใน PIP (Android 10+)" else "Play in PIP"),
            ChoiceOption("background", if (isThai) "เล่นในพื้นหลัง" else "Play in Background"),
        )
    }

    val audioLangOptions = remember(isThai) {
        listOf(
            ChoiceOption("tha", if (isThai) "ไทย (tha)" else "Thai (tha)"),
            ChoiceOption("eng", if (isThai) "อังกฤษ (eng)" else "English (eng)"),
            ChoiceOption("jpn", if (isThai) "ญี่ปุ่น (jpn)" else "Japanese (jpn)"),
            ChoiceOption("zho", if (isThai) "จีน (zho)" else "Chinese (zho)"),
            ChoiceOption("kor", if (isThai) "เกาหลี (kor)" else "Korean (kor)"),
            ChoiceOption("und", if (isThai) "ตามค่าเริ่มต้นของไฟล์" else "File Default"),
        )
    }

    val subLangOptions = remember(isThai) {
        listOf(
            ChoiceOption("tha", if (isThai) "ไทย (tha)" else "Thai (tha)"),
            ChoiceOption("eng", if (isThai) "อังกฤษ (eng)" else "English (eng)"),
            ChoiceOption("jpn", if (isThai) "ญี่ปุ่น (jpn)" else "Japanese (jpn)"),
            ChoiceOption("zho", if (isThai) "จีน (zho)" else "Chinese (zho)"),
            ChoiceOption("kor", if (isThai) "เกาหลี (kor)" else "Korean (kor)"),
            ChoiceOption("off", if (isThai) "ปิดซับเริ่มต้น" else "Off by Default"),
        )
    }

    val orientOptions = remember(isThai) {
        listOf(
            ChoiceOption("sensor_landscape", if (isThai) "แนวนอน (ตามเซนเซอร์)" else "Sensor Landscape"),
            ChoiceOption("landscape", if (isThai) "แนวนอน" else "Landscape"),
            ChoiceOption("portrait", if (isThai) "แนวตั้ง" else "Portrait"),
            ChoiceOption("sensor", if (isThai) "ตามเซนเซอร์" else "Sensor"),
        )
    }

    val subColorOptions = remember(isThai) {
        listOf(
            ChoiceOption(0xFFFFFFFFL, if (isThai) "ขาว" else "White"),
            ChoiceOption(0xFFFFE066L, if (isThai) "เหลือง" else "Yellow"),
            ChoiceOption(0xFF67E8F9L, if (isThai) "ฟ้า" else "Cyan"),
            ChoiceOption(0xFF86EFACL, if (isThai) "เขียวอ่อน" else "Light Green"),
        )
    }

    val engineOptions = remember(isThai) {
        listOf(
            ChoiceOption(
                PlayerEngine.MPV,
                "MPV",
                if (isThai) "ความเข้ากันได้ดีกว่าและรองรับคำบรรยาย ASS/PGS" else "Wider codec & ASS/PGS subtitle support",
            ),
            ChoiceOption(
                PlayerEngine.EXO,
                "ExoPlayer",
                if (isThai) "ประสิทธิภาพดีและรองรับ Dolby Vision บางโปรไฟล์" else "Lightweight Android native playback",
            ),
        )
    }

    val hwdecOptions = remember(isThai) {
        listOf(
            ChoiceOption("auto-safe", "auto-safe", if (isThai) "แนะนำ (เสถียรที่สุด)" else "Recommended"),
            ChoiceOption("mediacodec-copy", "mediacodec-copy", if (isThai) "HW+ (คัดลอกเฟรม)" else "HW+ copy-back"),
            ChoiceOption("mediacodec", "mediacodec", if (isThai) "HW (โดยตรง)" else "Direct hardware"),
            ChoiceOption("no", "no (Software)", if (isThai) "ถอดรหัสด้วย CPU" else "Software decoding"),
        )
    }

    fun <T> labelOf(options: List<ChoiceOption<T>>, value: T): String =
        options.firstOrNull { it.value == value }?.label ?: value.toString()

    val pageTitle = when (page) {
        SettingsPage.HUB -> strings.settings
        SettingsPage.APPEARANCE -> if (isThai) "รูปลักษณ์เพิ่มเติม" else "More Appearance"
        SettingsPage.CACHE -> if (isThai) "แคชรูปภาพ" else "Image Cache"
        SettingsPage.LIBRARY -> if (isThai) "คลังสื่อ" else "Library"
        SettingsPage.INTERACTIVE -> if (isThai) "การโต้ตอบและ UI" else "Interaction & UI"
        SettingsPage.PLAYER -> if (isThai) "ตั้งค่าเครื่องเล่น" else "Player Settings"
        SettingsPage.MPV -> if (isThai) "เครื่องเล่น MPV" else "MPV Player"
        SettingsPage.SCREENSHOT -> if (isThai) "จับภาพหน้าจอ" else "Screenshot"
        SettingsPage.BACKUP -> if (isThai) "สำรองข้อมูล / กู้คืนข้อมูล" else "Backup & Restore"
        SettingsPage.ABOUT -> if (isThai) "เกี่ยวกับ" else "About"
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(MaterialTheme.colorScheme.background)
            .statusBarsPadding(),
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .height(56.dp)
                .padding(horizontal = 8.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            IconButton(
                onClick = {
                    if (page == SettingsPage.HUB) onBack() else page = SettingsPage.HUB
                },
            ) {
                Icon(
                    imageVector = Icons.AutoMirrored.Rounded.ArrowBack,
                    contentDescription = null,
                    tint = MaterialTheme.colorScheme.onBackground,
                )
            }
            Text(
                text = pageTitle,
                color = MaterialTheme.colorScheme.onBackground,
                fontSize = 20.sp,
                fontWeight = FontWeight.Bold,
            )
        }

        val easing = CubicBezierEasing(0.22f, 1f, 0.36f, 1f)
        AnimatedContent(
            targetState = page,
            transitionSpec = {
                val forward = targetState != SettingsPage.HUB
                if (settings.listAnimation) {
                    if (forward) {
                        (slideInHorizontally(tween(280, easing = easing)) { it } + fadeIn(tween(200))) togetherWith
                            (slideOutHorizontally(tween(280, easing = easing)) { -it / 4 } + fadeOut(tween(180)))
                    } else {
                        (slideInHorizontally(tween(260, easing = easing)) { -it / 4 } + fadeIn(tween(200))) togetherWith
                            (slideOutHorizontally(tween(260, easing = easing)) { it } + fadeOut(tween(180)))
                    }
                } else {
                    fadeIn(tween(0)) togetherWith fadeOut(tween(0))
                }
            },
            label = "settingsSubPage",
        ) { activePage ->
            Column(
                modifier = Modifier
                    .fillMaxSize()
                    .verticalScroll(rememberScrollState())
                    .padding(bottom = 48.dp),
            ) {
                when (activePage) {
                    SettingsPage.HUB -> {
                        // 1. รูปลักษณ์
                        SettingsGroup(if (isThai) "รูปลักษณ์" else "Appearance")
                        SettingsRow(
                            icon = Icons.Rounded.ColorLens,
                            title = if (isThai) "ธีม" else "Theme",
                            subtitle = if (settings.isDynamicTheme && canMonet) {
                                if (isThai) "ธีมจะไม่มีผลหากเปิดใช้งานโมเนต์เอนจิน" else "Disabled while Monet Engine is enabled"
                            } else {
                                themeLabels.firstOrNull { it.first == settings.themeId }?.second ?: settings.themeId
                            },
                            trailing = {
                                Box(
                                    modifier = Modifier
                                        .size(22.dp)
                                        .clip(CircleShape)
                                        .background(themeAccentColor(settings.themeId))
                                        .border(1.dp, MaterialTheme.colorScheme.outline, CircleShape),
                                )
                            },
                            enabled = !(settings.isDynamicTheme && canMonet),
                            onClick = { showThemeDialog = true },
                        )
                        SettingsSwitch(
                            icon = Icons.Rounded.AutoAwesome,
                            title = if (isThai) "โมเนต์เอนจิน" else "Monet Engine",
                            subtitle = if (canMonet) {
                                if (isThai) "แยกสีธีมจากวอลเปเปอร์ของเครื่อง" else "Extract theme colors from wallpaper"
                            } else {
                                if (isThai) "ใช้ได้กับ Android 12+ เท่านั้น" else "Available on Android 12+ only"
                            },
                            checked = settings.isDynamicTheme && canMonet,
                            enabled = canMonet,
                            onCheckedChange = { v -> update { it.copy(isDynamicTheme = v) } },
                        )
                        SettingsRow(
                            icon = Icons.Rounded.DarkMode,
                            title = if (isThai) "โหมดกลางคืน" else "Night Mode",
                            subtitle = labelOf(nightModeOptions, settings.themeModeNight),
                            onClick = { showNightModeDialog = true },
                        )
                        SettingsRow(
                            icon = Icons.Rounded.Language,
                            title = if (isThai) "ภาษา" else "Language",
                            subtitle = labelOf(langOptions, settings.language),
                            onClick = { showLangDialog = true },
                        )
                        SettingsRow(
                            icon = Icons.Rounded.Palette,
                            title = if (isThai) "รูปลักษณ์เพิ่มเติม" else "More Appearance",
                            subtitle = if (isThai) "แถบนำทางลอย • แอนิเมชันรายการ • รูปแบบโหลด" else "Floating bar • Animations • Loader",
                            showArrow = true,
                            onClick = { page = SettingsPage.APPEARANCE },
                        )

                        // 2. ทั่วไป
                        SettingsGroup(if (isThai) "ทั่วไป" else "General")
                        SettingsRow(
                            icon = Icons.Rounded.Dns,
                            title = if (isThai) "จัดการเซิร์ฟเวอร์" else "Manage Servers",
                            subtitle = if (isThai) "เพิ่ม สลับ หรือลบเซิร์ฟเวอร์ Emby / Jellyfin" else "Add, switch, or remove Emby / Jellyfin servers",
                            showArrow = true,
                            onClick = onOpenServers,
                        )
                        SettingsRow(
                            icon = Icons.Rounded.Cached,
                            title = if (isThai) "แคชรูปภาพ" else "Image Cache",
                            subtitle = if (cacheCalculating) {
                                if (isThai) "กำลังคำนวณ..." else "Calculating..."
                            } else {
                                val apkPart = if (apkCacheBytes > 0L) " • APK ${formatMb(apkCacheBytes)}" else ""
                                "${formatMb(imageCacheBytes)} / ${settings.imageCacheLimitMb} MB$apkPart"
                            },
                            showArrow = true,
                            onClick = { page = SettingsPage.CACHE },
                        )
                        SettingsRow(
                            icon = Icons.Rounded.VideoLibrary,
                            title = if (isThai) "คลังสื่อ" else "Library",
                            subtitle = if (isThai) "คะแนนหน้าปก • แฟนอาร์ต • เบลอตามเรตติ้ง" else "Ratings • Fanart • Blur ratings",
                            showArrow = true,
                            onClick = { page = SettingsPage.LIBRARY },
                        )
                        SettingsSwitch(
                            icon = Icons.Rounded.Bolt,
                            title = if (isThai) "ข้ามหน้าจอเปิดตัว" else "Skip Launch Screen",
                            checked = settings.skipLaunchScreen,
                            onCheckedChange = { v -> update { it.copy(skipLaunchScreen = v) } },
                        )
                        SettingsSwitch(
                            icon = Icons.Rounded.Security,
                            title = if (isThai) "เพิกเฉยต่อข้อผิดพลาด SSL" else "Ignore SSL Errors",
                            subtitle = if (isThai) {
                                "คำเตือน: อาจเพิ่มความเสี่ยงด้านความปลอดภัย ใช้เฉพาะเซิร์ฟเวอร์ที่เชื่อถือได้เท่านั้น"
                            } else {
                                "Warning: lowers TLS security. Only use with trusted servers."
                            },
                            checked = settings.ignoreSslErrors,
                            onCheckedChange = { v -> update { it.copy(ignoreSslErrors = v) } },
                        )

                        // 3. เครื่องเล่น
                        SettingsGroup(if (isThai) "เครื่องเล่น" else "Player")
                        SettingsRow(
                            icon = Icons.Rounded.TouchApp,
                            title = if (isThai) "การโต้ตอบและ UI" else "Interaction & UI",
                            subtitle = if (isThai) "ท่าทางปัด • ดับเบิลคลิก • กดปุ่มโฮม • OSD" else "Gestures • Double-tap • Home • OSD",
                            showArrow = true,
                            onClick = { page = SettingsPage.INTERACTIVE },
                        )
                        SettingsRow(
                            icon = Icons.Rounded.PlayArrow,
                            title = if (isThai) "ตั้งค่าเครื่องเล่น" else "Player Settings",
                            subtitle = if (isThai) "ภาษาเสียง/ซับ • การหมุนจอ • ข้ามช่วงแนะนำ • แคช" else "Languages • Rotation • Skip intro • Cache",
                            showArrow = true,
                            onClick = { page = SettingsPage.PLAYER },
                        )
                        SettingsRow(
                            icon = Icons.Rounded.PlayCircleOutline,
                            title = if (isThai) "เครื่องเล่น MPV" else "MPV Player",
                            subtitle = "${settings.defaultEngine.label} • ${settings.mpvHwdec}",
                            showArrow = true,
                            onClick = { page = SettingsPage.MPV },
                        )
                        SettingsRow(
                            icon = Icons.Rounded.Screenshot,
                            title = if (isThai) "จับภาพหน้าจอ" else "Screenshot",
                            subtitle = if (isThai) "หยุดชั่วคราว • แชร์อัตโนมัติ • นำขอบดำออก" else "Pause • Share • Remove black bars",
                            showArrow = true,
                            onClick = { page = SettingsPage.SCREENSHOT },
                        )

                        // 4. ส่วนเพิ่มเติม
                        SettingsGroup(if (isThai) "ส่วนเพิ่มเติม" else "More")
                        SettingsRow(
                            icon = Icons.Rounded.Backup,
                            title = if (isThai) "สำรองข้อมูล / กู้คืนข้อมูล" else "Backup & Restore",
                            subtitle = if (isThai) "ส่งออกหรือนำเข้าการตั้งค่าและเซิร์ฟเวอร์" else "Export or restore settings & servers",
                            showArrow = true,
                            onClick = { page = SettingsPage.BACKUP },
                        )

                        // 5. เกี่ยวกับ
                        SettingsGroup(if (isThai) "เกี่ยวกับ" else "About")
                        SettingsRow(
                            icon = Icons.Rounded.Info,
                            title = if (isThai) "เกี่ยวกับ" else "About",
                            subtitle = "Velox v${BuildConfig.VERSION_NAME} (${BuildConfig.VERSION_CODE})",
                            showArrow = true,
                            onClick = { page = SettingsPage.ABOUT },
                        )
                    }

                    SettingsPage.APPEARANCE -> {
                        SettingsGroup(if (isThai) "แถบนำทางหน้าหลัก" else "Navigation Bar")
                        SettingsSwitch(
                            icon = Icons.Rounded.Layers,
                            title = if (isThai) "แทนที่การนำทางด้วยแถบเครื่องมือลอย" else "Use Floating Navigation Bar",
                            checked = settings.homeFloat,
                            onCheckedChange = { v -> update { it.copy(homeFloat = v) } },
                        )
                        SettingsSwitch(
                            icon = Icons.Rounded.LinearScale,
                            title = if (isThai) "ซ่อนแถบเครื่องมือลอยอัตโนมัติ" else "Auto-Hide Floating Bar on Scroll",
                            checked = settings.homeFloatHide,
                            enabled = settings.homeFloat,
                            onCheckedChange = { v -> update { it.copy(homeFloatHide = v) } },
                        )

                        SettingsGroup(if (isThai) "แอนิเมชัน" else "Animations")
                        SettingsSwitch(
                            icon = Icons.Rounded.Animation,
                            title = if (isThai) "เปิดใช้งานแอนิเมชันรายการ" else "Enable List Animations",
                            checked = settings.listAnimation,
                            onCheckedChange = { v -> update { it.copy(listAnimation = v) } },
                        )
                        SettingsRow(
                            icon = Icons.Rounded.AutoAwesome,
                            title = if (isThai) "แอนิเมชันกำลังโหลดที่กำหนดเอง" else "Loading Animation Style",
                            subtitle = labelOf(loadingStyleOptions, settings.loadingStyle),
                            trailing = { VeloxExpressiveLoader(dotSize = 6.dp) },
                            onClick = { showLoadingStyleDialog = true },
                        )
                    }

                    SettingsPage.CACHE -> {
                        SettingsGroup(if (isThai) "แคชรูปภาพ" else "Image Cache")
                        SettingsRow(
                            icon = Icons.Rounded.Image,
                            title = if (isThai) "พื้นที่แคชปัจจุบัน" else "Current Cache Size",
                            subtitle = if (cacheCalculating) {
                                if (isThai) "กำลังคำนวณ..." else "Calculating..."
                            } else {
                                val apkNote = if (apkCacheBytes > 0L) {
                                    if (isThai) " • ไฟล์อัปเดต ${formatMb(apkCacheBytes)}" else " • Updates ${formatMb(apkCacheBytes)}"
                                } else ""
                                if (isThai) "รูปภาพ ${formatMb(imageCacheBytes)}$apkNote" else "Images ${formatMb(imageCacheBytes)}$apkNote"
                            },
                            onClick = { scope.launch { refreshCacheStats() } },
                        )
                        SettingsRow(
                            icon = Icons.Rounded.Cached,
                            title = if (isThai) "จำกัดแคชรูปภาพ" else "Image Cache Limit",
                            subtitle = "${settings.imageCacheLimitMb} MB • ${if (isThai) "จะมีผลหลังจากการเริ่มระบบครั้งถัดไป" else "Takes effect on next app restart"}",
                            onClick = { showCacheLimitDialog = true },
                        )
                        SettingsRow(
                            icon = Icons.Rounded.DeleteOutline,
                            title = if (isThai) "ล้างแคชรูปภาพ" else "Clear Image Cache",
                            subtitle = if (isThai) "หมายเหตุ: จะทำให้เบราว์เซอร์ของคุณทำงานช้าลง!" else "Note: posters will reload next time",
                            onClick = { showClearCacheConfirm = true },
                        )
                    }

                    SettingsPage.LIBRARY -> {
                        SettingsGroup(if (isThai) "หน้าหลักและคลังสื่อ" else "Home & Library")
                        SettingsSwitch(
                            icon = Icons.Rounded.StarOutline,
                            title = if (isThai) "แสดงคะแนนบนหน้าปก" else "Show Ratings on Posters",
                            checked = settings.showRatingOnPoster,
                            onCheckedChange = { v -> update { it.copy(showRatingOnPoster = v) } },
                        )
                        SettingsSwitch(
                            icon = Icons.Rounded.AutoAwesome,
                            title = if (isThai) "แสดงแนะนำประจำวัน" else "Show Daily Recommendations",
                            subtitle = if (isThai) "อาจใช้งานไม่ได้สำหรับคลังสื่อขนาดเล็ก" else "May not show for very small libraries",
                            checked = settings.showDailyRecommend,
                            onCheckedChange = { v -> update { it.copy(showDailyRecommend = v) } },
                        )
                        SettingsSwitch(
                            icon = Icons.Rounded.Wallpaper,
                            title = if (isThai) "แสดงแฟนอาร์ต" else "Show Fanart",
                            checked = settings.showFanart,
                            onCheckedChange = { v -> update { it.copy(showFanart = v) } },
                        )

                        SettingsGroup(if (isThai) "ภาพพื้นหลังตอนซีรีส์" else "Episode Thumbnails")
                        SettingsSwitch(
                            icon = Icons.Rounded.Image,
                            title = if (isThai) "ใช้รูปตัวอย่างตอน" else "Use Episode Thumbnails",
                            subtitle = if (isThai) {
                                "เปิดใช้งานเพื่อใช้รูปตัวอย่างตอนสำหรับ 'ดูต่อ' บนหน้าจอหลัก ปิดใช้งานเพื่อใช้แฟนอาร์ตแทน"
                            } else {
                                "Use episode stills for Continue Watching on Home"
                            },
                            checked = settings.useEpThumb,
                            onCheckedChange = { v -> update { it.copy(useEpThumb = v) } },
                        )
                        SettingsSwitch(
                            icon = Icons.Rounded.Image,
                            title = if (isThai) "ใช้รูปตัวอย่างตอนสำหรับภาพพื้นหลัง" else "Episode Thumbnail in Detail",
                            subtitle = if (isThai) {
                                "เปิดใช้งานเพื่อใช้รูปตัวอย่างตอนเป็นภาพพื้นหลังของหน้ารายละเอียด ปิดใช้งานเพื่อใช้แฟนอาร์ตของซีรีส์แทน"
                            } else {
                                "Use episode still as Detail backdrop instead of series fanart"
                            },
                            checked = settings.detailUseEpThumb,
                            onCheckedChange = { v -> update { it.copy(detailUseEpThumb = v) } },
                        )

                        SettingsGroup(if (isThai) "การเบลอหน้าปก" else "Parental Blur")
                        SettingsRow(
                            icon = Icons.Rounded.BlurOn,
                            title = if (isThai) "เบลอหน้าปกตามการจัดประเภทที่เฉพาะเจาะจง" else "Blur Covers by Rating",
                            subtitle = settings.blurRating.ifBlank {
                                if (isThai) "ปิดใช้งานอยู่ (แตะเพื่อกำหนด เช่น R,NC-17,18+)" else "Disabled (tap to set e.g. R,NC-17,18+)"
                            },
                            onClick = { showBlurRatingDialog = true },
                        )
                        SettingsSlider(
                            icon = Icons.Rounded.BlurOn,
                            title = if (isThai) "รัศมีเบลอสำหรับภาพพื้นหลัง (${settings.blurRadius.roundToInt()})" else "Blur Radius (${settings.blurRadius.roundToInt()})",
                            value = settings.blurRadius,
                            range = 4f..32f,
                            onValueChange = { v -> update { it.copy(blurRadius = v) } },
                        )
                    }

                    SettingsPage.INTERACTIVE -> {
                        SettingsGroup(if (isThai) "ท่าทางควบคุมเครื่องเล่น" else "Player Gestures")
                        SettingsRow(
                            icon = Icons.Rounded.Brightness6,
                            title = if (isThai) "ปัดแนวตั้งบนหน้าจอด้านซ้าย" else "Left Vertical Swipe",
                            subtitle = labelOf(gestureOptions, settings.gestureLeft),
                            onClick = { showGestureLeftDialog = true },
                        )
                        SettingsRow(
                            icon = Icons.AutoMirrored.Rounded.VolumeUp,
                            title = if (isThai) "ปัดแนวตั้งบนหน้าจอด้านขวา" else "Right Vertical Swipe",
                            subtitle = labelOf(gestureOptions, settings.gestureRight),
                            onClick = { showGestureRightDialog = true },
                        )
                        SettingsSwitch(
                            icon = Icons.Rounded.Swipe,
                            title = if (isThai) "ปัดแนวนอนเพื่อค้นหาในวิดีโอ" else "Horizontal Swipe to Seek",
                            checked = settings.gestureProgress,
                            onCheckedChange = { v -> update { it.copy(gestureProgress = v) } },
                        )
                        SettingsSwitch(
                            icon = Icons.Rounded.Speed,
                            title = if (isThai) "กดค้างเพื่อเร่งความเร็ว" else "Long Press Speedup",
                            checked = settings.longPressSpeedup,
                            onCheckedChange = { v -> update { it.copy(longPressSpeedup = v) } },
                        )
                        SettingsSlider(
                            icon = Icons.Rounded.Speed,
                            title = if (isThai) "อัตราความเร็วเมื่อกดค้าง (${String.format(Locale.US, "%.1f", settings.longPressSpeed)}x)" else "Hold Speed (${String.format(Locale.US, "%.1f", settings.longPressSpeed)}x)",
                            value = settings.longPressSpeed,
                            range = 1.5f..3.0f,
                            enabled = settings.longPressSpeedup,
                            onValueChange = { v ->
                                val snapped = (v * 2f).roundToInt() / 2f
                                update { it.copy(longPressSpeed = snapped) }
                            },
                        )

                        SettingsGroup(if (isThai) "ดับเบิลคลิกในเครื่องเล่น" else "Double-Tap Actions")
                        SettingsRow(
                            icon = Icons.Rounded.FastRewind,
                            title = if (isThai) "ด้านซ้ายของหน้าจอ" else "Left Side",
                            subtitle = labelOf(doubleTapOptions, settings.doucliLeft),
                            onClick = { showDoucliLeftDialog = true },
                        )
                        SettingsRow(
                            icon = Icons.Rounded.PauseCircleOutline,
                            title = if (isThai) "กึ่งกลางของหน้าจอ" else "Center",
                            subtitle = labelOf(doubleTapOptions, settings.doucliCenter),
                            onClick = { showDoucliCenterDialog = true },
                        )
                        SettingsRow(
                            icon = Icons.Rounded.FastForward,
                            title = if (isThai) "ด้านขวาของหน้าจอ" else "Right Side",
                            subtitle = labelOf(doubleTapOptions, settings.doucliRight),
                            onClick = { showDoucliRightDialog = true },
                        )
                        SettingsSlider(
                            icon = Icons.Rounded.FastRewind,
                            title = if (isThai) "เวลาย้อนกลับ (${settings.rewindSeconds} วินาที)" else "Rewind Seconds (${settings.rewindSeconds}s)",
                            value = settings.rewindSeconds.toFloat(),
                            range = 5f..30f,
                            onValueChange = { v ->
                                val sec = v.roundToInt()
                                update { it.copy(rewindSeconds = sec, seekStepSeconds = sec) }
                            },
                        )
                        SettingsSlider(
                            icon = Icons.Rounded.FastForward,
                            title = if (isThai) "เวลาข้ามไปข้างหน้า (${settings.forwardSeconds} วินาที)" else "Forward Seconds (${settings.forwardSeconds}s)",
                            value = settings.forwardSeconds.toFloat(),
                            range = 5f..30f,
                            onValueChange = { v -> update { it.copy(forwardSeconds = v.roundToInt()) } },
                        )

                        SettingsGroup(if (isThai) "พฤติกรรมและตัวควบคุม" else "Behavior & OSD")
                        SettingsRow(
                            icon = Icons.Rounded.Home,
                            title = if (isThai) "พฤติกรรมเมื่อกดปุ่มโฮมระหว่างเล่น" else "Home Button Behavior",
                            subtitle = labelOf(goHomeOptions, settings.behaviorGoHome),
                            onClick = { showGoHomeDialog = true },
                        )
                        SettingsSwitch(
                            icon = Icons.Rounded.Schedule,
                            title = if (isThai) "แสดงเวลาบนตัวควบคุม" else "Show Clock on OSD",
                            checked = settings.showTime,
                            onCheckedChange = { v -> update { it.copy(showTime = v) } },
                        )
                        SettingsSwitch(
                            icon = Icons.Rounded.BatteryStd,
                            title = if (isThai) "แสดงแบตเตอรี่บนตัวควบคุม" else "Show Battery on OSD",
                            checked = settings.showBattery,
                            onCheckedChange = { v -> update { it.copy(showBattery = v) } },
                        )
                        SettingsSwitch(
                            icon = Icons.Rounded.QueryStats,
                            title = if (isThai) "แสดงความเร็วบัฟเฟอร์" else "Show Buffer Speed",
                            checked = settings.showBufferSpeed,
                            onCheckedChange = { v -> update { it.copy(showBufferSpeed = v) } },
                        )
                    }

                    SettingsPage.PLAYER -> {
                        SettingsGroup(if (isThai) "ภาษาและการเลือกแหล่งสื่อ" else "Languages & Media Source")
                        SettingsRow(
                            icon = Icons.Rounded.GraphicEq,
                            title = if (isThai) "ภาษาเสียงที่ต้องการ" else "Preferred Audio Language",
                            subtitle = labelOf(audioLangOptions, settings.preferredAudioLang),
                            onClick = { showAudioLangDialog = true },
                        )
                        SettingsRow(
                            icon = Icons.Rounded.Subtitles,
                            title = if (isThai) "ภาษาคำบรรยายที่ต้องการ" else "Preferred Subtitle Language",
                            subtitle = labelOf(subLangOptions, settings.preferredSubLang),
                            onClick = { showSubLangDialog = true },
                        )
                        SettingsRow(
                            icon = Icons.Rounded.FilterList,
                            title = if (isThai) "แหล่งสื่อที่ต้องการ" else "Preferred Media Source",
                            subtitle = settings.preferMediaSource.ifBlank {
                                if (isThai) "ไม่ได้กำหนด (เช่น 1080p,4K,HDR)" else "Not set (e.g. 1080p,4K,HDR)"
                            },
                            onClick = { showPreferSourceDialog = true },
                        )

                        SettingsGroup(if (isThai) "หน้าจอและระบบ" else "Display & Playback")
                        SettingsRow(
                            icon = Icons.Rounded.ScreenRotation,
                            title = if (isThai) "การวางแนวเริ่มต้นของเครื่องเล่น" else "Default Orientation",
                            subtitle = labelOf(orientOptions, settings.playerOrient),
                            onClick = { showOrientDialog = true },
                        )
                        SettingsSwitch(
                            icon = Icons.Rounded.Speed,
                            title = if (isThai) "บังคับอัตราการรีเฟรชสูงในเครื่องเล่น" else "Force High Refresh Rate",
                            subtitle = if (isThai) "อัตราการรีเฟรชแบบปรับได้จะไม่ถูกเปิดใช้งานเมื่อเปิดใช้งานสิ่งนี้" else "Locks display to highest refresh rate while playing",
                            checked = settings.forceHighRefreshRate,
                            onCheckedChange = { v -> update { it.copy(forceHighRefreshRate = v) } },
                        )
                        SettingsSwitch(
                            icon = Icons.Rounded.PictureInPictureAlt,
                            title = if (isThai) "การรองรับโหมด PIP (ภาพซ้อนภาพ)" else "Enable Picture-in-Picture",
                            checked = settings.pipEnabled,
                            onCheckedChange = { v -> update { it.copy(pipEnabled = v) } },
                        )
                        SettingsSwitch(
                            icon = Icons.Rounded.BrightnessAuto,
                            title = if (isThai) "กลับคืนความสว่าง" else "Restore Brightness",
                            subtitle = if (isThai) "กลับคืนความสว่างที่ใช้ล่าสุดเมื่อเริ่มเล่น" else "Restore last player brightness on playback start",
                            checked = settings.resumeBrightness,
                            onCheckedChange = { v -> update { it.copy(resumeBrightness = v) } },
                        )

                        SettingsGroup(if (isThai) "ช่วงแนะนำและตอนต่อไป" else "Intro & Next Episode")
                        SettingsSwitch(
                            icon = Icons.Rounded.SkipNext,
                            title = if (isThai) "แสดงปุ่ม \"ข้ามช่วงแนะนำ\"" else "Show Skip Intro Button",
                            checked = settings.showSkipIntro,
                            onCheckedChange = { v -> update { it.copy(showSkipIntro = v) } },
                        )
                        SettingsSlider(
                            icon = Icons.Rounded.Timer,
                            title = if (isThai) "ระยะเวลาข้ามช่วงแนะนำ (${settings.skipIntroSec} วินาที)" else "Fallback Skip Intro (${settings.skipIntroSec}s)",
                            value = settings.skipIntroSec.toFloat(),
                            range = 0f..180f,
                            enabled = settings.showSkipIntro,
                            onValueChange = { v -> update { it.copy(skipIntroSec = v.roundToInt()) } },
                        )
                        SettingsSlider(
                            icon = Icons.Rounded.SkipNext,
                            title = if (isThai) "เวลาแสดง \"ตอนต่อไป\" (${settings.nextUpSec} วินาที)" else "Show Next Episode (${settings.nextUpSec}s left)",
                            value = settings.nextUpSec.toFloat(),
                            range = 0f..120f,
                            onValueChange = { v -> update { it.copy(nextUpSec = v.roundToInt()) } },
                        )

                        SettingsGroup(if (isThai) "เสียงและแคชเครื่องเล่น" else "Audio & Player Cache")
                        SettingsSlider(
                            icon = Icons.AutoMirrored.Rounded.VolumeUp,
                            title = if (isThai) "อัตราขยายระดับเสียง (+${settings.volumeBoost}%)" else "Volume Boost (+${settings.volumeBoost}%)",
                            subtitle = if (isThai) "ตั้งค่าเป็น 0 เพื่อปิดการใช้งาน การเพิ่มค่านี้อาจทำให้เสียงผิดเพี้ยนได้" else "0 disables boost; high values may distort audio",
                            value = settings.volumeBoost.toFloat(),
                            range = 0f..100f,
                            onValueChange = { v -> update { it.copy(volumeBoost = v.roundToInt()) } },
                        )
                        SettingsSlider(
                            icon = Icons.Rounded.Memory,
                            title = if (isThai) "ขนาดแคช (${settings.mpvCacheMb} MB)" else "Cache Size (${settings.mpvCacheMb} MB)",
                            value = settings.mpvCacheMb.toFloat(),
                            range = 32f..512f,
                            onValueChange = { v -> update { it.copy(mpvCacheMb = v.roundToInt()) } },
                        )
                        SettingsSlider(
                            icon = Icons.Rounded.Timer,
                            title = if (isThai) "เวลาแคช (${settings.videoCacheTime} วินาที)" else "Cache Duration (${settings.videoCacheTime}s)",
                            value = settings.videoCacheTime.toFloat(),
                            range = 30f..600f,
                            onValueChange = { v -> update { it.copy(videoCacheTime = v.roundToInt()) } },
                        )

                        SettingsGroup(if (isThai) "คำบรรยาย" else "Subtitles")
                        SettingsSlider(
                            icon = Icons.Rounded.FormatSize,
                            title = if (isThai) "ขนาดตัวอักษรคำบรรยาย (${settings.subFontSize.roundToInt()})" else "Subtitle Font Size (${settings.subFontSize.roundToInt()})",
                            value = settings.subFontSize,
                            range = 28f..76f,
                            onValueChange = { v -> update { it.copy(subFontSize = v) } },
                        )
                        SettingsSlider(
                            icon = Icons.Rounded.VerticalAlignBottom,
                            title = if (isThai) "ตำแหน่งคำบรรยายจากขอบล่าง (${settings.subBottomMargin.roundToInt()})" else "Subtitle Bottom Margin (${settings.subBottomMargin.roundToInt()})",
                            value = settings.subBottomMargin,
                            range = 8f..72f,
                            onValueChange = { v -> update { it.copy(subBottomMargin = v) } },
                        )
                        SettingsSwitch(
                            icon = Icons.Rounded.ClosedCaption,
                            title = if (isThai) "พื้นหลังคำบรรยายสีดำโปร่งแสง" else "Subtitle Background Box",
                            checked = settings.subBackground,
                            onCheckedChange = { v -> update { it.copy(subBackground = v) } },
                        )
                        SettingsRow(
                            icon = Icons.Rounded.FormatColorText,
                            title = if (isThai) "สีตัวอักษรคำบรรยาย" else "Subtitle Text Color",
                            subtitle = labelOf(subColorOptions, settings.subColorHex),
                            trailing = {
                                Box(
                                    modifier = Modifier
                                        .size(22.dp)
                                        .clip(CircleShape)
                                        .background(Color(settings.subColorHex))
                                        .border(1.dp, MaterialTheme.colorScheme.outline, CircleShape),
                                )
                            },
                            onClick = { showSubColorDialog = true },
                        )
                    }

                    SettingsPage.MPV -> {
                        SettingsGroup(if (isThai) "เครื่องเล่นเริ่มต้น" else "Default Engine")
                        SettingsRow(
                            icon = Icons.Rounded.PlayCircleOutline,
                            title = if (isThai) "เครื่องเล่นเริ่มต้น" else "Default Player",
                            subtitle = labelOf(engineOptions, settings.defaultEngine),
                            onClick = { showDefaultEngineDialog = true },
                        )
                        SettingsSwitch(
                            icon = Icons.Rounded.TouchApp,
                            title = if (isThai) "กดปุ่ม 'เล่น' ค้างไว้เพื่อเล่นด้วยเครื่องเล่นทางเลือก" else "Hold Play for Alternate Engine",
                            subtitle = if (isThai) {
                                "เมื่อเปิดใช้งาน การคลิกปุ่ม 'เล่น' จะใช้เครื่องเล่นเริ่มต้น และการกดปุ่ม 'เล่น' ค้างไว้จะใช้เครื่องเล่นอื่น"
                            } else {
                                "Tap Play uses default engine; long-press Play uses the other engine"
                            },
                            checked = settings.holdPlayAltEngine,
                            onCheckedChange = { v -> update { it.copy(holdPlayAltEngine = v) } },
                        )

                        SettingsGroup(if (isThai) "การถอดรหัสและเอาต์พุต" else "Decoding & Output")
                        SettingsRow(
                            icon = Icons.Rounded.Memory,
                            title = if (isThai) "ประเภทการถอดรหัสเริ่มต้น" else "Hardware Decoding (hwdec)",
                            subtitle = labelOf(hwdecOptions, settings.mpvHwdec),
                            onClick = { showHwdecDialog = true },
                        )
                        SettingsSwitch(
                            icon = Icons.Rounded.Tune,
                            title = if (isThai) "ใช้ 'gpu-next' สำหรับเอาต์พุตวิดีโอ" else "Use 'gpu-next' Video Output",
                            subtitle = if (isThai) "ใช้ 'gpu' หากปิดใช้งาน อย่าเปิดหากไม่แน่ใจ" else "Uses 'gpu' when disabled",
                            checked = settings.mpvGpuNext,
                            onCheckedChange = { v -> update { it.copy(mpvGpuNext = v) } },
                        )
                        SettingsSwitch(
                            icon = Icons.Rounded.Bolt,
                            title = if (isThai) "เปิดไฟล์ไว & กรอย้อนหลังทันที" else "Turbo MKV Startup & Rewind",
                            checked = settings.mpvTurboStartup,
                            onCheckedChange = { v -> update { it.copy(mpvTurboStartup = v) } },
                        )
                        SettingsSwitch(
                            icon = Icons.AutoMirrored.Rounded.VolumeUp,
                            title = if (isThai) "บังคับสเตอริโอ" else "Force Stereo Downmix",
                            checked = settings.mpvForceStereo,
                            onCheckedChange = { v -> update { it.copy(mpvForceStereo = v) } },
                        )

                        SettingsGroup(if (isThai) "คำบรรยาย (MPV libass)" else "MPV Subtitles")
                        SettingsSlider(
                            icon = Icons.Rounded.ClosedCaption,
                            title = if (isThai) "ขนาดขอบคำบรรยาย (${String.format(Locale.US, "%.1f", settings.subBorderSize)})" else "Subtitle Border Size (${String.format(Locale.US, "%.1f", settings.subBorderSize)})",
                            value = settings.subBorderSize,
                            range = 0f..4f,
                            onValueChange = { v -> update { it.copy(subBorderSize = v) } },
                        )
                        SettingsSlider(
                            icon = Icons.Rounded.ClosedCaption,
                            title = if (isThai) "ระยะเงาคำบรรยาย (${String.format(Locale.US, "%.1f", settings.subShadowOffset)})" else "Subtitle Shadow Offset (${String.format(Locale.US, "%.1f", settings.subShadowOffset)})",
                            value = settings.subShadowOffset,
                            range = 0f..4f,
                            onValueChange = { v -> update { it.copy(subShadowOffset = v) } },
                        )
                        SettingsSwitch(
                            icon = Icons.Rounded.Subtitles,
                            title = if (isThai) "วางคำบรรยาย ASS ในขอบดำ" else "Force ASS Subs in Black Bars",
                            subtitle = if (isThai) "เปิดใช้งานการจัดวางคำบรรยาย ASS ในขอบดำหากสามารถทำได้" else "Places ASS subtitles into letterbox margins",
                            checked = settings.mpvAssForceMargin,
                            onCheckedChange = { v -> update { it.copy(mpvAssForceMargin = v) } },
                        )
                        SettingsSwitch(
                            icon = Icons.Rounded.Image,
                            title = if (isThai) "ยืดคำบรรยายรูปภาพเต็มจอ" else "Stretch Image Subtitles",
                            subtitle = if (isThai) "ยืดคำบรรยายรูปภาพให้เต็มหน้าจอ โดยละเว้นขอบวิดีโอ" else "Stretch PGS/VobSub to full screen ignoring borders",
                            checked = settings.mpvStretchImageSubs,
                            onCheckedChange = { v -> update { it.copy(mpvStretchImageSubs = v) } },
                        )

                        SettingsGroup(if (isThai) "ขั้นสูง" else "Advanced")
                        SettingsSwitch(
                            icon = Icons.Rounded.AutoAwesome,
                            title = if (isThai) "ลดรอยแถบสี (Deband)" else "Deband Filter",
                            checked = settings.mpvDeband,
                            onCheckedChange = { v -> update { it.copy(mpvDeband = v) } },
                        )
                        SettingsSwitch(
                            icon = Icons.Rounded.AspectRatio,
                            title = if (isThai) "บังคับอัตราส่วนภาพ 16:9" else "Force 16:9 Aspect Ratio",
                            checked = settings.mpvForce169,
                            onCheckedChange = { v -> update { it.copy(mpvForce169 = v) } },
                        )
                        SettingsSwitch(
                            icon = Icons.Rounded.QueryStats,
                            title = if (isThai) "แสดงสถิติการทำงาน (Nerd Stats)" else "Show Nerd Stats HUD",
                            checked = settings.mpvDebugStats,
                            onCheckedChange = { v -> update { it.copy(mpvDebugStats = v) } },
                        )
                    }

                    SettingsPage.SCREENSHOT -> {
                        SettingsGroup(if (isThai) "จับภาพหน้าจอ" else "Screenshot")
                        SettingsSwitch(
                            icon = Icons.Rounded.PauseCircleOutline,
                            title = if (isThai) "หยุดชั่วคราวเมื่อจับภาพหน้าจอ" else "Pause When Taking Screenshot",
                            checked = settings.screenshotPause,
                            onCheckedChange = { v -> update { it.copy(screenshotPause = v) } },
                        )
                        SettingsSwitch(
                            icon = Icons.Rounded.Share,
                            title = if (isThai) "แชร์หลังจากจับภาพหน้าจอ" else "Share After Screenshot",
                            checked = settings.screenshotShare,
                            onCheckedChange = { v -> update { it.copy(screenshotShare = v) } },
                        )
                        SettingsSwitch(
                            icon = Icons.Rounded.Crop,
                            title = if (isThai) "นำขอบดำของวิดีโอออก" else "Remove Video Black Bars",
                            subtitle = if (isThai) "จับเฉพาะเฟรมวิดีโอและซับไตเติล แทนทั้งหน้าจอ" else "Captures video + subtitles without letterbox margins",
                            checked = settings.screenshotCut,
                            onCheckedChange = { v -> update { it.copy(screenshotCut = v) } },
                        )
                    }

                    SettingsPage.BACKUP -> {
                        SettingsGroup(if (isThai) "สำรองและกู้คืนข้อมูล" else "Backup & Restore")
                        SettingsRow(
                            icon = Icons.Rounded.Backup,
                            title = if (isThai) "สำรองข้อมูล" else "Export Backup",
                            subtitle = if (isThai) "คัดลอกข้อมูลการตั้งค่าและเซิร์ฟเวอร์เป็น JSON" else "Copy settings and servers as JSON",
                            onClick = { showExportWarnDialog = true },
                        )
                        SettingsRow(
                            icon = Icons.Rounded.Restore,
                            title = if (isThai) "กู้คืนข้อมูล" else "Restore Backup",
                            subtitle = if (isThai) "วางข้อมูล JSON เพื่อกู้คืนการตั้งค่าและเซิร์ฟเวอร์" else "Paste JSON backup to restore settings & servers",
                            onClick = {
                                importText = ""
                                showImportDialog = true
                            },
                        )
                    }

                    SettingsPage.ABOUT -> {
                        SettingsGroup(if (isThai) "เกี่ยวกับ" else "About")
                        SettingsRow(
                            icon = Icons.Rounded.SystemUpdate,
                            title = if (isThai) "ตรวจสอบการอัปเดต" else strings.checkUpdate,
                            subtitle = updateMsg ?: "Velox v${BuildConfig.VERSION_NAME} (${BuildConfig.VERSION_CODE})",
                            trailing = if (checkingUpdate) {
                                { VeloxExpressiveLoader(dotSize = 6.dp) }
                            } else null,
                            onClick = {
                                if (checkingUpdate) return@SettingsRow
                                scope.launch {
                                    checkingUpdate = true
                                    updateMsg = null
                                    val res = MediaServerApi.checkGitHubUpdate(BuildConfig.VERSION_CODE)
                                    if (res != null) {
                                        updateInfo = res
                                    } else {
                                        updateMsg = if (isThai) "ใช้งานเวอร์ชันล่าสุดแล้ว (v${BuildConfig.VERSION_NAME})" else "Up to date (v${BuildConfig.VERSION_NAME})"
                                    }
                                    checkingUpdate = false
                                }
                            },
                        )
                        SettingsSwitch(
                            icon = Icons.Rounded.SystemUpdate,
                            title = if (isThai) "ตรวจสอบการอัปเดตเมื่อเริ่มแอป" else "Check for Updates on Launch",
                            checked = settings.autoCheckUpdate,
                            onCheckedChange = { v -> update { it.copy(autoCheckUpdate = v) } },
                        )
                        SettingsRow(
                            icon = Icons.Rounded.Info,
                            title = if (isThai) "เวอร์ชัน" else "Version",
                            subtitle = "${BuildConfig.VERSION_NAME} (${BuildConfig.VERSION_CODE})",
                            onClick = {},
                        )
                        SettingsRow(
                            icon = Icons.Rounded.Memory,
                            title = if (isThai) "สถาปัตยกรรม CPU" else "ABI",
                            subtitle = Build.SUPPORTED_ABIS.firstOrNull() ?: "arm64-v8a",
                            onClick = {},
                        )
                    }
                }
            }
        }
    }

    // Theme 6-color swatch picker
    if (showThemeDialog) {
        AlertDialog(
            onDismissRequest = { showThemeDialog = false },
            title = { Text(if (isThai) "เลือกสีธีม" else "Select Theme Color") },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    themeLabels.forEach { (id, label) ->
                        val color = themeAccentColor(id)
                        val selected = settings.themeId == id
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .clip(RoundedCornerShape(12.dp))
                                .clickable {
                                    update { it.copy(themeId = id) }
                                    showThemeDialog = false
                                }
                                .padding(horizontal = 10.dp, vertical = 10.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Box(
                                modifier = Modifier
                                    .size(28.dp)
                                    .clip(CircleShape)
                                    .background(color),
                                contentAlignment = Alignment.Center,
                            ) {
                                if (selected) {
                                    Icon(Icons.Rounded.Check, contentDescription = null, tint = Color(0xFF071B36), modifier = Modifier.size(16.dp))
                                }
                            }
                            Spacer(Modifier.width(12.dp))
                            Text(
                                text = label,
                                fontWeight = if (selected) FontWeight.Bold else FontWeight.Medium,
                                color = if (selected) accent else MaterialTheme.colorScheme.onSurface,
                            )
                        }
                    }
                }
            },
            confirmButton = {
                TextButton(onClick = { showThemeDialog = false }) {
                    Text(if (isThai) "ปิด" else "Close")
                }
            },
        )
    }

    if (showNightModeDialog) {
        ChoiceDialog(
            title = if (isThai) "โหมดกลางคืน" else "Night Mode",
            options = nightModeOptions,
            selected = settings.themeModeNight,
            onSelect = { v -> update { it.copy(themeModeNight = v) }; showNightModeDialog = false },
            onDismiss = { showNightModeDialog = false },
        )
    }

    if (showLangDialog) {
        ChoiceDialog(
            title = if (isThai) "ภาษา" else "Language",
            options = langOptions,
            selected = settings.language,
            onSelect = { v -> update { it.copy(language = v) }; showLangDialog = false },
            onDismiss = { showLangDialog = false },
        )
    }

    if (showLoadingStyleDialog) {
        ChoiceDialog(
            title = if (isThai) "แอนิเมชันกำลังโหลด" else "Loading Animation",
            options = loadingStyleOptions,
            selected = settings.loadingStyle,
            onSelect = { v -> update { it.copy(loadingStyle = v) }; showLoadingStyleDialog = false },
            onDismiss = { showLoadingStyleDialog = false },
        )
    }

    if (showCacheLimitDialog) {
        ChoiceDialog(
            title = if (isThai) "จำกัดแคชรูปภาพ" else "Image Cache Limit",
            options = cacheLimitOptions,
            selected = settings.imageCacheLimitMb,
            onSelect = { v -> update { it.copy(imageCacheLimitMb = v) }; showCacheLimitDialog = false },
            onDismiss = { showCacheLimitDialog = false },
        )
    }

    if (showClearCacheConfirm) {
        AlertDialog(
            onDismissRequest = { showClearCacheConfirm = false },
            title = { Text(if (isThai) "ล้างแคชรูปภาพ" else "Clear Image Cache") },
            text = { Text(if (isThai) "ยืนยันที่จะลบแคชรูปภาพหรือไม่?" else "Delete all cached poster and backdrop images?") },
            confirmButton = {
                Button(
                    onClick = {
                        showClearCacheConfirm = false
                        scope.launch {
                            withContext(Dispatchers.IO) {
                                val loader = SingletonImageLoader.get(context)
                                loader.memoryCache?.clear()
                                loader.diskCache?.clear()
                                runCatching { File(context.cacheDir, "image_cache").deleteRecursively() }
                            }
                            refreshCacheStats()
                            toast(if (isThai) "ล้างข้อมูลแล้ว" else "Cache cleared")
                        }
                    },
                    colors = ButtonDefaults.buttonColors(containerColor = accent, contentColor = Color(0xFF071B36)),
                ) {
                    Text(if (isThai) "ยืนยัน" else "Clear")
                }
            },
            dismissButton = {
                TextButton(onClick = { showClearCacheConfirm = false }) {
                    Text(if (isThai) "ยกเลิก" else "Cancel")
                }
            },
        )
    }

    if (showBlurRatingDialog) {
        TextInputDialog(
            title = if (isThai) "เบลอหน้าปกตามเรตติ้ง" else "Blur Covers by Rating",
            hint = if (isThai) "คั่นด้วยเครื่องหมายจุลภาค เช่น R,NC-17,18+ (เว้นว่างเพื่อปิด)" else "Comma-separated e.g. R,NC-17,18+ (blank to disable)",
            initial = settings.blurRating,
            onSave = { v -> update { it.copy(blurRating = v.trim()) }; showBlurRatingDialog = false },
            onDismiss = { showBlurRatingDialog = false },
            isThai = isThai,
        )
    }

    if (showPreferSourceDialog) {
        TextInputDialog(
            title = if (isThai) "แหล่งสื่อที่ต้องการ" else "Preferred Media Source",
            hint = if (isThai) "คั่นด้วยเครื่องหมายจุลภาค เช่น 1080p,4K,FLUX" else "Comma-separated keywords e.g. 1080p,4K,FLUX",
            initial = settings.preferMediaSource,
            onSave = { v -> update { it.copy(preferMediaSource = v.trim()) }; showPreferSourceDialog = false },
            onDismiss = { showPreferSourceDialog = false },
            isThai = isThai,
        )
    }

    if (showGestureLeftDialog) {
        ChoiceDialog(
            title = if (isThai) "ปัดแนวตั้งด้านซ้าย" else "Left Vertical Swipe",
            options = gestureOptions,
            selected = settings.gestureLeft,
            onSelect = { v -> update { it.copy(gestureLeft = v) }; showGestureLeftDialog = false },
            onDismiss = { showGestureLeftDialog = false },
        )
    }

    if (showGestureRightDialog) {
        ChoiceDialog(
            title = if (isThai) "ปัดแนวตั้งด้านขวา" else "Right Vertical Swipe",
            options = gestureOptions,
            selected = settings.gestureRight,
            onSelect = { v -> update { it.copy(gestureRight = v) }; showGestureRightDialog = false },
            onDismiss = { showGestureRightDialog = false },
        )
    }

    if (showDoucliLeftDialog) {
        ChoiceDialog(
            title = if (isThai) "ดับเบิลคลิกด้านซ้าย" else "Double-Tap Left",
            options = doubleTapOptions,
            selected = settings.doucliLeft,
            onSelect = { v -> update { it.copy(doucliLeft = v) }; showDoucliLeftDialog = false },
            onDismiss = { showDoucliLeftDialog = false },
        )
    }

    if (showDoucliCenterDialog) {
        ChoiceDialog(
            title = if (isThai) "ดับเบิลคลิกกึ่งกลาง" else "Double-Tap Center",
            options = doubleTapOptions,
            selected = settings.doucliCenter,
            onSelect = { v -> update { it.copy(doucliCenter = v) }; showDoucliCenterDialog = false },
            onDismiss = { showDoucliCenterDialog = false },
        )
    }

    if (showDoucliRightDialog) {
        ChoiceDialog(
            title = if (isThai) "ดับเบิลคลิกด้านขวา" else "Double-Tap Right",
            options = doubleTapOptions,
            selected = settings.doucliRight,
            onSelect = { v -> update { it.copy(doucliRight = v) }; showDoucliRightDialog = false },
            onDismiss = { showDoucliRightDialog = false },
        )
    }

    if (showGoHomeDialog) {
        ChoiceDialog(
            title = if (isThai) "พฤติกรรมเมื่อกดปุ่มโฮม" else "Home Button Behavior",
            options = goHomeOptions,
            selected = settings.behaviorGoHome,
            onSelect = { v -> update { it.copy(behaviorGoHome = v) }; showGoHomeDialog = false },
            onDismiss = { showGoHomeDialog = false },
        )
    }

    if (showAudioLangDialog) {
        ChoiceDialog(
            title = if (isThai) "ภาษาเสียงที่ต้องการ" else "Preferred Audio Language",
            options = audioLangOptions,
            selected = settings.preferredAudioLang,
            onSelect = { v -> update { it.copy(preferredAudioLang = v) }; showAudioLangDialog = false },
            onDismiss = { showAudioLangDialog = false },
        )
    }

    if (showSubLangDialog) {
        ChoiceDialog(
            title = if (isThai) "ภาษาคำบรรยายที่ต้องการ" else "Preferred Subtitle Language",
            options = subLangOptions,
            selected = settings.preferredSubLang,
            onSelect = { v -> update { it.copy(preferredSubLang = v) }; showSubLangDialog = false },
            onDismiss = { showSubLangDialog = false },
        )
    }

    if (showOrientDialog) {
        ChoiceDialog(
            title = if (isThai) "การวางแนวเริ่มต้น" else "Default Orientation",
            options = orientOptions,
            selected = settings.playerOrient,
            onSelect = { v -> update { it.copy(playerOrient = v) }; showOrientDialog = false },
            onDismiss = { showOrientDialog = false },
        )
    }

    if (showSubColorDialog) {
        ChoiceDialog(
            title = if (isThai) "สีตัวอักษรคำบรรยาย" else "Subtitle Color",
            options = subColorOptions,
            selected = settings.subColorHex,
            onSelect = { v -> update { it.copy(subColorHex = v) }; showSubColorDialog = false },
            onDismiss = { showSubColorDialog = false },
        )
    }

    if (showDefaultEngineDialog) {
        ChoiceDialog(
            title = if (isThai) "เครื่องเล่นเริ่มต้น" else "Default Player",
            options = engineOptions,
            selected = settings.defaultEngine,
            onSelect = { v -> update { it.copy(defaultEngine = v) }; showDefaultEngineDialog = false },
            onDismiss = { showDefaultEngineDialog = false },
        )
    }

    if (showHwdecDialog) {
        ChoiceDialog(
            title = if (isThai) "ประเภทการถอดรหัสเริ่มต้น" else "Hardware Decoding",
            options = hwdecOptions,
            selected = settings.mpvHwdec,
            onSelect = { v -> update { it.copy(mpvHwdec = v) }; showHwdecDialog = false },
            onDismiss = { showHwdecDialog = false },
        )
    }

    // Export Backup warning -> JSON viewer & copy
    if (showExportWarnDialog) {
        AlertDialog(
            onDismissRequest = { showExportWarnDialog = false },
            title = { Text(if (isThai) "คำเตือนความปลอดภัย" else "Security Warning") },
            text = {
                Text(
                    if (isThai) {
                        "คุณกำลังจะสร้างข้อมูลสำรองซึ่งประกอบด้วยการตั้งค่าและ accessToken ของเซิร์ฟเวอร์ของคุณ\nห้ามแชร์ข้อมูลนี้กับผู้อื่นอย่างเด็ดขาด!"
                    } else {
                        "This backup contains your settings and server accessToken.\nNever share it with anyone!"
                    },
                )
            },
            confirmButton = {
                Button(
                    onClick = {
                        showExportWarnDialog = false
                        scope.launch {
                            exportedJson = prefs.exportBackupJson()
                        }
                    },
                    colors = ButtonDefaults.buttonColors(containerColor = accent, contentColor = Color(0xFF071B36)),
                ) {
                    Text(if (isThai) "สร้างข้อมูลสำรอง" else "Generate Backup")
                }
            },
            dismissButton = {
                TextButton(onClick = { showExportWarnDialog = false }) {
                    Text(if (isThai) "ยกเลิก" else "Cancel")
                }
            },
        )
    }

    val backupJson = exportedJson
    if (backupJson != null) {
        AlertDialog(
            onDismissRequest = { exportedJson = null },
            title = { Text(if (isThai) "สำรองข้อมูลสำเร็จ" else "Backup Ready") },
            text = {
                OutlinedTextField(
                    value = backupJson,
                    onValueChange = {},
                    readOnly = true,
                    modifier = Modifier
                        .fillMaxWidth()
                        .heightIn(min = 140.dp, max = 260.dp),
                )
            },
            confirmButton = {
                Button(
                    onClick = {
                        val cm = context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
                        cm.setPrimaryClip(ClipData.newPlainText("Velox Backup", backupJson))
                        toast(if (isThai) "คัดลอกแล้ว" else "Copied to clipboard")
                        exportedJson = null
                    },
                    colors = ButtonDefaults.buttonColors(containerColor = accent, contentColor = Color(0xFF071B36)),
                ) {
                    Icon(Icons.Rounded.ContentCopy, contentDescription = null, modifier = Modifier.size(16.dp))
                    Spacer(Modifier.width(6.dp))
                    Text(if (isThai) "คัดลอก" else "Copy")
                }
            },
            dismissButton = {
                TextButton(onClick = { exportedJson = null }) {
                    Text(if (isThai) "ปิด" else "Close")
                }
            },
        )
    }

    // Import Backup JSON input -> overwrite confirm
    if (showImportDialog) {
        AlertDialog(
            onDismissRequest = { showImportDialog = false },
            title = { Text(if (isThai) "กู้คืนข้อมูล" else "Restore Backup") },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    OutlinedTextField(
                        value = importText,
                        onValueChange = { importText = it },
                        placeholder = { Text(if (isThai) "วางข้อมูล JSON ที่นี่..." else "Paste JSON backup here...") },
                        modifier = Modifier
                            .fillMaxWidth()
                            .heightIn(min = 140.dp, max = 240.dp),
                    )
                    TextButton(
                        onClick = {
                            val cm = context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
                            val clip = cm.primaryClip?.getItemAt(0)?.coerceToText(context)?.toString().orEmpty()
                            if (clip.isNotBlank()) importText = clip
                        },
                    ) {
                        Icon(Icons.Rounded.ContentPaste, contentDescription = null, modifier = Modifier.size(16.dp))
                        Spacer(Modifier.width(6.dp))
                        Text(if (isThai) "วางจากคลิปบอร์ด" else "Paste from clipboard")
                    }
                }
            },
            confirmButton = {
                Button(
                    enabled = importText.isNotBlank(),
                    onClick = {
                        showImportDialog = false
                        showImportConfirm = true
                    },
                    colors = ButtonDefaults.buttonColors(containerColor = accent, contentColor = Color(0xFF071B36)),
                ) {
                    Text(if (isThai) "ถัดไป" else "Next")
                }
            },
            dismissButton = {
                TextButton(onClick = { showImportDialog = false }) {
                    Text(if (isThai) "ยกเลิก" else "Cancel")
                }
            },
        )
    }

    if (showImportConfirm) {
        AlertDialog(
            onDismissRequest = { showImportConfirm = false },
            title = { Text(if (isThai) "ยืนยันการกู้คืนข้อมูล" else "Confirm Restore") },
            text = {
                Text(
                    if (isThai) {
                        "คุณกำลังกู้คืนข้อมูลสำรองซึ่งจะเขียนทับเซิร์ฟเวอร์และการตั้งค่าปัจจุบันทั้งหมดของคุณ\nยืนยันที่จะดำเนินการต่อหรือไม่?"
                    } else {
                        "Restoring will overwrite your current servers and settings.\nContinue?"
                    },
                )
            },
            confirmButton = {
                Button(
                    onClick = {
                        showImportConfirm = false
                        val raw = importText
                        scope.launch {
                            val res = prefs.importBackupJson(raw)
                            if (res.isSuccess) {
                                toast(if (isThai) "กู้คืนข้อมูลสำเร็จ" else "Backup restored")
                                importText = ""
                            } else {
                                toast(
                                    if (isThai) "ข้อมูลไม่ถูกต้อง: ${res.exceptionOrNull()?.message}"
                                    else "Invalid backup: ${res.exceptionOrNull()?.message}",
                                )
                            }
                        }
                    },
                    colors = ButtonDefaults.buttonColors(containerColor = accent, contentColor = Color(0xFF071B36)),
                ) {
                    Text(if (isThai) "ยืนยัน" else "Restore")
                }
            },
            dismissButton = {
                TextButton(onClick = { showImportConfirm = false }) {
                    Text(if (isThai) "ยกเลิก" else "Cancel")
                }
            },
        )
    }

    val pendingUpdate = updateInfo
    if (pendingUpdate != null) {
        VeloxUpdateDialog(
            update = pendingUpdate,
            strings = strings,
            onDismiss = { updateInfo = null },
        )
    }
}

@Composable
private fun <T> ChoiceDialog(
    title: String,
    options: List<ChoiceOption<T>>,
    selected: T,
    onSelect: (T) -> Unit,
    onDismiss: () -> Unit,
) {
    val accent = LocalVeloxAccent.current
    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(title) },
        text = {
            Column(
                modifier = Modifier.verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(2.dp),
            ) {
                options.forEach { opt ->
                    val isSelected = opt.value == selected
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(10.dp))
                            .clickable { onSelect(opt.value) }
                            .padding(vertical = 8.dp, horizontal = 4.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        RadioButton(
                            selected = isSelected,
                            onClick = { onSelect(opt.value) },
                            colors = RadioButtonDefaults.colors(selectedColor = accent),
                        )
                        Spacer(Modifier.width(6.dp))
                        Column(modifier = Modifier.weight(1f)) {
                            Text(
                                text = opt.label,
                                fontWeight = if (isSelected) FontWeight.Bold else FontWeight.Normal,
                                color = MaterialTheme.colorScheme.onSurface,
                                fontSize = 14.5.sp,
                            )
                            if (!opt.subtitle.isNullOrBlank()) {
                                Text(
                                    text = opt.subtitle,
                                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                                    fontSize = 12.sp,
                                )
                            }
                        }
                    }
                }
            }
        },
        confirmButton = {
            TextButton(onClick = onDismiss) {
                Text("OK")
            }
        },
    )
}

@Composable
private fun TextInputDialog(
    title: String,
    hint: String,
    initial: String,
    onSave: (String) -> Unit,
    onDismiss: () -> Unit,
    isThai: Boolean,
) {
    var value by remember(initial) { mutableStateOf(initial) }
    val accent = LocalVeloxAccent.current
    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(title) },
        text = {
            OutlinedTextField(
                value = value,
                onValueChange = { value = it },
                placeholder = { Text(hint, fontSize = 12.5.sp) },
                singleLine = true,
                modifier = Modifier.fillMaxWidth(),
            )
        },
        confirmButton = {
            Button(
                onClick = { onSave(value) },
                colors = ButtonDefaults.buttonColors(containerColor = accent, contentColor = Color(0xFF071B36)),
            ) {
                Text(if (isThai) "บันทึก" else "Save")
            }
        },
        dismissButton = {
            TextButton(onClick = onDismiss) {
                Text(if (isThai) "ยกเลิก" else "Cancel")
            }
        },
    )
}

@Composable
private fun SettingsGroup(title: String) {
    val accent = LocalVeloxAccent.current
    Text(
        text = title,
        color = accent,
        fontSize = 13.5.sp,
        fontWeight = FontWeight.Bold,
        modifier = Modifier.padding(start = 18.dp, top = 18.dp, bottom = 6.dp),
    )
}

@Composable
private fun SettingsRow(
    icon: ImageVector,
    title: String,
    subtitle: String? = null,
    showArrow: Boolean = false,
    enabled: Boolean = true,
    trailing: (@Composable () -> Unit)? = null,
    onClick: () -> Unit,
) {
    val fg = MaterialTheme.colorScheme.onBackground
    val muted = MaterialTheme.colorScheme.onSurfaceVariant
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .alpha(if (enabled) 1f else 0.48f)
            .clickable(enabled = enabled, onClick = onClick)
            .padding(horizontal = 18.dp, vertical = 14.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(icon, contentDescription = null, tint = fg.copy(alpha = 0.85f), modifier = Modifier.size(22.dp))
        Spacer(Modifier.width(16.dp))
        Column(modifier = Modifier.weight(1f)) {
            Text(title, color = fg, fontSize = 15.sp, fontWeight = FontWeight.Medium)
            if (!subtitle.isNullOrBlank()) {
                Text(subtitle, color = muted, fontSize = 12.5.sp, lineHeight = 17.sp)
            }
        }
        Spacer(Modifier.width(8.dp))
        if (trailing != null) {
            trailing()
        } else if (showArrow) {
            Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, contentDescription = null, tint = muted)
        }
    }
}

@Composable
private fun SettingsSwitch(
    icon: ImageVector,
    title: String,
    subtitle: String? = null,
    checked: Boolean,
    enabled: Boolean = true,
    onCheckedChange: (Boolean) -> Unit,
) {
    val fg = MaterialTheme.colorScheme.onBackground
    val muted = MaterialTheme.colorScheme.onSurfaceVariant
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .alpha(if (enabled) 1f else 0.48f)
            .clickable(enabled = enabled) { onCheckedChange(!checked) }
            .padding(horizontal = 18.dp, vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(icon, contentDescription = null, tint = fg.copy(alpha = 0.85f), modifier = Modifier.size(22.dp))
        Spacer(Modifier.width(16.dp))
        Column(modifier = Modifier.weight(1f)) {
            Text(title, color = fg, fontSize = 15.sp, fontWeight = FontWeight.Medium)
            if (!subtitle.isNullOrBlank()) {
                Text(subtitle, color = muted, fontSize = 12.sp, lineHeight = 16.sp)
            }
        }
        Spacer(Modifier.width(10.dp))
        Switch(
            checked = checked,
            enabled = enabled,
            onCheckedChange = onCheckedChange,
            colors = yambySwitchColors(),
        )
    }
}

@Composable
private fun SettingsSlider(
    icon: ImageVector,
    title: String,
    subtitle: String? = null,
    value: Float,
    range: ClosedFloatingPointRange<Float>,
    enabled: Boolean = true,
    onValueChange: (Float) -> Unit,
) {
    val accent = LocalVeloxAccent.current
    val fg = MaterialTheme.colorScheme.onBackground
    val muted = MaterialTheme.colorScheme.onSurfaceVariant
    Column(
        modifier = Modifier
            .alpha(if (enabled) 1f else 0.48f)
            .padding(horizontal = 18.dp, vertical = 8.dp),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Icon(icon, contentDescription = null, tint = fg.copy(alpha = 0.85f), modifier = Modifier.size(20.dp))
            Spacer(Modifier.width(14.dp))
            Column {
                Text(title, color = fg, fontSize = 14.5.sp, fontWeight = FontWeight.Medium)
                if (!subtitle.isNullOrBlank()) {
                    Text(subtitle, color = muted, fontSize = 12.sp)
                }
            }
        }
        Slider(
            value = value.coerceIn(range.start, range.endInclusive),
            onValueChange = onValueChange,
            enabled = enabled,
            valueRange = range,
            colors = SliderDefaults.colors(
                thumbColor = accent,
                activeTrackColor = accent,
                inactiveTrackColor = if (LocalVeloxIsDark.current) Color(0xFF283040) else Color(0xFFD1D5DB),
            ),
        )
    }
}
