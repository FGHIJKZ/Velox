package com.velox.player.ui.screens

import android.content.Intent
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.core.CubicBezierEasing
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInHorizontally
import androidx.compose.animation.slideOutHorizontally
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material.icons.rounded.Bolt
import androidx.compose.material.icons.rounded.ClosedCaption
import androidx.compose.material.icons.rounded.Info
import androidx.compose.material.icons.rounded.Language
import androidx.compose.material.icons.rounded.Palette
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.PlayCircleOutline
import androidx.compose.material.icons.rounded.StarOutline
import androidx.compose.material.icons.rounded.SystemUpdate
import androidx.compose.material.icons.rounded.TouchApp
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Slider
import androidx.compose.material3.SliderDefaults
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.content.FileProvider
import com.velox.player.BuildConfig
import com.velox.player.data.api.MediaServerApi
import com.velox.player.data.api.buildVeloxOkHttpClient
import com.velox.player.data.model.AppSettings
import com.velox.player.data.model.PlayerEngine
import com.velox.player.data.model.UpdateInfo
import com.velox.player.data.storage.VeloxPrefs
import com.velox.player.ui.components.VeloxExpressiveLoader
import com.velox.player.ui.i18n.VeloxStrings
import com.velox.player.ui.theme.VeloxColors
import com.velox.player.ui.theme.yambySwitchColors
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import okhttp3.Request
import java.io.File
import java.util.Locale
import kotlin.math.roundToInt

private enum class SettingsPage { HUB, APPEARANCE, GESTURES, PLAYER, MPV, ABOUT }

@Composable
fun SettingsScreen(
    settings: AppSettings,
    prefs: VeloxPrefs,
    strings: VeloxStrings,
    onBack: () -> Unit,
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var page by remember { mutableStateOf(SettingsPage.HUB) }
    var checkingUpdate by remember { mutableStateOf(false) }
    var updateInfo by remember { mutableStateOf<UpdateInfo?>(null) }
    var updateMsg by remember { mutableStateOf<String?>(null) }
    var downloadingApk by remember { mutableStateOf(false) }

    val pageTitle = when (page) {
        SettingsPage.HUB -> strings.settings
        SettingsPage.APPEARANCE -> if (strings.isThai) "รูปลักษณ์" else "Appearance"
        SettingsPage.GESTURES -> if (strings.isThai) "การโต้ตอบและ UI" else "Gestures & UI"
        SettingsPage.PLAYER -> if (strings.isThai) "ตั้งค่าเครื่องเล่นและซับ" else "Player & Subtitles"
        SettingsPage.MPV -> if (strings.isThai) "เครื่องเล่น MPV" else "MPV Engine"
        SettingsPage.ABOUT -> if (strings.isThai) "เกี่ยวกับ" else "About"
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(VeloxColors.Background)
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
                Icon(Icons.AutoMirrored.Rounded.ArrowBack, contentDescription = null, tint = Color.White)
            }
            Text(
                text = pageTitle,
                color = Color.White,
                fontSize = 20.sp,
                fontWeight = FontWeight.Bold,
            )
        }

        val easing = CubicBezierEasing(0.22f, 1f, 0.36f, 1f)
        AnimatedContent(
            targetState = page,
            transitionSpec = {
                val forward = targetState != SettingsPage.HUB
                if (forward) {
                    (slideInHorizontally(tween(280, easing = easing)) { it } + fadeIn(tween(200))) togetherWith
                        (slideOutHorizontally(tween(280, easing = easing)) { -it / 4 } + fadeOut(tween(180)))
                } else {
                    (slideInHorizontally(tween(260, easing = easing)) { -it / 4 } + fadeIn(tween(200))) togetherWith
                        (slideOutHorizontally(tween(260, easing = easing)) { it } + fadeOut(tween(180)))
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
                        SettingsGroup(if (strings.isThai) "รูปลักษณ์" else "Appearance")
                        SettingsRow(
                            icon = Icons.Rounded.Palette,
                            title = if (strings.isThai) "รูปลักษณ์และภาษา" else "Appearance & Language",
                            subtitle = if (settings.language == "th") "ไทย • คะแนนโปสเตอร์" else "English • Poster badges",
                            showArrow = true,
                            onClick = { page = SettingsPage.APPEARANCE },
                        )

                        SettingsGroup(if (strings.isThai) "เครื่องเล่น" else "Player")
                        SettingsRow(
                            icon = Icons.Rounded.TouchApp,
                            title = if (strings.isThai) "การโต้ตอบและ UI" else "Gestures & UI",
                            subtitle = if (strings.isThai) "กดค้าง ${settings.longPressSpeed}x • กรอ ${settings.seekStepSeconds} วิ." else "Hold ${settings.longPressSpeed}x • Seek ${settings.seekStepSeconds}s",
                            showArrow = true,
                            onClick = { page = SettingsPage.GESTURES },
                        )
                        SettingsRow(
                            icon = Icons.Rounded.PlayArrow,
                            title = if (strings.isThai) "ตั้งค่าเครื่องเล่นและซับไตเติล" else "Player & Subtitles",
                            subtitle = "${settings.defaultEngine.label} • ${if (strings.isThai) "ขนาดซับ" else "Sub"} ${settings.subFontSize.roundToInt()}",
                            showArrow = true,
                            onClick = { page = SettingsPage.PLAYER },
                        )
                        SettingsRow(
                            icon = Icons.Rounded.PlayCircleOutline,
                            title = if (strings.isThai) "เครื่องเล่น MPV" else "MPV Player",
                            subtitle = if (settings.mpvTurboStartup) "Turbo MKV • ${settings.mpvHwdec}" else settings.mpvHwdec,
                            showArrow = true,
                            onClick = { page = SettingsPage.MPV },
                        )

                        SettingsGroup(if (strings.isThai) "ระบบ" else "System")
                        SettingsRow(
                            icon = Icons.Rounded.Info,
                            title = if (strings.isThai) "เกี่ยวกับและอัปเดต" else "About & Updates",
                            subtitle = "Velox v${BuildConfig.VERSION_NAME} (${BuildConfig.VERSION_CODE})",
                            showArrow = true,
                            onClick = { page = SettingsPage.ABOUT },
                        )
                    }

                    SettingsPage.APPEARANCE -> {
                        SettingsGroup(if (strings.isThai) "รูปลักษณ์" else "Appearance")
                        SettingsRow(
                            icon = Icons.Rounded.Language,
                            title = if (strings.isThai) "ภาษาแอป" else "App Language",
                            subtitle = if (settings.language == "th") "ไทย" else "English",
                            onClick = {
                                scope.launch {
                                    prefs.updateSettings { it.copy(language = if (it.language == "th") "en" else "th") }
                                }
                            },
                        )
                        SettingsSwitch(
                            icon = Icons.Rounded.StarOutline,
                            title = if (strings.isThai) "แสดงคะแนนบนโปสเตอร์" else "Show Ratings on Posters",
                            checked = settings.showRatingOnPoster,
                            onCheckedChange = { v ->
                                scope.launch { prefs.updateSettings { it.copy(showRatingOnPoster = v) } }
                            },
                        )
                    }

                    SettingsPage.GESTURES -> {
                        SettingsGroup(if (strings.isThai) "การควบคุมท่าทาง" else "Gestures")
                        SettingsSlider(
                            icon = Icons.Rounded.TouchApp,
                            title = if (strings.isThai) "ความเร็วเมื่อกดค้าง (${String.format(Locale.US, "%.1f", settings.longPressSpeed)}x)" else "Hold Speed (${String.format(Locale.US, "%.1f", settings.longPressSpeed)}x)",
                            value = settings.longPressSpeed,
                            range = 1.5f..3.0f,
                            onValueChange = { v ->
                                scope.launch { prefs.updateSettings { it.copy(longPressSpeed = (v * 2).roundToInt() / 2f) } }
                            },
                        )
                        SettingsSlider(
                            icon = Icons.Rounded.PlayArrow,
                            title = if (strings.isThai) "ระยะกรอเมื่อแตะสองครั้ง (${settings.seekStepSeconds} วินาที)" else "Double-Tap Seek (${settings.seekStepSeconds}s)",
                            value = settings.seekStepSeconds.toFloat(),
                            range = 5f..30f,
                            onValueChange = { v ->
                                scope.launch { prefs.updateSettings { it.copy(seekStepSeconds = v.roundToInt()) } }
                            },
                        )
                    }

                    SettingsPage.PLAYER -> {
                        SettingsGroup(if (strings.isThai) "เครื่องเล่นเริ่มต้น" else "Default Engine")
                        SettingsRow(
                            icon = Icons.Rounded.PlayCircleOutline,
                            title = if (strings.isThai) "เครื่องเล่นเริ่มต้น" else "Default Player Engine",
                            subtitle = if (settings.defaultEngine == PlayerEngine.MPV) "MPV (เนทีฟ libass)" else "ExoPlayer (Media3)",
                            onClick = {
                                scope.launch {
                                    prefs.updateSettings {
                                        it.copy(defaultEngine = if (it.defaultEngine == PlayerEngine.MPV) PlayerEngine.EXO else PlayerEngine.MPV)
                                    }
                                }
                            },
                        )
                        SettingsGroup(if (strings.isThai) "คำบรรยาย (สไตล์ Yamby)" else "Subtitles")
                        SettingsSlider(
                            icon = Icons.Rounded.ClosedCaption,
                            title = if (strings.isThai) "ขนาดตัวอักษรซับ (${settings.subFontSize.roundToInt()})" else "Subtitle Size (${settings.subFontSize.roundToInt()})",
                            value = settings.subFontSize,
                            range = 28f..76f,
                            onValueChange = { v -> scope.launch { prefs.updateSettings { it.copy(subFontSize = v) } } },
                        )
                        SettingsSlider(
                            icon = Icons.Rounded.ClosedCaption,
                            title = if (strings.isThai) "ความหนาขอบดำ (${String.format(Locale.US, "%.1f", settings.subBorderSize)})" else "Border Size (${String.format(Locale.US, "%.1f", settings.subBorderSize)})",
                            value = settings.subBorderSize,
                            range = 0f..4f,
                            onValueChange = { v -> scope.launch { prefs.updateSettings { it.copy(subBorderSize = v) } } },
                        )
                        SettingsSlider(
                            icon = Icons.Rounded.ClosedCaption,
                            title = if (strings.isThai) "ระยะเงา (${String.format(Locale.US, "%.1f", settings.subShadowOffset)})" else "Shadow Offset (${String.format(Locale.US, "%.1f", settings.subShadowOffset)})",
                            value = settings.subShadowOffset,
                            range = 0f..4f,
                            onValueChange = { v -> scope.launch { prefs.updateSettings { it.copy(subShadowOffset = v) } } },
                        )
                        SettingsSlider(
                            icon = Icons.Rounded.ClosedCaption,
                            title = if (strings.isThai) "ระยะห่างจากขอบล่าง (${settings.subBottomMargin.roundToInt()})" else "Bottom Margin (${settings.subBottomMargin.roundToInt()})",
                            value = settings.subBottomMargin,
                            range = 8f..72f,
                            onValueChange = { v -> scope.launch { prefs.updateSettings { it.copy(subBottomMargin = v) } } },
                        )
                    }

                    SettingsPage.MPV -> {
                        SettingsGroup(if (strings.isThai) "ประสิทธิภาพ MPV" else "MPV Performance")
                        SettingsSwitch(
                            icon = Icons.Rounded.Bolt,
                            title = if (strings.isThai) "เปิดไฟล์ไว & กรอย้อนหลังทันที" else "Fast MKV Startup & Instant Rewind",
                            checked = settings.mpvTurboStartup,
                            onCheckedChange = { v -> scope.launch { prefs.updateSettings { it.copy(mpvTurboStartup = v) } } },
                        )
                        SettingsSwitch(
                            icon = Icons.Rounded.PlayCircleOutline,
                            title = if (strings.isThai) "โหมด GPU-Next (HDR / Dolby Vision)" else "GPU-Next Renderer (HDR/DV)",
                            checked = settings.mpvGpuNext,
                            onCheckedChange = { v -> scope.launch { prefs.updateSettings { it.copy(mpvGpuNext = v) } } },
                        )
                        SettingsSwitch(
                            icon = Icons.Rounded.PlayCircleOutline,
                            title = if (strings.isThai) "บังคับเสียงสเตอริโอ" else "Force Stereo Downmix",
                            checked = settings.mpvForceStereo,
                            onCheckedChange = { v -> scope.launch { prefs.updateSettings { it.copy(mpvForceStereo = v) } } },
                        )
                    }

                    SettingsPage.ABOUT -> {
                        SettingsGroup(if (strings.isThai) "เกี่ยวกับ" else "About")
                        SettingsRow(
                            icon = Icons.Rounded.SystemUpdate,
                            title = strings.checkUpdate,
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
                                        updateMsg = if (strings.isThai) "ใช้งานเวอร์ชันล่าสุดแล้ว (v${BuildConfig.VERSION_NAME})" else "Up to date (v${BuildConfig.VERSION_NAME})"
                                    }
                                    checkingUpdate = false
                                }
                            },
                        )
                        SettingsRow(
                            icon = Icons.Rounded.Info,
                            title = if (strings.isThai) "เวอร์ชัน" else "Version",
                            subtitle = "${BuildConfig.VERSION_NAME} (${BuildConfig.VERSION_CODE})",
                            onClick = {},
                        )
                    }
                }
            }
        }
    }

    val pendingUpdate = updateInfo
    if (pendingUpdate != null) {
        AlertDialog(
            onDismissRequest = { if (!downloadingApk) updateInfo = null },
            containerColor = VeloxColors.Surface,
            title = { Text("อัปเดตใหม่ v${pendingUpdate.versionName}", color = Color.White, fontWeight = FontWeight.Bold) },
            text = {
                Column {
                    Text(pendingUpdate.notes, color = Color.White.copy(alpha = 0.88f), fontSize = 13.5.sp)
                    if (downloadingApk) {
                        Spacer(Modifier.height(14.dp))
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            VeloxExpressiveLoader(dotSize = 6.dp)
                            Spacer(Modifier.width(12.dp))
                            Text(if (strings.isThai) "กำลังดาวน์โหลดไฟล์ติดตั้ง..." else "Downloading APK...", color = VeloxColors.SkyAccent, fontSize = 13.sp)
                        }
                    }
                }
            },
            confirmButton = {
                Button(
                    enabled = !downloadingApk,
                    onClick = {
                        scope.launch {
                            downloadingApk = true
                            val file = withContext(Dispatchers.IO) {
                                runCatching {
                                    val client = buildVeloxOkHttpClient(false)
                                    val req = Request.Builder().url(pendingUpdate.apkUrl).get().build()
                                    val out = File(context.cacheDir, "velox_v${pendingUpdate.versionName}.apk")
                                    client.newCall(req).execute().use { resp ->
                                        if (!resp.isSuccessful) return@use null
                                        resp.body?.byteStream()?.use { input ->
                                            out.outputStream().use { output -> input.copyTo(output) }
                                        }
                                        out
                                    }
                                }.getOrNull()
                            }
                            downloadingApk = false
                            if (file != null && file.exists()) {
                                updateInfo = null
                                val uri = FileProvider.getUriForFile(context, "${context.packageName}.fileprovider", file)
                                val intent = Intent(Intent.ACTION_VIEW).apply {
                                    setDataAndType(uri, "application/vnd.android.package-archive")
                                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
                                }
                                context.startActivity(intent)
                            }
                        }
                    },
                    colors = ButtonDefaults.buttonColors(containerColor = VeloxColors.SkyAccent, contentColor = VeloxColors.OnSkyAccent),
                ) {
                    Text(if (strings.isThai) "ดาวน์โหลดและติดตั้ง" else "Download & Install", fontWeight = FontWeight.Bold)
                }
            },
            dismissButton = {
                TextButton(enabled = !downloadingApk, onClick = { updateInfo = null }) {
                    Text(strings.cancel, color = VeloxColors.Muted)
                }
            },
        )
    }
}

@Composable
private fun SettingsGroup(title: String) {
    Text(
        text = title,
        color = VeloxColors.SkyAccent,
        fontSize = 13.5.sp,
        fontWeight = FontWeight.Bold,
        modifier = Modifier.padding(start = 18.dp, top = 16.dp, bottom = 6.dp),
    )
}

@Composable
private fun SettingsRow(
    icon: ImageVector,
    title: String,
    subtitle: String? = null,
    showArrow: Boolean = false,
    trailing: (@Composable () -> Unit)? = null,
    onClick: () -> Unit,
) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clickable(onClick = onClick)
            .padding(horizontal = 18.dp, vertical = 14.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(icon, contentDescription = null, tint = Color.White.copy(alpha = 0.85f), modifier = Modifier.size(22.dp))
        Spacer(Modifier.width(16.dp))
        Column(modifier = Modifier.weight(1f)) {
            Text(title, color = Color.White, fontSize = 15.sp, fontWeight = FontWeight.Medium)
            if (!subtitle.isNullOrBlank()) {
                Text(subtitle, color = VeloxColors.Muted, fontSize = 12.5.sp)
            }
        }
        if (trailing != null) {
            trailing()
        } else if (showArrow) {
            Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, contentDescription = null, tint = VeloxColors.Muted)
        }
    }
}

@Composable
private fun SettingsSwitch(
    icon: ImageVector,
    title: String,
    checked: Boolean,
    onCheckedChange: (Boolean) -> Unit,
) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clickable { onCheckedChange(!checked) }
            .padding(horizontal = 18.dp, vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(icon, contentDescription = null, tint = Color.White.copy(alpha = 0.85f), modifier = Modifier.size(22.dp))
        Spacer(Modifier.width(16.dp))
        Text(title, color = Color.White, fontSize = 15.sp, fontWeight = FontWeight.Medium, modifier = Modifier.weight(1f))
        Switch(
            checked = checked,
            onCheckedChange = onCheckedChange,
            colors = yambySwitchColors(),
        )
    }
}

@Composable
private fun SettingsSlider(
    icon: ImageVector,
    title: String,
    value: Float,
    range: ClosedFloatingPointRange<Float>,
    onValueChange: (Float) -> Unit,
) {
    Column(modifier = Modifier.padding(horizontal = 18.dp, vertical = 8.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Icon(icon, contentDescription = null, tint = Color.White.copy(alpha = 0.85f), modifier = Modifier.size(20.dp))
            Spacer(Modifier.width(14.dp))
            Text(title, color = Color.White, fontSize = 14.5.sp, fontWeight = FontWeight.Medium)
        }
        Slider(
            value = value.coerceIn(range.start, range.endInclusive),
            onValueChange = onValueChange,
            valueRange = range,
            colors = SliderDefaults.colors(thumbColor = VeloxColors.SkyAccent, activeTrackColor = VeloxColors.SkyAccent),
        )
    }
}
