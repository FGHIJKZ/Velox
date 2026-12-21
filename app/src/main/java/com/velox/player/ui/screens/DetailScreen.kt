package com.velox.player.ui.screens

import android.content.Intent
import android.net.Uri
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material.icons.automirrored.rounded.OpenInNew
import androidx.compose.material.icons.outlined.CheckCircle
import androidx.compose.material.icons.outlined.FavoriteBorder
import androidx.compose.material.icons.rounded.ChevronLeft
import androidx.compose.material.icons.rounded.ChevronRight
import androidx.compose.material.icons.rounded.ClosedCaption
import androidx.compose.material.icons.rounded.Favorite
import androidx.compose.material.icons.rounded.KeyboardArrowDown
import androidx.compose.material.icons.rounded.MusicNote
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.Star
import androidx.compose.material.icons.rounded.Videocam
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.clipRect
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.PlatformTextStyle
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.LineHeightStyle
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil3.compose.AsyncImage
import com.velox.player.data.api.MediaServerApi
import com.velox.player.data.model.AppSettings
import com.velox.player.data.model.MediaItem
import com.velox.player.data.model.PlayerEngine
import com.velox.player.ui.components.VeloxExpressiveLoader
import com.velox.player.ui.components.VeloxMiniWavyProgress
import com.velox.player.ui.components.VeloxPosterCard
import com.velox.player.ui.components.bounceClickable
import com.velox.player.ui.i18n.VeloxStrings
import com.velox.player.ui.i18n.formatYambyTrackLabels
import com.velox.player.ui.theme.LocalVeloxAccent
import com.velox.player.ui.theme.VeloxColors
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.launch
import java.util.Locale

@OptIn(ExperimentalLayoutApi::class)
@Composable
fun DetailScreen(
    itemId: String,
    api: MediaServerApi,
    settings: AppSettings,
    strings: VeloxStrings,
    onBack: () -> Unit,
    onOpenItem: (String) -> Unit,
    onOpenPerson: (String, String) -> Unit,
    onOpenGenre: (String) -> Unit,
    onPlay: (
        item: MediaItem,
        sourceId: String?,
        engine: PlayerEngine,
        startMs: Long,
        preferredAudioLang: String?,
        preferredSubLang: String?,
    ) -> Unit,
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val accent = LocalVeloxAccent.current
    var loading by remember(itemId) { mutableStateOf(true) }
    var item by remember(itemId) { mutableStateOf<MediaItem?>(null) }
    var versions by remember(itemId) { mutableStateOf<List<MediaItem>>(emptyList()) }
    var selectedVersionIdx by remember(itemId) { mutableIntStateOf(0) }
    var selectedAudioIdx by remember(itemId) { mutableIntStateOf(0) }
    var selectedSubIdx by remember(itemId) { mutableIntStateOf(0) }
    var seasons by remember(itemId) { mutableStateOf<List<MediaItem>>(emptyList()) }
    var selectedSeasonIdx by remember(itemId) { mutableIntStateOf(0) }
    var episodes by remember(itemId) { mutableStateOf<List<MediaItem>>(emptyList()) }
    var similar by remember(itemId) { mutableStateOf<List<MediaItem>>(emptyList()) }
    var isFav by remember(itemId) { mutableStateOf(false) }
    var isPlayed by remember(itemId) { mutableStateOf(false) }
    var engineMenuOpen by remember { mutableStateOf(false) }
    var versionMenuOpen by remember { mutableStateOf(false) }
    var audioMenuOpen by remember { mutableStateOf(false) }
    var subMenuOpen by remember { mutableStateOf(false) }
    var expandOverview by remember(itemId) { mutableStateOf(false) }

    LaunchedEffect(itemId) {
        loading = true
        runCatching {
            val detail = api.getItemDetail(itemId)
            item = detail
            isFav = detail.isFavorite
            isPlayed = detail.played

            coroutineScope {
                val verDef = async { api.findAlternateVersions(detail) }
                val simDef = async { api.getSimilar(detail.id) }
                val seriesTargetId = if (detail.isSeries) detail.id else detail.seriesId
                val seaDef = async {
                    if (!seriesTargetId.isNullOrBlank()) runCatching { api.getSeasons(seriesTargetId) }.getOrDefault(emptyList())
                    else emptyList()
                }
                val loadedVersions = verDef.await()
                versions = loadedVersions
                if (loadedVersions.size > 1 && settings.preferMediaSource.isNotBlank()) {
                    val keywords = settings.preferMediaSource.split(",").map { it.trim().lowercase(Locale.US) }.filter { it.isNotEmpty() }
                    val matchIdx = loadedVersions.indexOfFirst { v ->
                        val hay = "${v.name} ${v.mediaSources.firstOrNull()?.shortBadge.orEmpty()}".lowercase(Locale.US)
                        keywords.any { kw -> hay.contains(kw) }
                    }
                    if (matchIdx >= 0) selectedVersionIdx = matchIdx
                }
                similar = simDef.await()
                val loadedSeasons = seaDef.await()
                seasons = loadedSeasons
                if (loadedSeasons.isNotEmpty() && !seriesTargetId.isNullOrBlank()) {
                    val matchIdx = loadedSeasons.indexOfFirst { it.id == detail.seasonId }.takeIf { it >= 0 } ?: 0
                    selectedSeasonIdx = matchIdx
                    episodes = runCatching { api.getEpisodes(seriesTargetId, loadedSeasons[matchIdx].id) }.getOrDefault(emptyList())
                }
            }
        }
        loading = false
    }

    LaunchedEffect(selectedSeasonIdx, seasons) {
        val current = item ?: return@LaunchedEffect
        val seriesTargetId = if (current.isSeries) current.id else current.seriesId ?: return@LaunchedEffect
        val season = seasons.getOrNull(selectedSeasonIdx) ?: return@LaunchedEffect
        episodes = runCatching { api.getEpisodes(seriesTargetId, season.id) }.getOrDefault(emptyList())
    }

    val scroll = rememberScrollState()
    val barAlpha = ((scroll.value - 380f) / 220f).coerceIn(0f, 1f)

    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(VeloxColors.Background),
    ) {
        if (loading || item == null) {
            Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                VeloxExpressiveLoader(dotSize = 10.dp)
            }
        } else {
            val activeItem = versions.getOrNull(selectedVersionIdx) ?: item!!
            val playableTarget = if (activeItem.isSeries) {
                episodes.firstOrNull { it.playbackPositionTicks > 0L }
                    ?: episodes.firstOrNull { !it.played }
                    ?: episodes.firstOrNull()
            } else activeItem

            val src = playableTarget?.mediaSources?.firstOrNull()
            val audioStreams = src?.audioStreams.orEmpty()
            val subStreams = src?.subtitleStreams.orEmpty()
            val chosenAudio = audioStreams.getOrNull(selectedAudioIdx) ?: audioStreams.firstOrNull()
            val chosenSub = if (selectedSubIdx == -1) null else (subStreams.getOrNull(selectedSubIdx) ?: subStreams.firstOrNull())

            val useEpBg = settings.detailUseEpThumb && activeItem.isEpisode && activeItem.primaryImageTag != null
            val backdropId = when {
                useEpBg -> activeItem.id
                activeItem.backdropImageTag != null -> activeItem.id
                activeItem.parentBackdropItemId != null -> activeItem.parentBackdropItemId
                else -> activeItem.id
            }
            val backdropType = if (useEpBg) "Primary"
            else if (activeItem.backdropImageTag != null || activeItem.parentBackdropImageTag != null) "Backdrop"
            else "Primary"
            val backdropTag = if (useEpBg) activeItem.primaryImageTag
            else activeItem.backdropImageTag ?: activeItem.parentBackdropImageTag ?: activeItem.primaryImageTag
            val backdropUrl = remember(backdropId, backdropType, backdropTag) {
                api.buildImageUrl(backdropId, backdropType, backdropTag, 1080)
            }
            val logoId = if (activeItem.logoImageTag != null) activeItem.id else activeItem.seriesId
            val logoTag = activeItem.logoImageTag ?: activeItem.parentLogoImageTag
            val logoUrl = remember(logoId, logoTag) {
                if (!logoId.isNullOrBlank() && !logoTag.isNullOrBlank()) api.buildImageUrl(logoId, "Logo", logoTag, 540) else null
            }

            val screenHeightDp = LocalConfiguration.current.screenHeightDp
            val backdropHeight = (screenHeightDp / 2).coerceAtLeast(360).dp
            val contentTopPadding = ((screenHeightDp / 2) - 180).coerceAtLeast(180).dp

            // Layer 1: Yamby Full-Bleed Parallax Backdrop (respects showFanart)
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(backdropHeight)
                    .graphicsLayer {
                        translationY = -scroll.value * 0.30f
                        alpha = (1f - scroll.value / 850f).coerceIn(0.15f, 1f)
                    },
            ) {
                if (settings.showFanart) {
                    AsyncImage(
                        model = backdropUrl,
                        contentDescription = activeItem.name,
                        contentScale = ContentScale.Crop,
                        modifier = Modifier.fillMaxSize(),
                    )
                }
                Box(
                    modifier = Modifier
                        .fillMaxSize()
                        .background(
                            Brush.verticalGradient(
                                0f to Color(0x88000000),
                                0.42f to Color(0x28000000),
                                0.78f to Color(0xD80A0D12),
                                1f to VeloxColors.Background,
                            ),
                        ),
                )
            }

            // Layer 2: Scrollable Content
            Column(
                modifier = Modifier
                    .fillMaxSize()
                    .verticalScroll(scroll)
                    .padding(top = contentTopPadding, bottom = 48.dp),
            ) {
                Column(modifier = Modifier.padding(horizontal = 24.dp)) {
                    if (logoUrl != null) {
                        AsyncImage(
                            model = logoUrl,
                            contentDescription = activeItem.name,
                            contentScale = ContentScale.Fit,
                            alignment = Alignment.BottomStart,
                            modifier = Modifier
                                .height(120.dp)
                                .widthIn(max = 280.dp)
                                .padding(bottom = 12.dp),
                        )
                    } else {
                        Text(
                            text = if (activeItem.isEpisode && !activeItem.seriesName.isNullOrBlank()) activeItem.seriesName else activeItem.name,
                            color = Color.White,
                            fontSize = 26.sp,
                            fontWeight = FontWeight.ExtraBold,
                        )
                    }

                    if (activeItem.isEpisode) {
                        Spacer(Modifier.height(2.dp))
                        Text(
                            text = "${activeItem.episodeCode} : ${activeItem.name}",
                            color = Color.White,
                            fontSize = 22.sp,
                            fontWeight = FontWeight.Normal,
                        )
                    }

                    Spacer(Modifier.height(6.dp))
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(10.dp),
                    ) {
                        if (activeItem.communityRating != null && activeItem.communityRating > 0) {
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                Icon(Icons.Rounded.Star, contentDescription = null, tint = VeloxColors.Amber, modifier = Modifier.size(16.dp))
                                Spacer(Modifier.width(3.dp))
                                Text(
                                    text = String.format(Locale.US, "%.1f", activeItem.communityRating),
                                    color = Color.White,
                                    fontSize = 14.sp,
                                    fontWeight = FontWeight.Bold,
                                )
                            }
                        }
                        if (activeItem.effectiveYear != null) {
                            Text("${activeItem.effectiveYear}", color = Color.White.copy(alpha = 0.88f), fontSize = 14.sp)
                        }
                        if (activeItem.runtimeMinutes != null) {
                            Text(strings.durationLabel(activeItem.runtimeMinutes!!), color = Color.White.copy(alpha = 0.88f), fontSize = 14.sp)
                        }
                    }

                    // Interactive Yamby Version / Audio / Subtitle Chips (3 distinct tinted surfaces)
                    if (src != null) {
                        Spacer(Modifier.height(14.dp))
                        Box {
                            YambySpecChip(
                                icon = Icons.Rounded.Videocam,
                                primary = src.shortBadge,
                                secondary = null,
                                showChevron = versions.size > 1,
                                containerColor = Color.Transparent,
                                borderColor = Color(0x45FFFFFF),
                                onClick = { if (versions.size > 1) versionMenuOpen = true },
                            )
                            DropdownMenu(
                                expanded = versionMenuOpen,
                                onDismissRequest = { versionMenuOpen = false },
                                containerColor = VeloxColors.Elevated,
                            ) {
                                versions.forEachIndexed { idx, v ->
                                    val badge = v.mediaSources.firstOrNull()?.shortBadge ?: v.name
                                    DropdownMenuItem(
                                        text = { Text("${v.name} ($badge)", color = if (idx == selectedVersionIdx) accent else Color.White) },
                                        onClick = {
                                            selectedVersionIdx = idx
                                            selectedAudioIdx = 0
                                            selectedSubIdx = 0
                                            versionMenuOpen = false
                                        },
                                    )
                                }
                            }
                        }

                        if (audioStreams.isNotEmpty()) {
                            Spacer(Modifier.height(8.dp))
                            val (aPri, aSec) = formatYambyTrackLabels(
                                chosenAudio?.language,
                                chosenAudio?.title ?: chosenAudio?.displayTitle,
                                chosenAudio?.codec,
                                strings.isThai,
                                chosenAudio?.bestTitle,
                            )
                            Box {
                                YambySpecChip(
                                    icon = Icons.Rounded.MusicNote,
                                    primary = aPri,
                                    secondary = aSec,
                                    showChevron = audioStreams.size > 1,
                                    containerColor = Color(0xCC26323F),
                                    borderColor = Color(0x2EFFFFFF),
                                    onClick = { if (audioStreams.size > 1) audioMenuOpen = true },
                                )
                                DropdownMenu(
                                    expanded = audioMenuOpen,
                                    onDismissRequest = { audioMenuOpen = false },
                                    containerColor = VeloxColors.Elevated,
                                ) {
                                    audioStreams.forEachIndexed { idx, st ->
                                        val (p, s2) = formatYambyTrackLabels(st.language, st.title ?: st.displayTitle, st.codec, strings.isThai, st.bestTitle)
                                        DropdownMenuItem(
                                            text = {
                                                Column {
                                                    Text(p, color = if (idx == selectedAudioIdx) accent else Color.White, fontWeight = FontWeight.Medium)
                                                    if (!s2.isNullOrBlank()) Text(s2, color = VeloxColors.Muted, fontSize = 11.5.sp)
                                                }
                                            },
                                            onClick = {
                                                selectedAudioIdx = idx
                                                audioMenuOpen = false
                                            },
                                        )
                                    }
                                }
                            }
                        }

                        if (subStreams.isNotEmpty()) {
                            Spacer(Modifier.height(8.dp))
                            val (sPri, sSec) = if (chosenSub == null) {
                                strings.subOff to null
                            } else {
                                formatYambyTrackLabels(
                                    chosenSub.language,
                                    chosenSub.title ?: chosenSub.displayTitle,
                                    chosenSub.codec,
                                    strings.isThai,
                                    chosenSub.bestTitle,
                                )
                            }
                            Box {
                                YambySpecChip(
                                    icon = Icons.Rounded.ClosedCaption,
                                    primary = sPri,
                                    secondary = sSec,
                                    showChevron = true,
                                    containerColor = Color(0xCC342A42),
                                    borderColor = Color(0x2EFFFFFF),
                                    onClick = { subMenuOpen = true },
                                )
                                DropdownMenu(
                                    expanded = subMenuOpen,
                                    onDismissRequest = { subMenuOpen = false },
                                    containerColor = VeloxColors.Elevated,
                                ) {
                                    DropdownMenuItem(
                                        text = { Text(strings.subOff, color = if (selectedSubIdx == -1) accent else Color.White) },
                                        onClick = {
                                            selectedSubIdx = -1
                                            subMenuOpen = false
                                        },
                                    )
                                    subStreams.forEachIndexed { idx, st ->
                                        val (p, s2) = formatYambyTrackLabels(st.language, st.title ?: st.displayTitle, st.codec, strings.isThai, st.bestTitle)
                                        DropdownMenuItem(
                                            text = {
                                                Column {
                                                    Text(p, color = if (idx == selectedSubIdx) accent else Color.White, fontWeight = FontWeight.Medium)
                                                    if (!s2.isNullOrBlank()) Text(s2, color = VeloxColors.Muted, fontSize = 11.5.sp)
                                                }
                                            },
                                            onClick = {
                                                selectedSubIdx = idx
                                                subMenuOpen = false
                                            },
                                        )
                                    }
                                }
                            }
                        }
                    }

                    // Yamby Compact Left-Aligned Play / Split-Progress Resume (8dp radius, dual-clipped text) + Engine Dropdown
                    if (playableTarget != null) {
                        Spacer(Modifier.height(16.dp))
                        val hasResume = playableTarget.playbackPositionTicks > 0L && playableTarget.progressFraction in 0.01f..0.96f
                        val playLabel = if (hasResume) {
                            "${strings.resume} (${strings.remainingLabel(playableTarget.remainingSeconds)})"
                        } else {
                            strings.play
                        }
                        val chosenAudioLang = chosenAudio?.language
                        val chosenSubLang = if (selectedSubIdx == -1) "off" else chosenSub?.language
                        val fillFraction = playableTarget.progressFraction.coerceIn(0.08f, 0.96f)

                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(12.dp),
                        ) {
                            Box(
                                modifier = Modifier
                                    .weight(1f, fill = false)
                                    .widthIn(min = 116.dp)
                                    .height(48.dp)
                                    .clip(RoundedCornerShape(8.dp))
                                    .drawBehind {
                                        drawRect(if (hasResume) Color(0xFF424752) else accent)
                                        if (hasResume) {
                                            drawRect(
                                                color = accent,
                                                size = Size(size.width * fillFraction, size.height),
                                            )
                                        }
                                    }
                                    .bounceClickable(
                                        onLongClick = if (settings.holdPlayAltEngine) {
                                            {
                                                val altEngine = if (settings.defaultEngine == PlayerEngine.MPV) PlayerEngine.EXO else PlayerEngine.MPV
                                                onPlay(
                                                    playableTarget,
                                                    playableTarget.mediaSources.firstOrNull()?.id,
                                                    altEngine,
                                                    if (hasResume) playableTarget.playbackPositionTicks / 10_000L else 0L,
                                                    chosenAudioLang,
                                                    chosenSubLang,
                                                )
                                            }
                                        } else null,
                                    ) {
                                        onPlay(
                                            playableTarget,
                                            playableTarget.mediaSources.firstOrNull()?.id,
                                            settings.defaultEngine,
                                            if (hasResume) playableTarget.playbackPositionTicks / 10_000L else 0L,
                                            chosenAudioLang,
                                            chosenSubLang,
                                        )
                                    },
                                contentAlignment = Alignment.Center,
                            ) {
                                if (hasResume) {
                                    // drawWithContent precedes padding so clipRect matches the full button width
                                    Row(
                                        modifier = Modifier
                                            .fillMaxHeight()
                                            .drawWithContent {
                                                clipRect(right = size.width * fillFraction) {
                                                    this@drawWithContent.drawContent()
                                                }
                                            }
                                            .padding(horizontal = 24.dp),
                                        verticalAlignment = Alignment.CenterVertically,
                                        horizontalArrangement = Arrangement.Center,
                                    ) {
                                        YambyResumePlayIcon(tint = Color(0xFF071B36))
                                        Spacer(Modifier.width(8.dp))
                                        Text(
                                            text = playLabel,
                                            color = Color(0xFF071B36),
                                            fontSize = 14.5.sp,
                                            fontWeight = FontWeight.Bold,
                                            maxLines = 1,
                                            overflow = TextOverflow.Ellipsis,
                                        )
                                    }
                                    Row(
                                        modifier = Modifier
                                            .fillMaxHeight()
                                            .drawWithContent {
                                                clipRect(left = size.width * fillFraction) {
                                                    this@drawWithContent.drawContent()
                                                }
                                            }
                                            .padding(horizontal = 24.dp),
                                        verticalAlignment = Alignment.CenterVertically,
                                        horizontalArrangement = Arrangement.Center,
                                    ) {
                                        YambyResumePlayIcon(tint = Color(0xFFF1F5F9))
                                        Spacer(Modifier.width(8.dp))
                                        Text(
                                            text = playLabel,
                                            color = Color(0xFFF1F5F9),
                                            fontSize = 14.5.sp,
                                            fontWeight = FontWeight.Bold,
                                            maxLines = 1,
                                            overflow = TextOverflow.Ellipsis,
                                        )
                                    }
                                } else {
                                    Row(
                                        modifier = Modifier
                                            .fillMaxHeight()
                                            .padding(horizontal = 24.dp),
                                        verticalAlignment = Alignment.CenterVertically,
                                        horizontalArrangement = Arrangement.Center,
                                    ) {
                                        Icon(Icons.Rounded.PlayArrow, contentDescription = null, tint = Color(0xFF071B36), modifier = Modifier.size(20.dp))
                                        Spacer(Modifier.width(6.dp))
                                        Text(
                                            text = playLabel,
                                            color = Color(0xFF071B36),
                                            fontSize = 14.5.sp,
                                            fontWeight = FontWeight.Bold,
                                            maxLines = 1,
                                            overflow = TextOverflow.Ellipsis,
                                        )
                                    }
                                }
                            }

                            Box {
                                Box(
                                    modifier = Modifier
                                        .size(48.dp)
                                        .clip(RoundedCornerShape(8.dp))
                                        .background(accent)
                                        .bounceClickable { engineMenuOpen = true },
                                    contentAlignment = Alignment.Center,
                                ) {
                                    Icon(Icons.Rounded.KeyboardArrowDown, contentDescription = null, tint = Color(0xFF071B36), modifier = Modifier.size(24.dp))
                                }
                                DropdownMenu(
                                    expanded = engineMenuOpen,
                                    onDismissRequest = { engineMenuOpen = false },
                                    containerColor = VeloxColors.Elevated,
                                ) {
                                    DropdownMenuItem(
                                        text = { Text("เล่นด้วย MPV (เนทีฟ libass)", color = Color.White) },
                                        onClick = {
                                            engineMenuOpen = false
                                            onPlay(
                                                playableTarget,
                                                playableTarget.mediaSources.firstOrNull()?.id,
                                                PlayerEngine.MPV,
                                                if (hasResume) playableTarget.playbackPositionTicks / 10_000L else 0L,
                                                chosenAudioLang,
                                                chosenSubLang,
                                            )
                                        },
                                    )
                                    DropdownMenuItem(
                                        text = { Text("เล่นด้วย ExoPlayer (Media3)", color = Color.White) },
                                        onClick = {
                                            engineMenuOpen = false
                                            onPlay(
                                                playableTarget,
                                                playableTarget.mediaSources.firstOrNull()?.id,
                                                PlayerEngine.EXO,
                                                if (hasResume) playableTarget.playbackPositionTicks / 10_000L else 0L,
                                                chosenAudioLang,
                                                chosenSubLang,
                                            )
                                        },
                                    )
                                    if (hasResume) {
                                        DropdownMenuItem(
                                            text = { Text(if (strings.isThai) "เริ่มเล่นตั้งแต่ต้น" else "Play from start", color = accent) },
                                            onClick = {
                                                engineMenuOpen = false
                                                onPlay(
                                                    playableTarget,
                                                    playableTarget.mediaSources.firstOrNull()?.id,
                                                    settings.defaultEngine,
                                                    0L,
                                                    chosenAudioLang,
                                                    chosenSubLang,
                                                )
                                            },
                                        )
                                    }
                                }
                            }
                        }
                    }

                    // Overview
                    val overview = activeItem.overview?.trim().orEmpty()
                    if (overview.isNotEmpty()) {
                        Spacer(Modifier.height(16.dp))
                        Text(
                            text = overview,
                            color = Color.White.copy(alpha = 0.86f),
                            fontSize = 14.sp,
                            lineHeight = 20.sp,
                            maxLines = if (expandOverview) Int.MAX_VALUE else 4,
                            overflow = TextOverflow.Ellipsis,
                            modifier = Modifier.clickable { expandOverview = !expandOverview },
                        )
                    }

                    // Tappable Genre chips
                    if (activeItem.genres.isNotEmpty()) {
                        Spacer(Modifier.height(12.dp))
                        FlowRow(
                            horizontalArrangement = Arrangement.spacedBy(8.dp),
                            verticalArrangement = Arrangement.spacedBy(8.dp),
                        ) {
                            activeItem.genres.take(6).forEach { g ->
                                Box(
                                    modifier = Modifier
                                        .clip(RoundedCornerShape(8.dp))
                                        .background(VeloxColors.SkyAccentSoft.copy(alpha = 0.45f))
                                        .border(0.8.dp, VeloxColors.SkyAccent.copy(alpha = 0.35f), RoundedCornerShape(8.dp))
                                        .bounceClickable { onOpenGenre(g) }
                                        .padding(horizontal = 10.dp, vertical = 5.dp),
                                ) {
                                    Text(g, color = VeloxColors.SkyAccent, fontSize = 12.sp, fontWeight = FontWeight.SemiBold)
                                }
                            }
                        }
                    }
                }

                // Horizontal 16:9 Episodes Carousel with Yamby Duration Pill + Wavy Progress + < # > Switcher
                if (episodes.isNotEmpty()) {
                    Spacer(Modifier.height(22.dp))
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 24.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        val seasonLabel = when {
                            strings.isThai && seasons.isNotEmpty() -> "ตอนจากซีซัน ${selectedSeasonIdx + 1}"
                            else -> seasons.getOrNull(selectedSeasonIdx)?.name ?: strings.episodes
                        }
                        Text(
                            text = seasonLabel,
                            color = Color.White,
                            fontSize = 16.sp,
                            fontWeight = FontWeight.Medium,
                            modifier = Modifier.weight(1f),
                        )
                        if (seasons.size > 1) {
                            Row(
                                modifier = Modifier
                                    .clip(CircleShape)
                                    .border(0.8.dp, VeloxColors.CardBorder, CircleShape)
                                    .padding(horizontal = 6.dp, vertical = 2.dp),
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                IconButton(
                                    onClick = { if (selectedSeasonIdx > 0) selectedSeasonIdx-- },
                                    modifier = Modifier.size(28.dp),
                                ) {
                                    Icon(Icons.Rounded.ChevronLeft, contentDescription = null, tint = Color.White)
                                }
                                Text("${selectedSeasonIdx + 1}/${seasons.size}", color = Color.White, fontSize = 12.5.sp, fontWeight = FontWeight.Bold)
                                IconButton(
                                    onClick = { if (selectedSeasonIdx < seasons.lastIndex) selectedSeasonIdx++ },
                                    modifier = Modifier.size(28.dp),
                                ) {
                                    Icon(Icons.Rounded.ChevronRight, contentDescription = null, tint = Color.White)
                                }
                            }
                        }
                    }
                    Spacer(Modifier.height(10.dp))
                    LazyRow(
                        contentPadding = PaddingValues(horizontal = 24.dp),
                        horizontalArrangement = Arrangement.spacedBy(12.dp),
                    ) {
                        items(episodes, key = { it.id }) { ep ->
                            val epImg = remember(ep.id, ep.primaryImageTag) {
                                api.buildImageUrl(ep.id, "Primary", ep.primaryImageTag, 460)
                            }
                            Column(
                                modifier = Modifier
                                    .width(190.dp)
                                    .bounceClickable { onOpenItem(ep.id) },
                            ) {
                                Box(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .aspectRatio(16f / 9f)
                                        .clip(RoundedCornerShape(10.dp))
                                        .background(VeloxColors.Elevated)
                                        .border(
                                            width = if (ep.id == activeItem.id) 1.5.dp else 0.8.dp,
                                            color = if (ep.id == activeItem.id) accent else VeloxColors.CardBorder,
                                            shape = RoundedCornerShape(10.dp),
                                        ),
                                ) {
                                    AsyncImage(
                                        model = epImg,
                                        contentDescription = ep.name,
                                        contentScale = ContentScale.Crop,
                                        modifier = Modifier.fillMaxSize(),
                                    )
                                    val badgeText = when {
                                        ep.remainingSeconds > 0 -> strings.remainingLabel(ep.remainingSeconds)
                                        ep.runtimeMinutes != null -> strings.durationLabel(ep.runtimeMinutes!!)
                                        else -> null
                                    }
                                    if (badgeText != null) {
                                        Box(
                                            modifier = Modifier
                                                .align(Alignment.BottomStart)
                                                .padding(start = 7.dp, bottom = if (ep.progressFraction > 0f) 11.dp else 7.dp)
                                                .clip(RoundedCornerShape(7.dp))
                                                .background(Color(0xC81C3A63))
                                                .padding(horizontal = 7.dp, vertical = 2.dp),
                                        ) {
                                            Text(badgeText, color = VeloxColors.SkyAccent, fontSize = 10.5.sp, fontWeight = FontWeight.SemiBold)
                                        }
                                    }
                                    if (ep.progressFraction > 0f) {
                                        VeloxMiniWavyProgress(
                                            progress = ep.progressFraction,
                                            modifier = Modifier
                                                .align(Alignment.BottomCenter)
                                                .fillMaxWidth()
                                                .padding(horizontal = 6.dp, vertical = 2.dp),
                                        )
                                    }
                                }
                                Spacer(Modifier.height(6.dp))
                                Text(
                                    text = "${ep.episodeCode} : ${ep.name}",
                                    color = if (ep.id == activeItem.id) accent else VeloxColors.Foreground,
                                    fontSize = 12.5.sp,
                                    fontWeight = FontWeight.Medium,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis,
                                )
                            }
                        }
                    }
                }

                // Cast & Crew
                if (activeItem.people.isNotEmpty()) {
                    Spacer(Modifier.height(22.dp))
                    Text(
                        text = strings.castAndCrew,
                        color = Color.White,
                        fontSize = 17.sp,
                        fontWeight = FontWeight.Bold,
                        modifier = Modifier.padding(horizontal = 24.dp),
                    )
                    Spacer(Modifier.height(10.dp))
                    LazyRow(
                        contentPadding = PaddingValues(horizontal = 24.dp),
                        horizontalArrangement = Arrangement.spacedBy(12.dp),
                    ) {
                        items(activeItem.people.take(18), key = { "${it.id}_${it.name}" }) { person ->
                            val pUrl = remember(person.id, person.primaryImageTag) {
                                api.buildImageUrl(person.id, "Primary", person.primaryImageTag, 300)
                            }
                            Column(
                                horizontalAlignment = Alignment.CenterHorizontally,
                                modifier = Modifier
                                    .width(84.dp)
                                    .bounceClickable { onOpenPerson(person.id, person.name) },
                            ) {
                                AsyncImage(
                                    model = pUrl,
                                    contentDescription = person.name,
                                    contentScale = ContentScale.Crop,
                                    modifier = Modifier
                                        .size(74.dp)
                                        .clip(CircleShape)
                                        .background(VeloxColors.Elevated),
                                )
                                Spacer(Modifier.height(6.dp))
                                Text(person.name, color = Color.White, fontSize = 12.sp, fontWeight = FontWeight.Medium, maxLines = 1, overflow = TextOverflow.Ellipsis)
                                if (!person.role.isNullOrBlank()) {
                                    Text(person.role, color = VeloxColors.Muted, fontSize = 11.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
                                }
                            }
                        }
                    }
                }

                // Yamby Horizontal Media Info Cards
                if (src != null) {
                    Spacer(Modifier.height(22.dp))
                    Text(
                        text = if (strings.isThai) "ข้อมูลไฟล์สื่อ" else "Media Info",
                        color = Color.White,
                        fontSize = 17.sp,
                        fontWeight = FontWeight.Bold,
                        modifier = Modifier.padding(horizontal = 24.dp),
                    )
                    Spacer(Modifier.height(10.dp))
                    LazyRow(
                        contentPadding = PaddingValues(horizontal = 24.dp),
                        horizontalArrangement = Arrangement.spacedBy(10.dp),
                    ) {
                        src.videoStream?.let { v ->
                            item {
                                MediaInfoCard(
                                    title = if (strings.isThai) "วิดีโอ" else "Video",
                                    lines = listOfNotNull(
                                        "${v.width ?: 0}x${v.height ?: 0}",
                                        v.codec?.uppercase(),
                                        v.videoRange?.takeIf { it.isNotBlank() },
                                        src.size?.let { "${String.format(Locale.US, "%.2f", it / 1_073_741_824.0)} GB" },
                                    ),
                                )
                            }
                        }
                        if (audioStreams.isNotEmpty()) {
                            item {
                                MediaInfoCard(
                                    title = if (strings.isThai) "เสียง (${audioStreams.size})" else "Audio (${audioStreams.size})",
                                    lines = audioStreams.take(3).map { it.bestTitle },
                                )
                            }
                        }
                        if (subStreams.isNotEmpty()) {
                            item {
                                MediaInfoCard(
                                    title = if (strings.isThai) "ซับไตเติล (${subStreams.size})" else "Subtitles (${subStreams.size})",
                                    lines = subStreams.take(3).map { it.bestTitle },
                                )
                            }
                        }
                    }
                }

                // External Links (IMDb / TMDB)
                val extLinks = buildList {
                    activeItem.providerIds.entries.firstOrNull { it.key.equals("imdb", true) }?.value?.takeIf { it.isNotBlank() }?.let {
                        add("IMDb" to "https://www.imdb.com/title/$it")
                    }
                    activeItem.providerIds.entries.firstOrNull { it.key.equals("tmdb", true) }?.value?.takeIf { it.isNotBlank() }?.let {
                        val kind = if (activeItem.isSeries || activeItem.isEpisode) "tv" else "movie"
                        add("TMDB" to "https://www.themoviedb.org/$kind/$it")
                    }
                }
                if (extLinks.isNotEmpty()) {
                    Spacer(Modifier.height(20.dp))
                    Row(
                        modifier = Modifier.padding(horizontal = 24.dp),
                        horizontalArrangement = Arrangement.spacedBy(10.dp),
                    ) {
                        extLinks.forEach { (label, url) ->
                            Row(
                                modifier = Modifier
                                    .clip(RoundedCornerShape(10.dp))
                                    .background(VeloxColors.Surface)
                                    .border(0.8.dp, VeloxColors.CardBorder, RoundedCornerShape(10.dp))
                                    .bounceClickable {
                                        runCatching { context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url))) }
                                    }
                                    .padding(horizontal = 12.dp, vertical = 7.dp),
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Text(label, color = VeloxColors.SkyAccent, fontSize = 12.5.sp, fontWeight = FontWeight.Bold)
                                Spacer(Modifier.width(5.dp))
                                Icon(Icons.AutoMirrored.Rounded.OpenInNew, contentDescription = null, tint = VeloxColors.Muted, modifier = Modifier.size(14.dp))
                            }
                        }
                    }
                }

                // Similar
                if (similar.isNotEmpty()) {
                    Spacer(Modifier.height(22.dp))
                    Text(
                        text = strings.similar,
                        color = Color.White,
                        fontSize = 17.sp,
                        fontWeight = FontWeight.Bold,
                        modifier = Modifier.padding(horizontal = 24.dp),
                    )
                    Spacer(Modifier.height(10.dp))
                    LazyRow(
                        contentPadding = PaddingValues(horizontal = 24.dp),
                        horizontalArrangement = Arrangement.spacedBy(10.dp),
                    ) {
                        items(similar, key = { it.id }) { sim ->
                            VeloxPosterCard(
                                item = sim,
                                api = api,
                                showRating = settings.showRatingOnPoster,
                                blurRating = settings.blurRating,
                                blurRadius = settings.blurRadius,
                            ) {
                                onOpenItem(sim.id)
                            }
                        }
                    }
                }
            }
        }

        // Layer 3: Pinned Floating Top Bar
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .background(VeloxColors.Background.copy(alpha = barAlpha))
                .statusBarsPadding()
                .height(56.dp)
                .padding(horizontal = 8.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            IconButton(onClick = onBack) {
                Icon(Icons.AutoMirrored.Rounded.ArrowBack, contentDescription = null, tint = Color.White)
            }
            Text(
                text = item?.name.orEmpty(),
                color = Color.White.copy(alpha = barAlpha),
                fontSize = 17.sp,
                fontWeight = FontWeight.Bold,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
                modifier = Modifier.weight(1f),
            )
            IconButton(
                onClick = {
                    val next = !isPlayed
                    isPlayed = next
                    scope.launch { runCatching { api.setPlayed(itemId, next) } }
                },
            ) {
                Icon(
                    imageVector = Icons.Outlined.CheckCircle,
                    contentDescription = null,
                    tint = if (isPlayed) accent else Color.White,
                )
            }
            IconButton(
                onClick = {
                    val next = !isFav
                    isFav = next
                    scope.launch { runCatching { api.setFavorite(itemId, next) } }
                },
            ) {
                Icon(
                    imageVector = if (isFav) Icons.Rounded.Favorite else Icons.Outlined.FavoriteBorder,
                    contentDescription = null,
                    tint = if (isFav) Color(0xFFFF5A7A) else Color.White,
                )
            }
        }
    }
}

@Composable
private fun MediaInfoCard(title: String, lines: List<String>) {
    Column(
        modifier = Modifier
            .width(172.dp)
            .clip(RoundedCornerShape(12.dp))
            .background(VeloxColors.Surface)
            .border(0.8.dp, VeloxColors.CardBorder, RoundedCornerShape(12.dp))
            .padding(12.dp),
    ) {
        Text(title, color = VeloxColors.SkyAccent, fontSize = 12.5.sp, fontWeight = FontWeight.Bold)
        Spacer(Modifier.height(6.dp))
        lines.forEach { line ->
            Text(line, color = Color.White.copy(alpha = 0.85f), fontSize = 12.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
        }
    }
}

@Composable
private fun YambyResumePlayIcon(
    tint: Color,
    modifier: Modifier = Modifier.size(18.dp),
) {
    Canvas(modifier = modifier) {
        val barWidth = size.width * 0.16f
        val barHeight = size.height * 0.72f
        val barTop = (size.height - barHeight) / 2f
        drawRoundRect(
            color = tint,
            topLeft = Offset(size.width * 0.08f, barTop),
            size = Size(barWidth, barHeight),
            cornerRadius = CornerRadius(barWidth / 2f, barWidth / 2f),
        )
        val triLeft = size.width * 0.34f
        val triRight = size.width * 0.92f
        val triPath = Path().apply {
            moveTo(triLeft, barTop)
            lineTo(triRight, size.height / 2f)
            lineTo(triLeft, barTop + barHeight)
            close()
        }
        drawPath(path = triPath, color = tint)
    }
}

@Composable
private fun YambySpecChip(
    icon: ImageVector,
    primary: String,
    secondary: String?,
    showChevron: Boolean,
    containerColor: Color,
    borderColor: Color = Color(0x2EFFFFFF),
    onClick: () -> Unit,
) {
    val hasSecondary = !secondary.isNullOrBlank()
    val compactLineStyle = LineHeightStyle(
        alignment = LineHeightStyle.Alignment.Center,
        trim = LineHeightStyle.Trim.Both,
    )
    val noPad = PlatformTextStyle(includeFontPadding = false)
    Row(
        modifier = Modifier
            .heightIn(min = if (hasSecondary) 40.dp else 32.dp)
            .clip(RoundedCornerShape(8.dp))
            .background(containerColor)
            .border(0.8.dp, borderColor, RoundedCornerShape(8.dp))
            .bounceClickable(scaleDown = 0.96f, onClick = onClick)
            .padding(horizontal = 12.dp, vertical = if (hasSecondary) 4.dp else 0.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(
            imageVector = icon,
            contentDescription = null,
            tint = Color.White.copy(alpha = 0.90f),
            modifier = Modifier.size(16.dp),
        )
        Spacer(Modifier.width(9.dp))
        Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(
                text = primary,
                color = Color.White.copy(alpha = 0.94f),
                style = TextStyle(
                    fontSize = 12.5.sp,
                    lineHeight = 15.sp,
                    fontWeight = FontWeight.Medium,
                    platformStyle = noPad,
                    lineHeightStyle = compactLineStyle,
                ),
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
            )
            if (hasSecondary) {
                Text(
                    text = secondary!!,
                    color = Color.White.copy(alpha = 0.62f),
                    style = TextStyle(
                        fontSize = 11.sp,
                        lineHeight = 13.5.sp,
                        fontWeight = FontWeight.Normal,
                        platformStyle = noPad,
                        lineHeightStyle = compactLineStyle,
                    ),
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                )
            }
        }
        if (showChevron) {
            Spacer(Modifier.width(8.dp))
            Icon(
                imageVector = Icons.AutoMirrored.Rounded.KeyboardArrowRight,
                contentDescription = null,
                tint = Color.White.copy(alpha = 0.65f),
                modifier = Modifier.size(15.dp),
            )
        }
    }
}
