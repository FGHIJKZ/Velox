package com.velox.player.ui.components

import android.content.Intent
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Download
import androidx.compose.material.icons.rounded.Downloading
import androidx.compose.material.icons.rounded.InstallMobile
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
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
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import androidx.core.content.FileProvider
import com.velox.player.BuildConfig
import com.velox.player.R
import com.velox.player.data.model.UpdateInfo
import com.velox.player.ui.i18n.VeloxStrings
import com.velox.player.ui.theme.LocalVeloxAccent
import com.velox.player.ui.theme.VeloxColors
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import okhttp3.OkHttpClient
import okhttp3.Request
import java.io.File
import java.util.Locale
import java.util.concurrent.TimeUnit
import kotlin.math.roundToInt

private data class UpdateNoteSection(
    val title: String,
    val items: List<String>,
)

private fun parseUpdateNotes(raw: String, isThai: Boolean): List<UpdateNoteSection> {
    val lines = raw.split("\n").map { it.trim() }.filter { it.isNotEmpty() }
    if (lines.isEmpty()) {
        return listOf(
            UpdateNoteSection(
                title = if (isThai) "ปรับปรุง" else "Improved",
                items = listOf(if (isThai) "ปรับปรุงประสิทธิภาพและความเสถียรโดยรวม" else "General stability improvements"),
            ),
        )
    }
    val headings = setOf("เพิ่มใหม่", "ปรับปรุง", "แก้ไข", "Added", "Improved", "Fixed")
    val sections = mutableListOf<UpdateNoteSection>()
    var currentTitle = if (isThai) "สิ่งใหม่ในเวอร์ชันนี้" else "What's New"
    var currentItems = mutableListOf<String>()

    for (line in lines) {
        val clean = line.replace(":", "").trim()
        if (clean in headings) {
            if (currentItems.isNotEmpty()) {
                sections.add(UpdateNoteSection(currentTitle, currentItems))
            }
            currentTitle = clean
            currentItems = mutableListOf()
        } else {
            val bullet = line.replaceFirst(Regex("^[•\\-*]\\s*"), "").trim()
            if (bullet.isNotEmpty()) currentItems.add(bullet)
        }
    }
    if (currentItems.isNotEmpty()) {
        sections.add(UpdateNoteSection(currentTitle, currentItems))
    }
    return sections
}

private fun sectionBadgeColor(title: String): Color = when (title) {
    "เพิ่มใหม่", "Added" -> Color(0xFF16A34A)
    "แก้ไข", "Fixed" -> Color(0xFFEA580C)
    "ปรับปรุง", "Improved" -> Color(0xFF2563EB)
    else -> VeloxColors.Indigo
}

private fun cleanOldCachedApks(cacheDir: File, keepName: String) {
    cacheDir.listFiles()?.forEach { f ->
        val name = f.name
        if ((name.startsWith("velox_v") && name.endsWith(".apk") && name != keepName) || name.endsWith(".apk.part")) {
            runCatching { f.delete() }
        }
    }
}

private fun formatMbShort(bytes: Long): String =
    String.format(Locale.US, "%.1f", bytes / (1024.0 * 1024.0))

private fun buildUpdateDownloadClient(): OkHttpClient = OkHttpClient.Builder()
    .connectTimeout(20, TimeUnit.SECONDS)
    .readTimeout(90, TimeUnit.SECONDS)
    .writeTimeout(30, TimeUnit.SECONDS)
    .retryOnConnectionFailure(true)
    .build()

/**
 * Classic Velox v1.7.0 Update Dialog: opaque card (no background text bleed-through),
 * smooth inner gradient header wash, dedicated resilient APK downloader with live MB status,
 * cancel support, atomic .part->.apk caching, and optional/forced update control.
 */
@Composable
fun VeloxUpdateDialog(
    update: UpdateInfo,
    strings: VeloxStrings,
    onDismiss: () -> Unit,
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val accent = LocalVeloxAccent.current
    val isForced = update.forceUpdate || (update.minVersionCode > 0 && BuildConfig.VERSION_CODE < update.minVersionCode)

    val targetApk = remember(update.versionName) {
        File(context.cacheDir, "velox_v${update.versionName}.apk")
    }
    var cachedReady by remember(update.versionName) {
        mutableStateOf(targetApk.exists() && targetApk.length() > 1_000_000L)
    }
    var downloading by remember { mutableStateOf(false) }
    var downloadJob by remember { mutableStateOf<Job?>(null) }
    var progress by remember { mutableFloatStateOf(0f) }
    var downloadedBytes by remember { mutableLongStateOf(0L) }
    var totalBytes by remember { mutableLongStateOf(0L) }
    var errorMsg by remember { mutableStateOf<String?>(null) }
    val sections = remember(update.notes, strings.isThai) { parseUpdateNotes(update.notes, strings.isThai) }
    val pct = (progress.coerceIn(0f, 1f) * 100f).roundToInt()
    val statusText = when {
        downloadedBytes == 0L -> if (strings.isThai) "กำลังเชื่อมต่อเซิร์ฟเวอร์..." else "Connecting..."
        totalBytes > 0L -> if (strings.isThai) {
            "กำลังดาวน์โหลด ${formatMbShort(downloadedBytes)} / ${formatMbShort(totalBytes)} MB"
        } else {
            "Downloading ${formatMbShort(downloadedBytes)} / ${formatMbShort(totalBytes)} MB"
        }
        else -> if (strings.isThai) {
            "กำลังดาวน์โหลด ${formatMbShort(downloadedBytes)} MB..."
        } else {
            "Downloading ${formatMbShort(downloadedBytes)} MB..."
        }
    }

    fun installApk(file: File) {
        val uri = FileProvider.getUriForFile(context, "${context.packageName}.fileprovider", file)
        val intent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, "application/vnd.android.package-archive")
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        context.startActivity(intent)
    }

    Dialog(
        onDismissRequest = { if (!isForced && !downloading) onDismiss() },
        properties = DialogProperties(
            dismissOnBackPress = !isForced && !downloading,
            dismissOnClickOutside = !isForced && !downloading,
            usePlatformDefaultWidth = false,
        ),
    ) {
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 20.dp)
                .clip(RoundedCornerShape(24.dp))
                .background(Color(0xFF12151F))
                .border(1.dp, Color(0x2EFFFFFF), RoundedCornerShape(24.dp)),
        ) {
            // Smooth inner header gradient wash (never clipped sharply at corners)
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(86.dp)
                    .background(
                        Brush.verticalGradient(
                            0f to VeloxColors.Indigo.copy(alpha = 0.24f),
                            1f to Color.Transparent,
                        ),
                    ),
            )

            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(22.dp),
            ) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Image(
                        painter = painterResource(R.drawable.velox_logo),
                        contentDescription = "Velox",
                        contentScale = ContentScale.Crop,
                        modifier = Modifier
                            .size(50.dp)
                            .clip(RoundedCornerShape(14.dp))
                            .border(1.dp, Color(0x33FFFFFF), RoundedCornerShape(14.dp)),
                    )
                    Spacer(Modifier.width(14.dp))
                    Column(modifier = Modifier.weight(1f)) {
                        Text(
                            text = "Velox v${update.versionName}",
                            color = VeloxColors.Foreground,
                            fontWeight = FontWeight.ExtraBold,
                            fontSize = 19.sp,
                        )
                        Spacer(Modifier.height(5.dp))
                        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                            Box(
                                modifier = Modifier
                                    .clip(CircleShape)
                                    .background(VeloxColors.Indigo.copy(alpha = 0.24f))
                                    .padding(horizontal = 8.dp, vertical = 2.dp),
                            ) {
                                Text(
                                    text = "v${BuildConfig.VERSION_NAME} → v${update.versionName}",
                                    color = Color(0xFFA9ACFF),
                                    fontSize = 11.sp,
                                    fontWeight = FontWeight.SemiBold,
                                )
                            }
                            if (isForced) {
                                Box(
                                    modifier = Modifier
                                        .clip(CircleShape)
                                        .background(Color(0x33EF4444))
                                        .padding(horizontal = 8.dp, vertical = 2.dp),
                                ) {
                                    Text(
                                        text = if (strings.isThai) "จำเป็นต้องอัปเดต" else "Required",
                                        color = Color(0xFFFCA5A5),
                                        fontSize = 11.sp,
                                        fontWeight = FontWeight.Bold,
                                    )
                                }
                            }
                        }
                    }
                }

                Spacer(Modifier.height(16.dp))

                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .heightIn(max = 260.dp)
                        .clip(RoundedCornerShape(14.dp))
                        .background(Color(0xFF1A1E2B))
                        .verticalScroll(rememberScrollState())
                        .padding(14.dp),
                    verticalArrangement = Arrangement.spacedBy(12.dp),
                ) {
                    sections.forEach { sec ->
                        val badgeColor = sectionBadgeColor(sec.title)
                        Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                            Box(
                                modifier = Modifier
                                    .clip(RoundedCornerShape(6.dp))
                                    .background(badgeColor.copy(alpha = 0.22f))
                                    .padding(horizontal = 8.dp, vertical = 2.dp),
                            ) {
                                Text(
                                    text = sec.title,
                                    color = badgeColor,
                                    fontSize = 11.5.sp,
                                    fontWeight = FontWeight.Bold,
                                )
                            }
                            sec.items.forEach { bullet ->
                                Row(verticalAlignment = Alignment.Top) {
                                    Box(
                                        modifier = Modifier
                                            .padding(top = 7.dp, end = 8.dp)
                                            .size(5.dp)
                                            .clip(CircleShape)
                                            .background(badgeColor),
                                    )
                                    Text(
                                        text = bullet,
                                        color = VeloxColors.Foreground.copy(alpha = 0.92f),
                                        fontSize = 13.5.sp,
                                        lineHeight = 19.sp,
                                        modifier = Modifier.weight(1f),
                                    )
                                }
                            }
                        }
                    }
                }

                if (downloading) {
                    Spacer(Modifier.height(14.dp))
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween,
                    ) {
                        Text(
                            text = statusText,
                            color = accent,
                            fontSize = 13.sp,
                            fontWeight = FontWeight.SemiBold,
                        )
                        if (totalBytes > 0L && downloadedBytes > 0L) {
                            Text(
                                text = "$pct%",
                                color = Color.White,
                                fontSize = 13.sp,
                                fontWeight = FontWeight.Bold,
                            )
                        }
                    }
                    Spacer(Modifier.height(6.dp))
                    if (totalBytes > 0L && progress > 0f) {
                        LinearProgressIndicator(
                            progress = { progress },
                            modifier = Modifier
                                .fillMaxWidth()
                                .height(7.dp)
                                .clip(RoundedCornerShape(6.dp)),
                            color = VeloxColors.Indigo,
                            trackColor = VeloxColors.Elevated,
                        )
                    } else {
                        LinearProgressIndicator(
                            modifier = Modifier
                                .fillMaxWidth()
                                .height(7.dp)
                                .clip(RoundedCornerShape(6.dp)),
                            color = VeloxColors.Indigo,
                            trackColor = VeloxColors.Elevated,
                        )
                    }
                }

                if (!errorMsg.isNullOrBlank()) {
                    Spacer(Modifier.height(10.dp))
                    Text(
                        text = errorMsg!!,
                        color = Color(0xFFF87171),
                        fontSize = 12.5.sp,
                        fontWeight = FontWeight.SemiBold,
                    )
                }

                Spacer(Modifier.height(18.dp))

                Button(
                    enabled = !downloading,
                    onClick = {
                        if (cachedReady && targetApk.exists() && targetApk.length() > 1_000_000L) {
                            runCatching { installApk(targetApk) }
                                .onFailure { e ->
                                    errorMsg = if (strings.isThai) "เปิดหน้าติดตั้งไม่สำเร็จ: ${e.message}" else "Install failed: ${e.message}"
                                }
                            return@Button
                        }
                        downloadJob?.cancel()
                        downloadJob = scope.launch {
                            downloading = true
                            progress = 0f
                            downloadedBytes = 0L
                            totalBytes = 0L
                            errorMsg = null
                            val partFile = File(context.cacheDir, "velox_v${update.versionName}.apk.part")
                            var cancelled = false
                            val downloadedFile = withContext(Dispatchers.IO) {
                                try {
                                    if (partFile.exists()) partFile.delete()
                                    val client = buildUpdateDownloadClient()
                                    val req = Request.Builder()
                                        .url(update.apkUrl)
                                        .header("Accept-Encoding", "identity")
                                        .get()
                                        .build()
                                    client.newCall(req).execute().use { resp ->
                                        if (!resp.isSuccessful) throw IllegalStateException("HTTP ${resp.code}")
                                        val body = resp.body ?: throw IllegalStateException("Empty body")
                                        val total = body.contentLength()
                                        withContext(Dispatchers.Main) {
                                            totalBytes = total.coerceAtLeast(0L)
                                        }
                                        var readTotal = 0L
                                        var lastUiMs = 0L
                                        body.byteStream().use { input ->
                                            partFile.outputStream().use { output ->
                                                val buf = ByteArray(16 * 1024)
                                                while (true) {
                                                    ensureActive()
                                                    val n = input.read(buf)
                                                    if (n <= 0) break
                                                    output.write(buf, 0, n)
                                                    readTotal += n
                                                    val now = System.currentTimeMillis()
                                                    if (now - lastUiMs >= 80L || (total > 0L && readTotal >= total)) {
                                                        lastUiMs = now
                                                        val snapRead = readTotal
                                                        val snapPct = if (total > 0L) (readTotal.toFloat() / total.toFloat()).coerceIn(0f, 1f) else 0f
                                                        withContext(Dispatchers.Main) {
                                                            downloadedBytes = snapRead
                                                            progress = snapPct
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                        if (total > 0L && readTotal != total) {
                                            throw IllegalStateException("Incomplete download")
                                        }
                                        if (partFile.length() <= 1_000_000L) {
                                            throw IllegalStateException("Invalid APK file")
                                        }
                                        if (targetApk.exists()) targetApk.delete()
                                        if (!partFile.renameTo(targetApk)) {
                                            partFile.copyTo(targetApk, overwrite = true)
                                            partFile.delete()
                                        }
                                        cleanOldCachedApks(context.cacheDir, targetApk.name)
                                        targetApk
                                    }
                                } catch (ce: CancellationException) {
                                    cancelled = true
                                    runCatching { if (partFile.exists()) partFile.delete() }
                                    throw ce
                                } catch (e: Throwable) {
                                    runCatching { if (partFile.exists()) partFile.delete() }
                                    val msg = if (strings.isThai) "ดาวน์โหลดไม่สำเร็จ: ${e.message}" else "Download failed: ${e.message}"
                                    withContext(Dispatchers.Main) { errorMsg = msg }
                                    null
                                }
                            }
                            downloading = false
                            downloadJob = null
                            if (!cancelled && downloadedFile != null && downloadedFile.exists()) {
                                cachedReady = true
                                runCatching { installApk(downloadedFile) }
                                    .onFailure { e ->
                                        errorMsg = if (strings.isThai) "เปิดหน้าติดตั้งไม่สำเร็จ: ${e.message}" else "Install failed: ${e.message}"
                                    }
                            }
                        }
                    },
                    shape = RoundedCornerShape(14.dp),
                    colors = ButtonDefaults.buttonColors(
                        containerColor = VeloxColors.Indigo,
                        contentColor = Color.White,
                    ),
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(46.dp),
                ) {
                    Icon(
                        imageVector = when {
                            downloading -> Icons.Rounded.Downloading
                            cachedReady -> Icons.Rounded.InstallMobile
                            else -> Icons.Rounded.Download
                        },
                        contentDescription = null,
                        modifier = Modifier.size(19.dp),
                    )
                    Spacer(Modifier.width(8.dp))
                    Text(
                        text = when {
                            downloading && downloadedBytes == 0L -> if (strings.isThai) "กำลังเชื่อมต่อ..." else "Connecting..."
                            downloading && totalBytes > 0L -> if (strings.isThai) "กำลังดาวน์โหลด $pct%" else "Downloading $pct%"
                            downloading -> if (strings.isThai) "กำลังดาวน์โหลด..." else "Downloading..."
                            cachedReady -> if (strings.isThai) "ติดตั้งเลย (ดาวน์โหลดไว้แล้ว)" else "Install Now (Downloaded)"
                            errorMsg != null -> if (strings.isThai) "ลองดาวน์โหลดอีกครั้ง" else "Retry Download"
                            else -> if (strings.isThai) "ดาวน์โหลดและติดตั้ง" else "Download & Install"
                        },
                        fontWeight = FontWeight.Bold,
                        fontSize = 14.sp,
                    )
                }

                if (downloading || !isForced) {
                    Spacer(Modifier.height(10.dp))
                    OutlinedButton(
                        enabled = true,
                        onClick = {
                            if (downloading) {
                                downloadJob?.cancel()
                                downloading = false
                                downloadJob = null
                                downloadedBytes = 0L
                                totalBytes = 0L
                                progress = 0f
                            } else {
                                onDismiss()
                            }
                        },
                        shape = RoundedCornerShape(14.dp),
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(44.dp),
                    ) {
                        Text(
                            text = when {
                                downloading -> if (strings.isThai) "ยกเลิกการดาวน์โหลด" else "Cancel Download"
                                else -> if (strings.isThai) "ภายหลัง" else "Later"
                            },
                            color = if (downloading) Color(0xFFFCA5A5) else VeloxColors.Muted,
                            fontWeight = FontWeight.SemiBold,
                            fontSize = 14.sp,
                        )
                    }
                }
            }
        }
    }
}
