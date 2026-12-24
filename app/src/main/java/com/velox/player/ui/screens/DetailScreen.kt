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
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material.icons.rounded.ChevronLeft
import androidx.compose.material.icons.rounded.ChevronRight
import androidx.compose.material.icons.rounded.Favorite
import androidx.compose.material.icons.rounded.KeyboardArrowDown
import androidx.compose.material.icons.rounded.MoreVert
import androidx.compose.material.icons.rounded.Movie
import androidx.compose.material.icons.rounded.MusicNote
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.Videocam
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Slider
import androidx.compose.material3.SliderDefaults
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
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
import androidx.compose.ui.graphics.painter.Painter
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.PlatformTextStyle
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.LineHeightStyle
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextDecoration
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil3.compose.AsyncImage
import com.velox.player.R
import com.velox.player.data.api.MediaServerApi
import com.velox.player.data.model.AppSettings
import com.velox.player.data.model.MediaItem
import com.velox.player.data.model.MediaSource
import com.velox.player.data.model.MediaStream
import com.velox.player.data.model.PlayerEngine
import com.velox.player.ui.components.VeloxExpressiveLoader
import com.velox.player.ui.components.VeloxMiniWavyProgress
import com.velox.player.ui.components.VeloxPosterCard
import com.velox.player.ui.components.bounceClickable
import com.velox.player.ui.i18n.VeloxStrings
import com.velox.player.ui.theme.LocalVeloxAccent
import com.velox.player.ui.theme.VeloxColors
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.launch
import java.time.Instant
import java.time.OffsetDateTime
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.util.Locale
import kotlin.math.roundToInt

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
    onOpenStudio: (String) -> Unit = {},
    onScrollDownChanged: (Boolean) -> Unit = {},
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
    var nextUp by remember(itemId) { mutableStateOf<List<MediaItem>>(emptyList()) }
    var episodes by remember(itemId) { mutableStateOf<List<MediaItem>>(emptyList()) }
    var similar by remember(itemId) { mutableStateOf<List<MediaItem>>(emptyList()) }
    var collections by remember(itemId) { mutableStateOf<List<MediaItem>>(emptyList()) }
    var isFav by remember(itemId) { mutableStateOf(false) }
    var isPlayed by remember(itemId) { mutableStateOf(false) }
    var engineMenuOpen by remember { mutableStateOf(false) }
    var versionMenuOpen by remember { mutableStateOf(false) }
    var audioMenuOpen by remember { mutableStateOf(false) }
    var subMenuOpen by remember { mutableStateOf(false) }
    var moreMenuOpen by remember { mutableStateOf(false) }
    var refreshNonce by remember(itemId) { mutableIntStateOf(0) }
    var expandOverview by remember(itemId) { mutableStateOf(false) }

    LaunchedEffect(itemId, refreshNonce) {
        loading = true
        runCatching {
            val detail = api.getItemDetail(itemId)
            item = detail
            isFav = detail.isFavorite
            isPlayed = detail.played

            coroutineScope {
                val verDef = async { api.findAlternateVersions(detail) }
                val simDef = async { api.getSimilar(detail.id) }
                val colDef = async { api.getItemCollections(detail.id) }
                val seriesTargetId = if (detail.isSeries) detail.id else detail.seriesId
                val seaDef = async {
                    if (!seriesTargetId.isNullOrBlank()) runCatching { api.getSeasons(seriesTargetId) }.getOrDefault(emptyList())
                    else emptyList()
                }
                val nextUpDef = async {
                    if (detail.isSeries) api.getSeriesNextUp(detail.id) else emptyList()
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
                collections = colDef.await()
                val loadedSeasons = seaDef.await()
                seasons = loadedSeasons
                val loadedNextUp = nextUpDef.await()
                nextUp = loadedNextUp

                episodes = when {
                    detail.isSeason && !seriesTargetId.isNullOrBlank() ->
                        runCatching { api.getEpisodes(seriesTargetId, detail.id) }.getOrDefault(emptyList())
                    detail.isEpisode && !seriesTargetId.isNullOrBlank() ->
                        runCatching { api.getEpisodes(seriesTargetId, detail.seasonId ?: loadedSeasons.firstOrNull()?.id) }.getOrDefault(emptyList())
                    detail.isSeries && loadedSeasons.isNotEmpty() && loadedNextUp.isEmpty() ->
                        runCatching { api.getEpisodes(detail.id, loadedSeasons.first().id) }.getOrDefault(emptyList())
                    else -> emptyList()
                }
            }
        }
        loading = false
    }

    val scroll = rememberScrollState()
    LaunchedEffect(itemId, scroll) {
        var lastScrollVal = scroll.value
        snapshotFlow { scroll.value }.collect { cur ->
            if (cur > lastScrollVal + 18 && cur > 90) {
                onScrollDownChanged(true)
                lastScrollVal = cur
            } else if (cur < lastScrollVal - 18 || cur < 40) {
                onScrollDownChanged(false)
                lastScrollVal = cur
            }
        }
    }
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
            val seriesNextUpList = remember(nextUp, episodes) {
                if (nextUp.isNotEmpty()) nextUp else episodes
            }
            val playableTarget = when {
                activeItem.isSeries -> seriesNextUpList.firstOrNull()
                activeItem.isSeason -> episodes.firstOrNull { it.playbackPositionTicks > 0L }
                    ?: episodes.firstOrNull { !it.played }
                    ?: episodes.firstOrNull()
                else -> activeItem
            }

            // Yamby m5348 & m5344: only show spec chips & Media Info when the item itself owns MediaSources
            val ownMediaSources = activeItem.mediaSources
            val src = ownMediaSources.firstOrNull()
            val audioStreams = src?.audioStreams.orEmpty()
            val subStreams = src?.subtitleStreams.orEmpty()
            val chosenAudio = audioStreams.getOrNull(selectedAudioIdx) ?: audioStreams.firstOrNull()
            val chosenSub = if (selectedSubIdx == -1) null else (subStreams.getOrNull(selectedSubIdx) ?: subStreams.firstOrNull())

            // Yamby m5347: Episode prefers Primary -> Backdrop -> ParentBackdrop when detailUseEpThumb = true
            val useEpBg = settings.detailUseEpThumb && activeItem.isEpisode && activeItem.primaryImageTag != null
            val backdropId = when {
                useEpBg -> activeItem.id
                activeItem.backdropImageTag != null -> activeItem.id
                activeItem.parentBackdropItemId != null -> activeItem.parentBackdropItemId
                else -> activeItem.id
            }
            val backdropType = when {
                useEpBg -> "Primary"
                activeItem.backdropImageTag != null || activeItem.parentBackdropImageTag != null -> "Backdrop"
                else -> "Primary"
            }
            val backdropTag = when {
                useEpBg -> activeItem.primaryImageTag
                activeItem.backdropImageTag != null -> activeItem.backdropImageTag
                activeItem.parentBackdropImageTag != null -> activeItem.parentBackdropImageTag
                else -> activeItem.primaryImageTag
            }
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
            val contentTopPadding = ((screenHeightDp / 2) - 165).coerceAtLeast(195).dp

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
                                0f to Color.Transparent,
                                0.25f to Color.Transparent,
                                0.50f to VeloxColors.Background.copy(alpha = 0.15f),
                                0.75f to VeloxColors.Background.copy(alpha = 0.40f),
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
                    .padding(top = contentTopPadding, bottom = 112.dp),
            ) {
                Column(modifier = Modifier.padding(horizontal = 24.dp)) {
                    val parentSeriesId = if ((activeItem.isEpisode || activeItem.isSeason) && !activeItem.seriesId.isNullOrBlank()) {
                        activeItem.seriesId
                    } else null
                    val logoClickModifier = if (parentSeriesId != null) {
                        Modifier.clickable { onOpenItem(parentSeriesId) }
                    } else Modifier

                    if (logoUrl != null) {
                        AsyncImage(
                            model = logoUrl,
                            contentDescription = activeItem.name,
                            contentScale = ContentScale.Fit,
                            alignment = Alignment.BottomStart,
                            modifier = Modifier
                                .height(120.dp)
                                .widthIn(max = 280.dp)
                                .then(logoClickModifier)
                                .padding(bottom = 16.dp),
                        )
                    } else {
                        val headerTitle = if ((activeItem.isEpisode || activeItem.isSeason) && !activeItem.seriesName.isNullOrBlank()) {
                            activeItem.seriesName
                        } else {
                            activeItem.name
                        }
                        Text(
                            text = headerTitle,
                            color = Color.White.copy(alpha = 0.80f),
                            fontSize = 30.sp,
                            lineHeight = 36.sp,
                            fontWeight = FontWeight.SemiBold,
                            maxLines = 3,
                            overflow = TextOverflow.Ellipsis,
                            modifier = Modifier
                                .then(logoClickModifier)
                                .padding(bottom = 8.dp),
                        )
                    }

                    if (activeItem.isEpisode) {
                        Spacer(Modifier.height(2.dp))
                        val epHeading = if (activeItem.episodeCode.isNotBlank()) {
                            "${activeItem.episodeCode} : ${activeItem.name}"
                        } else activeItem.name
                        Text(
                            text = epHeading,
                            color = Color.White,
                            fontSize = 22.sp,
                            fontWeight = FontWeight.Normal,
                        )
                    } else if (activeItem.isSeason && !activeItem.seriesName.isNullOrBlank()) {
                        Spacer(Modifier.height(2.dp))
                        Text(
                            text = activeItem.name,
                            color = Color.White,
                            fontSize = 22.sp,
                            fontWeight = FontWeight.Normal,
                        )
                    }

                    Spacer(Modifier.height(6.dp))
                    FlowRow(
                        horizontalArrangement = Arrangement.spacedBy(10.dp),
                        verticalArrangement = Arrangement.spacedBy(4.dp),
                    ) {
                        if (activeItem.communityRating != null && activeItem.communityRating > 0) {
                            Row(
                                modifier = Modifier.align(Alignment.CenterVertically),
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Icon(
                                    painter = painterResource(R.drawable.ic_yamby_star),
                                    contentDescription = null,
                                    tint = accent,
                                    modifier = Modifier.size(18.dp),
                                )
                                Spacer(Modifier.width(4.dp))
                                Text(
                                    text = String.format(Locale.US, "%.1f", activeItem.communityRating),
                                    color = Color.White,
                                    fontSize = 14.sp,
                                    lineHeight = 20.sp,
                                    fontWeight = FontWeight.Normal,
                                )
                            }
                        }
                        if (activeItem.criticRating != null && activeItem.criticRating > 0) {
                            val isFresh = activeItem.criticRating >= 50
                            Row(
                                modifier = Modifier.align(Alignment.CenterVertically),
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Icon(
                                    painter = painterResource(
                                        if (isFresh) R.drawable.ic_yamby_tomato_fresh
                                        else R.drawable.ic_yamby_tomato_rotten,
                                    ),
                                    contentDescription = null,
                                    tint = accent,
                                    modifier = Modifier.size(18.dp),
                                )
                                Spacer(Modifier.width(4.dp))
                                Text(
                                    text = "${activeItem.criticRating}%",
                                    color = Color.White,
                                    fontSize = 14.sp,
                                    lineHeight = 20.sp,
                                    fontWeight = FontWeight.Normal,
                                )
                            }
                        }
                        val officialRating = activeItem.officialRating?.trim()?.takeIf { it.isNotEmpty() }
                        if (officialRating != null) {
                            Text(
                                text = officialRating,
                                color = accent,
                                fontSize = 12.sp,
                                lineHeight = 16.sp,
                                fontWeight = FontWeight.Normal,
                                modifier = Modifier
                                    .align(Alignment.CenterVertically)
                                    .border(1.dp, accent, RoundedCornerShape(4.dp))
                                    .padding(horizontal = 6.dp, vertical = 2.dp),
                            )
                        }
                        val dateOrYearText = when {
                            activeItem.isEpisode ->
                                formatEmbyDateOnly(activeItem.premiereDate) ?: activeItem.effectiveYear?.toString()
                            activeItem.isSeries ->
                                formatSeriesYearRange(
                                    year = activeItem.effectiveYear,
                                    status = activeItem.status,
                                    endDate = activeItem.endDate,
                                    isThai = strings.isThai,
                                )
                            else -> activeItem.effectiveYear?.toString()
                        }
                        if (!dateOrYearText.isNullOrBlank()) {
                            Text(
                                text = dateOrYearText,
                                color = Color.White.copy(alpha = 0.88f),
                                fontSize = 14.sp,
                                lineHeight = 20.sp,
                                fontWeight = FontWeight.Normal,
                                modifier = Modifier.align(Alignment.CenterVertically),
                            )
                        }
                        if (activeItem.isSeries) {
                            if (seasons.isNotEmpty()) {
                                Text(
                                    text = if (strings.isThai) "${seasons.size} ซีซัน"
                                    else if (seasons.size == 1) "1 Season"
                                    else "${seasons.size} Seasons",
                                    color = accent,
                                    fontSize = 12.sp,
                                    lineHeight = 16.sp,
                                    fontWeight = FontWeight.Normal,
                                    modifier = Modifier
                                        .align(Alignment.CenterVertically)
                                        .border(1.dp, accent, RoundedCornerShape(4.dp))
                                        .padding(horizontal = 6.dp, vertical = 2.dp),
                                )
                            }
                        } else if (!activeItem.isSeason) {
                            val durationTicks = src?.runTimeTicks ?: activeItem.runTimeTicks
                            val durationText = formatYambyDuration(durationTicks, strings.isThai)
                            if (durationText.isNotEmpty()) {
                                Text(
                                    text = durationText,
                                    color = Color.White.copy(alpha = 0.88f),
                                    fontSize = 14.sp,
                                    lineHeight = 20.sp,
                                    fontWeight = FontWeight.Normal,
                                    modifier = Modifier.align(Alignment.CenterVertically),
                                )
                            }
                        }
                    }

                    // Yamby Genre Pills (C2109.mo247) — primaryContainer 60% + onPrimaryContainer, padding(6, 2)
                    if (activeItem.genres.isNotEmpty()) {
                        Spacer(Modifier.height(8.dp))
                        FlowRow(
                            horizontalArrangement = Arrangement.spacedBy(8.dp),
                            verticalArrangement = Arrangement.spacedBy(4.dp),
                        ) {
                            activeItem.genres.take(6).forEach { g ->
                                Box(
                                    modifier = Modifier
                                        .clip(RoundedCornerShape(6.dp))
                                        .background(Color(0x991F3854))
                                        .bounceClickable { onOpenGenre(g) }
                                        .padding(horizontal = 6.dp, vertical = 2.dp),
                                ) {
                                    Text(
                                        text = g,
                                        color = Color(0xFFD3E3FD),
                                        fontSize = 14.sp,
                                        lineHeight = 20.sp,
                                        fontWeight = FontWeight.Normal,
                                    )
                                }
                            }
                        }
                    }

                    // Interactive Yamby Version / Audio / Subtitle Chips (m5348: outlined video, translucent audio/sub)
                    if (src != null) {
                        Spacer(Modifier.height(10.dp))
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
                            Spacer(Modifier.height(10.dp))
                            val aPri = chosenAudio?.displayTitle?.takeIf { it.isNotBlank() } ?: chosenAudio?.bestTitle.orEmpty()
                            val aSec = chosenAudio?.title?.takeIf { it.isNotBlank() && !it.equals(aPri, ignoreCase = true) }
                            Box {
                                YambySpecChip(
                                    icon = Icons.Rounded.MusicNote,
                                    primary = aPri,
                                    secondary = aSec,
                                    showChevron = true,
                                    containerColor = Color(0x802B3A4A),
                                    borderColor = Color(0x2EFFFFFF),
                                    onClick = { if (audioStreams.size > 1) audioMenuOpen = true },
                                )
                                DropdownMenu(
                                    expanded = audioMenuOpen,
                                    onDismissRequest = { audioMenuOpen = false },
                                    containerColor = VeloxColors.Elevated,
                                ) {
                                    audioStreams.forEachIndexed { idx, st ->
                                        val p = st.displayTitle?.takeIf { it.isNotBlank() } ?: st.bestTitle
                                        val s2 = st.title?.takeIf { it.isNotBlank() && !it.equals(p, ignoreCase = true) }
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
                            Spacer(Modifier.height(10.dp))
                            val sPri = if (chosenSub == null) {
                                strings.subOff
                            } else {
                                chosenSub.displayTitle?.takeIf { it.isNotBlank() } ?: chosenSub.bestTitle
                            }
                            val sSec = if (chosenSub == null) {
                                null
                            } else {
                                chosenSub.title?.takeIf { it.isNotBlank() && !it.equals(sPri, ignoreCase = true) }
                            }
                            Box {
                                YambySpecChip(
                                    painter = painterResource(R.drawable.ic_yamby_subtitles),
                                    primary = sPri,
                                    secondary = sSec,
                                    showChevron = true,
                                    containerColor = Color(0x803F304E),
                                    borderColor = Color.Transparent,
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
                                        val p = st.displayTitle?.takeIf { it.isNotBlank() } ?: st.bestTitle
                                        val s2 = st.title?.takeIf { it.isNotBlank() && !it.equals(p, ignoreCase = true) }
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
                        Spacer(Modifier.height(12.dp))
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
                                            fontSize = 14.sp,
                                            fontWeight = FontWeight.Medium,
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
                                            fontSize = 14.sp,
                                            fontWeight = FontWeight.Medium,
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
                                            fontSize = 14.sp,
                                            fontWeight = FontWeight.Medium,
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

                    // Yamby m5348 lines 2203-2261: Next Up episode title below Play button on Series
                    val hasNextUpHeading = activeItem.isSeries && playableTarget != null
                    if (hasNextUpHeading) {
                        Spacer(Modifier.height(12.dp))
                        val nextHeading = if (playableTarget!!.episodeCode.isNotBlank()) {
                            "${playableTarget.episodeCode} : ${playableTarget.name}"
                        } else playableTarget.name
                        Text(
                            text = nextHeading,
                            color = Color.White.copy(alpha = 0.80f),
                            fontSize = 16.sp,
                            fontWeight = FontWeight.SemiBold,
                            maxLines = 2,
                            overflow = TextOverflow.Ellipsis,
                        )
                    }

                    // Yamby Tagline + Overview (3 lines expandable) + Director (m5348 exact spacing)
                    val tagline = activeItem.tagline?.trim().orEmpty()
                    if (tagline.isNotEmpty()) {
                        Spacer(Modifier.height(if (hasNextUpHeading) 12.dp else 24.dp))
                        Text(
                            text = tagline,
                            color = Color.White,
                            fontSize = 16.sp,
                            fontWeight = FontWeight.Medium,
                            fontStyle = FontStyle.Italic,
                        )
                    }

                    val overview = activeItem.overview?.trim().orEmpty()
                    if (overview.isNotEmpty()) {
                        Spacer(
                            Modifier.height(
                                when {
                                    tagline.isNotEmpty() -> 4.dp
                                    hasNextUpHeading -> 12.dp
                                    else -> 24.dp
                                },
                            ),
                        )
                        Text(
                            text = overview,
                            color = Color.White.copy(alpha = 0.86f),
                            fontSize = 14.sp,
                            lineHeight = 20.sp,
                            maxLines = if (expandOverview) Int.MAX_VALUE else 3,
                            overflow = TextOverflow.Ellipsis,
                            modifier = Modifier.clickable { expandOverview = !expandOverview },
                        )
                    }

                    val director = activeItem.people.firstOrNull { it.type.equals("Director", ignoreCase = true) }
                    if (director != null) {
                        Spacer(Modifier.height(6.dp))
                        Text(
                            text = "${if (strings.isThai) "ผู้กำกับ" else "Director"}: ${director.name}",
                            color = Color.White.copy(alpha = 0.78f),
                            fontSize = 12.sp,
                            fontWeight = FontWeight.Normal,
                            modifier = Modifier.clickable { onOpenPerson(director.id, director.name) },
                        )
                    }
                }

                // Yamby m5344: Series -> Next Up + Seasons; Season -> Vertical Episodes; Episode -> Sibling Episodes
                if (activeItem.isSeries) {
                    if (seriesNextUpList.isNotEmpty()) {
                        val nextUpRowState = rememberLazyListState()
                        Spacer(Modifier.height(18.dp))
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(horizontal = 16.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Text(
                                text = if (strings.isThai) "ดูต่อ" else "Next Up",
                                color = Color.White,
                                fontSize = 16.sp,
                                fontWeight = FontWeight.Medium,
                                modifier = Modifier.weight(1f),
                            )
                            if (seriesNextUpList.size > 1) {
                                YambyEpisodeJumpControls(
                                    listState = nextUpRowState,
                                    total = seriesNextUpList.size,
                                    accent = accent,
                                    isThai = strings.isThai,
                                )
                            }
                        }
                        Spacer(Modifier.height(10.dp))
                        LazyRow(
                            state = nextUpRowState,
                            contentPadding = PaddingValues(horizontal = 16.dp),
                            horizontalArrangement = Arrangement.spacedBy(12.dp),
                        ) {
                            itemsIndexed(seriesNextUpList, key = { _, ep -> "nu_${ep.id}" }) { idx, ep ->
                                YambyEpisodeCard(
                                    ep = ep,
                                    api = api,
                                    accent = accent,
                                    isThai = strings.isThai,
                                    highlightTitle = idx == 0,
                                    showOverview = false,
                                    onClick = { onOpenItem(ep.id) },
                                )
                            }
                        }
                    }

                    if (seasons.isNotEmpty()) {
                        Spacer(Modifier.height(18.dp))
                        Text(
                            text = if (strings.isThai) "ซีซัน" else "Seasons",
                            color = Color.White,
                            fontSize = 16.sp,
                            fontWeight = FontWeight.Medium,
                            modifier = Modifier.padding(horizontal = 16.dp),
                        )
                        Spacer(Modifier.height(8.dp))
                        LazyRow(
                            contentPadding = PaddingValues(horizontal = 16.dp),
                            horizontalArrangement = Arrangement.spacedBy(12.dp),
                        ) {
                            items(seasons, key = { "sea_${it.id}" }) { season ->
                                VeloxPosterCard(
                                    item = season,
                                    api = api,
                                    showRating = settings.showRatingOnPoster,
                                    blurRating = settings.blurRating,
                                    blurRadius = settings.blurRadius,
                                    centerText = true,
                                ) {
                                    onOpenItem(season.id)
                                }
                            }
                        }
                    }
                } else if (activeItem.isSeason && episodes.isNotEmpty()) {
                    Spacer(Modifier.height(18.dp))
                    Text(
                        text = if (strings.isThai) "ตอน" else "Episodes",
                        color = Color.White,
                        fontSize = 16.sp,
                        fontWeight = FontWeight.Medium,
                        modifier = Modifier.padding(horizontal = 16.dp),
                    )
                    Spacer(Modifier.height(10.dp))
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 16.dp),
                        verticalArrangement = Arrangement.spacedBy(12.dp),
                    ) {
                        episodes.forEach { ep ->
                            YambySeasonEpisodeRow(
                                ep = ep,
                                api = api,
                                isThai = strings.isThai,
                                onClick = { onOpenItem(ep.id) },
                            )
                        }
                    }
                } else if (activeItem.isEpisode && episodes.isNotEmpty()) {
                    val siblingRowState = rememberLazyListState()
                    val currentEpIdx = remember(episodes, activeItem.id) {
                        episodes.indexOfFirst { it.id == activeItem.id }.coerceAtLeast(0)
                    }
                    LaunchedEffect(activeItem.id, episodes.size) {
                        if (currentEpIdx > 0) {
                            siblingRowState.scrollToItem(currentEpIdx)
                        }
                    }
                    Spacer(Modifier.height(18.dp))
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 16.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        val seasonNum = activeItem.parentIndexNumber
                        val seasonLabel = when {
                            strings.isThai && seasonNum != null -> "ตอนจากซีซัน $seasonNum"
                            !activeItem.seasonName.isNullOrBlank() ->
                                if (strings.isThai) "ตอนจาก ${activeItem.seasonName}" else "Episodes from ${activeItem.seasonName}"
                            else -> strings.episodes
                        }
                        Text(
                            text = seasonLabel,
                            color = Color.White,
                            fontSize = 16.sp,
                            fontWeight = FontWeight.Medium,
                            modifier = Modifier.weight(1f),
                        )
                        if (episodes.size > 1) {
                            YambyEpisodeJumpControls(
                                listState = siblingRowState,
                                total = episodes.size,
                                accent = accent,
                                isThai = strings.isThai,
                            )
                        }
                    }
                    Spacer(Modifier.height(10.dp))
                    LazyRow(
                        state = siblingRowState,
                        contentPadding = PaddingValues(horizontal = 16.dp),
                        horizontalArrangement = Arrangement.spacedBy(12.dp),
                    ) {
                        items(episodes, key = { it.id }) { ep ->
                            YambyEpisodeCard(
                                ep = ep,
                                api = api,
                                accent = accent,
                                isThai = strings.isThai,
                                highlightTitle = ep.id == activeItem.id,
                                showOverview = true,
                                onClick = { onOpenItem(ep.id) },
                            )
                        }
                    }
                }

                // Cast — Yamby Portrait Rounded-Rect Cards with 3 centered lines
                if (activeItem.people.isNotEmpty()) {
                    Spacer(Modifier.height(18.dp))
                    Text(
                        text = if (strings.isThai) "นักแสดง" else "Cast",
                        color = Color.White,
                        fontSize = 16.sp,
                        fontWeight = FontWeight.Medium,
                        modifier = Modifier.padding(horizontal = 16.dp),
                    )
                    Spacer(Modifier.height(8.dp))
                    LazyRow(
                        contentPadding = PaddingValues(horizontal = 16.dp),
                        horizontalArrangement = Arrangement.spacedBy(12.dp),
                    ) {
                        items(activeItem.people.take(20), key = { "${it.id}_${it.name}" }) { person ->
                            val pUrl = remember(person.id, person.primaryImageTag) {
                                api.buildImageUrl(person.id, "Primary", person.primaryImageTag, 320)
                            }
                            Column(
                                horizontalAlignment = Alignment.CenterHorizontally,
                                modifier = Modifier
                                    .width(100.dp)
                                    .bounceClickable { onOpenPerson(person.id, person.name) },
                            ) {
                                AsyncImage(
                                    model = pUrl,
                                    contentDescription = person.name,
                                    contentScale = ContentScale.Crop,
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .aspectRatio(2f / 3f)
                                        .clip(RoundedCornerShape(10.dp))
                                        .background(VeloxColors.Elevated),
                                )
                                Spacer(Modifier.height(5.dp))
                                Text(
                                    text = person.name,
                                    color = Color.White.copy(alpha = 0.92f),
                                    fontSize = 13.5.sp,
                                    lineHeight = 17.sp,
                                    fontWeight = FontWeight.Normal,
                                    textAlign = TextAlign.Center,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis,
                                    modifier = Modifier.fillMaxWidth(),
                                )
                                if (!person.role.isNullOrBlank()) {
                                    Text(
                                        text = person.role,
                                        color = VeloxColors.Muted,
                                        fontSize = 11.sp,
                                        lineHeight = 14.sp,
                                        fontWeight = FontWeight.Normal,
                                        textAlign = TextAlign.Center,
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis,
                                        modifier = Modifier.fillMaxWidth(),
                                    )
                                }
                                if (!person.type.isNullOrBlank()) {
                                    Text(
                                        text = person.type,
                                        color = VeloxColors.Muted.copy(alpha = 0.72f),
                                        fontSize = 10.5.sp,
                                        lineHeight = 13.5.sp,
                                        fontWeight = FontWeight.Normal,
                                        textAlign = TextAlign.Center,
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis,
                                        modifier = Modifier.fillMaxWidth(),
                                    )
                                }
                            }
                        }
                    }
                }

                // 1. Chapters — Yamby 16:9 Scene Cards with Clapper Placeholder + Centered Name & Time Below
                if (activeItem.chapters.isNotEmpty() && playableTarget != null) {
                    Spacer(Modifier.height(18.dp))
                    Text(
                        text = if (strings.isThai) "บท" else "Chapters",
                        color = Color.White,
                        fontSize = 16.sp,
                        fontWeight = FontWeight.Medium,
                        modifier = Modifier.padding(horizontal = 16.dp),
                    )
                    Spacer(Modifier.height(8.dp))
                    LazyRow(
                        contentPadding = PaddingValues(horizontal = 16.dp),
                        horizontalArrangement = Arrangement.spacedBy(12.dp),
                    ) {
                        itemsIndexed(activeItem.chapters, key = { idx, ch -> "ch_${idx}_${ch.startPositionTicks}" }) { idx, ch ->
                            val chUrl = remember(activeItem.id, idx, ch.imageTag) {
                                if (!ch.imageTag.isNullOrBlank()) {
                                    api.buildIndexedImageUrl(activeItem.id, "Chapter", idx, ch.imageTag, 460)
                                } else null
                            }
                            Column(
                                horizontalAlignment = Alignment.CenterHorizontally,
                                modifier = Modifier
                                    .width(190.dp)
                                    .bounceClickable {
                                        onPlay(
                                            playableTarget,
                                            playableTarget.mediaSources.firstOrNull()?.id,
                                            settings.defaultEngine,
                                            ch.startMs,
                                            chosenAudio?.language,
                                            if (selectedSubIdx == -1) "off" else chosenSub?.language,
                                        )
                                    },
                            ) {
                                Box(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .aspectRatio(16f / 9f)
                                        .clip(RoundedCornerShape(8.dp))
                                        .background(Color(0xFF24262B)),
                                    contentAlignment = Alignment.Center,
                                ) {
                                    Icon(
                                        imageVector = Icons.Rounded.Movie,
                                        contentDescription = null,
                                        tint = Color.White.copy(alpha = 0.72f),
                                        modifier = Modifier.size(28.dp),
                                    )
                                    if (chUrl != null) {
                                        AsyncImage(
                                            model = chUrl,
                                            contentDescription = ch.name,
                                            contentScale = ContentScale.Crop,
                                            modifier = Modifier.fillMaxSize(),
                                        )
                                    }
                                }
                                Spacer(Modifier.height(6.dp))
                                Text(
                                    text = ch.name.ifBlank { "Chapter ${idx + 1}" },
                                    color = Color.White,
                                    fontSize = 13.sp,
                                    fontWeight = FontWeight.Normal,
                                    textAlign = TextAlign.Center,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis,
                                    modifier = Modifier.fillMaxWidth(),
                                )
                                Text(
                                    text = formatChapterTime(ch.startMs),
                                    color = VeloxColors.Muted,
                                    fontSize = 11.5.sp,
                                    textAlign = TextAlign.Center,
                                    maxLines = 1,
                                    modifier = Modifier.fillMaxWidth(),
                                )
                            }
                        }
                    }
                }

                // 2. Fanart / Backdrops (Yamby d2.C1428: height 150dp, aspectRatio 1.77f, 10dp radius)
                if (activeItem.backdropImageTags.isNotEmpty() && settings.showFanart) {
                    Spacer(Modifier.height(18.dp))
                    Text(
                        text = if (strings.isThai) "แฟนอาร์ต" else "Fanart",
                        color = Color.White,
                        fontSize = 16.sp,
                        fontWeight = FontWeight.Medium,
                        modifier = Modifier.padding(horizontal = 16.dp),
                    )
                    Spacer(Modifier.height(8.dp))
                    LazyRow(
                        contentPadding = PaddingValues(horizontal = 16.dp),
                        horizontalArrangement = Arrangement.spacedBy(12.dp),
                    ) {
                        itemsIndexed(activeItem.backdropImageTags, key = { idx, tag -> "bg_${idx}_$tag" }) { idx, tag ->
                            val bgUrl = remember(activeItem.id, idx, tag) {
                                api.buildIndexedImageUrl(activeItem.id, "Backdrop", idx, tag, 720)
                            }
                            AsyncImage(
                                model = bgUrl,
                                contentDescription = null,
                                contentScale = ContentScale.Crop,
                                modifier = Modifier
                                    .height(150.dp)
                                    .aspectRatio(1.77f)
                                    .clip(RoundedCornerShape(10.dp))
                                    .background(VeloxColors.Elevated),
                            )
                        }
                    }
                }

                // 3. Included In Collections (BoxSets)
                if (collections.isNotEmpty()) {
                    Spacer(Modifier.height(18.dp))
                    Text(
                        text = if (strings.isThai) "รวมอยู่ในคอลเลกชัน" else "Included In",
                        color = Color.White,
                        fontSize = 16.sp,
                        fontWeight = FontWeight.Medium,
                        modifier = Modifier.padding(horizontal = 16.dp),
                    )
                    Spacer(Modifier.height(8.dp))
                    LazyRow(
                        contentPadding = PaddingValues(horizontal = 16.dp),
                        horizontalArrangement = Arrangement.spacedBy(12.dp),
                    ) {
                        items(collections, key = { "col_${it.id}" }) { col ->
                            VeloxPosterCard(
                                item = col,
                                api = api,
                                showRating = settings.showRatingOnPoster,
                                blurRating = settings.blurRating,
                                blurRadius = settings.blurRadius,
                                centerText = true,
                            ) {
                                onOpenItem(col.id)
                            }
                        }
                    }
                }

                // 4. Studios — Yamby C2109.m5390 clickable underlined comma-separated text links (14.5sp)
                if (activeItem.studios.isNotEmpty()) {
                    Spacer(Modifier.height(18.dp))
                    Text(
                        text = if (strings.isThai) "สตูดิโอ" else "Studios",
                        color = Color.White,
                        fontSize = 16.sp,
                        fontWeight = FontWeight.Medium,
                        modifier = Modifier.padding(horizontal = 16.dp),
                    )
                    Spacer(Modifier.height(8.dp))
                    FlowRow(
                        modifier = Modifier.padding(horizontal = 16.dp),
                        horizontalArrangement = Arrangement.spacedBy(2.dp),
                        verticalArrangement = Arrangement.spacedBy(4.dp),
                    ) {
                        val studios = activeItem.studios.take(12)
                        studios.forEachIndexed { idx, studio ->
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                Text(
                                    text = studio,
                                    color = Color.White.copy(alpha = 0.80f),
                                    fontSize = 14.5.sp,
                                    textDecoration = TextDecoration.Underline,
                                    modifier = Modifier
                                        .clip(RoundedCornerShape(4.dp))
                                        .clickable { onOpenStudio(studio) }
                                        .padding(horizontal = 2.dp, vertical = 2.dp),
                                )
                                if (idx < studios.lastIndex) {
                                    Text(
                                        text = ",",
                                        color = Color.White.copy(alpha = 0.80f),
                                        fontSize = 14.5.sp,
                                        modifier = Modifier.padding(end = 4.dp),
                                    )
                                }
                            }
                        }
                    }
                }

                // 5. Tags
                if (activeItem.tags.isNotEmpty()) {
                    Spacer(Modifier.height(18.dp))
                    Text(
                        text = if (strings.isThai) "แท็ก" else "Tags",
                        color = Color.White,
                        fontSize = 16.sp,
                        fontWeight = FontWeight.Medium,
                        modifier = Modifier.padding(horizontal = 16.dp),
                    )
                    Spacer(Modifier.height(8.dp))
                    FlowRow(
                        modifier = Modifier.padding(horizontal = 16.dp),
                        horizontalArrangement = Arrangement.spacedBy(8.dp),
                        verticalArrangement = Arrangement.spacedBy(8.dp),
                    ) {
                        activeItem.tags.take(16).forEach { tag ->
                            Box(
                                modifier = Modifier
                                    .clip(RoundedCornerShape(8.dp))
                                    .background(Color(0x661C222D))
                                    .border(0.8.dp, Color(0x28FFFFFF), RoundedCornerShape(8.dp))
                                    .padding(horizontal = 10.dp, vertical = 5.dp),
                            ) {
                                Text(tag, color = Color.White.copy(alpha = 0.85f), fontSize = 12.sp)
                            }
                        }
                    }
                }

                // 6. Links — Yamby horizontal outlined pills with left chain-link icon
                val extLinks = remember(activeItem.externalUrls, activeItem.providerIds, activeItem.type) {
                    if (activeItem.externalUrls.isNotEmpty()) {
                        activeItem.externalUrls.map { it.name to it.url }
                    } else {
                        buildList {
                            activeItem.providerIds.entries.firstOrNull { it.key.equals("imdb", true) }?.value?.takeIf { it.isNotBlank() }?.let {
                                add("IMDb" to "https://www.imdb.com/title/$it")
                            }
                            activeItem.providerIds.entries.firstOrNull { it.key.equals("tmdb", true) }?.value?.takeIf { it.isNotBlank() }?.let {
                                val kind = if (activeItem.isSeries || activeItem.isEpisode) "tv" else "movie"
                                add("TheMovieDb" to "https://www.themoviedb.org/$kind/$it")
                            }
                        }
                    }
                }
                if (extLinks.isNotEmpty()) {
                    Spacer(Modifier.height(18.dp))
                    Text(
                        text = if (strings.isThai) "ลิงก์" else "Links",
                        color = Color.White,
                        fontSize = 16.sp,
                        fontWeight = FontWeight.Medium,
                        modifier = Modifier.padding(horizontal = 16.dp),
                    )
                    Spacer(Modifier.height(8.dp))
                    LazyRow(
                        contentPadding = PaddingValues(horizontal = 16.dp),
                        horizontalArrangement = Arrangement.spacedBy(12.dp),
                    ) {
                        items(extLinks, key = { "${it.first}_${it.second}" }) { (label, url) ->
                            Row(
                                modifier = Modifier
                                    .height(32.dp)
                                    .clip(RoundedCornerShape(8.dp))
                                    .border(1.dp, Color(0xFF44474F), RoundedCornerShape(8.dp))
                                    .bounceClickable {
                                        runCatching { context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url))) }
                                    }
                                    .padding(horizontal = 12.dp),
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Icon(
                                    painter = painterResource(R.drawable.ic_yamby_link),
                                    contentDescription = null,
                                    tint = accent,
                                    modifier = Modifier.size(18.dp),
                                )
                                Spacer(Modifier.width(8.dp))
                                Text(label, color = Color.White.copy(alpha = 0.92f), fontSize = 13.5.sp, fontWeight = FontWeight.Medium)
                            }
                        }
                    }
                }

                // 7. Recommended / Similar (Yamby "แนะนำ")
                if (similar.isNotEmpty()) {
                    Spacer(Modifier.height(18.dp))
                    Text(
                        text = if (strings.isThai) "แนะนำ" else "Recommended",
                        color = Color.White,
                        fontSize = 16.sp,
                        fontWeight = FontWeight.Medium,
                        modifier = Modifier.padding(horizontal = 16.dp),
                    )
                    Spacer(Modifier.height(8.dp))
                    LazyRow(
                        contentPadding = PaddingValues(horizontal = 16.dp),
                        horizontalArrangement = Arrangement.spacedBy(12.dp),
                    ) {
                        items(similar, key = { it.id }) { sim ->
                            VeloxPosterCard(
                                item = sim,
                                api = api,
                                showRating = settings.showRatingOnPoster,
                                blurRating = settings.blurRating,
                                blurRadius = settings.blurRadius,
                                centerText = true,
                            ) {
                                onOpenItem(sim.id)
                            }
                        }
                    }
                }

                // 8. Media Info — Exact Yamby m5383 layout: only when item itself owns MediaSources
                if (ownMediaSources.isNotEmpty()) {
                    Spacer(Modifier.height(18.dp))
                    Text(
                        text = if (strings.isThai) "ข้อมูลสื่อ" else "Media Info",
                        color = Color.White,
                        fontSize = 16.sp,
                        fontWeight = FontWeight.Medium,
                        modifier = Modifier.padding(horizontal = 16.dp),
                    )
                    Spacer(Modifier.height(8.dp))
                    ownMediaSources.forEach { ms ->
                        YambyMediaInfoBlock(
                            source = ms,
                            dateCreated = activeItem.dateCreated,
                            isThai = strings.isThai,
                        )
                        Spacer(Modifier.height(12.dp))
                    }
                }
            }
        }

        // Layer 3: Pinned Floating Top Bar (Yamby m5352: 16dp horizontal, compact 40dp right icons)
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .background(VeloxColors.Background.copy(alpha = barAlpha))
                .statusBarsPadding()
                .height(56.dp)
                .padding(horizontal = 12.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            IconButton(onClick = onBack, modifier = Modifier.size(40.dp)) {
                Icon(Icons.AutoMirrored.Rounded.ArrowBack, contentDescription = null, tint = Color.White)
            }
            Spacer(Modifier.width(16.dp))
            Text(
                text = item?.name.orEmpty(),
                color = Color.White.copy(alpha = barAlpha),
                fontSize = 16.sp,
                fontWeight = FontWeight.Medium,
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
                modifier = Modifier.size(40.dp),
            ) {
                Icon(
                    painter = painterResource(if (isPlayed) R.drawable.ic_yamby_done else R.drawable.ic_yamby_undone),
                    contentDescription = null,
                    tint = if (isPlayed) accent else Color.White,
                    modifier = Modifier.size(24.dp),
                )
            }
            IconButton(
                onClick = {
                    val next = !isFav
                    isFav = next
                    scope.launch { runCatching { api.setFavorite(itemId, next) } }
                },
                modifier = Modifier.size(40.dp),
            ) {
                if (isFav) {
                    Icon(
                        imageVector = Icons.Rounded.Favorite,
                        contentDescription = null,
                        tint = Color(0xFFFF5A7A),
                        modifier = Modifier.size(24.dp),
                    )
                } else {
                    Icon(
                        painter = painterResource(R.drawable.ic_yamby_heart_plus),
                        contentDescription = null,
                        tint = Color.White,
                        modifier = Modifier.size(24.dp),
                    )
                }
            }
            Box {
                IconButton(onClick = { moreMenuOpen = true }, modifier = Modifier.size(40.dp)) {
                    Icon(
                        imageVector = Icons.Rounded.MoreVert,
                        contentDescription = null,
                        tint = Color.White,
                        modifier = Modifier.size(24.dp),
                    )
                }
                DropdownMenu(
                    expanded = moreMenuOpen,
                    onDismissRequest = { moreMenuOpen = false },
                    containerColor = VeloxColors.Elevated,
                ) {
                    DropdownMenuItem(
                        text = { Text(if (strings.isThai) "รีเฟรชข้อมูล" else "Refresh", color = Color.White) },
                        onClick = {
                            moreMenuOpen = false
                            refreshNonce++
                        },
                    )
                    DropdownMenuItem(
                        text = {
                            Text(
                                if (isPlayed) {
                                    if (strings.isThai) "ทำเครื่องหมายว่ายังไม่ดู" else "Mark as unplayed"
                                } else {
                                    if (strings.isThai) "ทำเครื่องหมายว่าดูแล้ว" else "Mark as played"
                                },
                                color = Color.White,
                            )
                        },
                        onClick = {
                            moreMenuOpen = false
                            val next = !isPlayed
                            isPlayed = next
                            scope.launch { runCatching { api.setPlayed(itemId, next) } }
                        },
                    )
                    DropdownMenuItem(
                        text = {
                            Text(
                                if (isFav) {
                                    if (strings.isThai) "นำออกจากรายการถูกใจ" else "Remove from favorites"
                                } else {
                                    if (strings.isThai) "เพิ่มในรายการถูกใจ" else "Add to favorites"
                                },
                                color = Color.White,
                            )
                        },
                        onClick = {
                            moreMenuOpen = false
                            val next = !isFav
                            isFav = next
                            scope.launch { runCatching { api.setFavorite(itemId, next) } }
                        },
                    )
                }
            }
        }
    }
}

internal fun formatYambyDuration(ticks: Long?, isThai: Boolean): String {
    if (ticks == null || ticks <= 0L) return ""
    val ms = ticks / 10_000L
    if (ms <= 0L) return ""
    val totalSec = ms / 1000L
    val totalMin = totalSec / 60L
    val hours = totalMin / 60L
    val mins = totalMin % 60L
    val secs = totalSec % 60L
    return if (hours > 0L) {
        if (isThai) "${hours}ชม. ${mins}น." else "${hours}h ${mins}m"
    } else {
        if (isThai) "${mins}น. ${secs}วิ." else "${mins}m ${secs}s"
    }
}

internal fun formatEmbyDateOnly(iso: String?, zoneId: ZoneId = ZoneId.systemDefault()): String? {
    if (iso.isNullOrBlank()) return null
    val clean = iso.trim()
    val formatter = DateTimeFormatter.ofPattern("yyyy/MM/dd", Locale.US)
    val zoned = runCatching { Instant.parse(clean).atZone(zoneId) }.getOrNull()
        ?: runCatching { OffsetDateTime.parse(clean).atZoneSameInstant(zoneId) }.getOrNull()
    if (zoned != null) {
        return if (zoned.year > 1800) zoned.format(formatter) else null
    }
    val year = clean.take(4).toIntOrNull() ?: return null
    if (year <= 1800 || clean.length < 10) return null
    return clean.substring(0, 10).replace("-", "/")
}

internal fun formatSeriesYearRange(
    year: Int?,
    status: String?,
    endDate: String?,
    isThai: Boolean,
    zoneId: ZoneId = ZoneId.systemDefault(),
): String? {
    if (year == null) return null
    if (status.equals("Continuing", ignoreCase = true)) {
        return "$year - ${if (isThai) "ปัจจุบัน" else "Present"}"
    }
    val endYear = endDate?.let { raw ->
        val clean = raw.trim()
        runCatching { Instant.parse(clean).atZone(zoneId).year }.getOrNull()
            ?: runCatching { OffsetDateTime.parse(clean).atZoneSameInstant(zoneId).year }.getOrNull()
            ?: clean.take(4).toIntOrNull()
    }
    return if (endYear != null && endYear > year) "$year - $endYear" else "$year"
}

@Composable
private fun YambyEpisodeCard(
    ep: MediaItem,
    api: MediaServerApi,
    accent: Color,
    isThai: Boolean,
    highlightTitle: Boolean,
    showOverview: Boolean,
    onClick: () -> Unit,
) {
    val epImg = remember(ep.id, ep.primaryImageTag) {
        api.buildImageUrl(ep.id, "Primary", ep.primaryImageTag, 460)
    }
    Column(
        horizontalAlignment = Alignment.CenterHorizontally,
        modifier = Modifier
            .width(190.dp)
            .bounceClickable(onClick = onClick),
    ) {
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .aspectRatio(16f / 9f)
                .clip(RoundedCornerShape(10.dp))
                .background(VeloxColors.Elevated),
        ) {
            AsyncImage(
                model = epImg,
                contentDescription = ep.name,
                contentScale = ContentScale.Crop,
                modifier = Modifier.fillMaxSize(),
            )
            val badgeTicks = if (ep.remainingSeconds > 0L) ep.remainingSeconds * 10_000_000L else ep.runTimeTicks
            val badgeText = formatYambyDuration(badgeTicks, isThai)
            if (badgeText.isNotEmpty()) {
                Box(
                    modifier = Modifier
                        .align(Alignment.BottomStart)
                        .padding(start = 7.dp, bottom = if (ep.progressFraction > 0f) 11.dp else 7.dp)
                        .clip(RoundedCornerShape(4.dp))
                        .background(Color(0xFF1F3854))
                        .padding(horizontal = 6.dp, vertical = 2.dp),
                ) {
                    Text(
                        text = badgeText,
                        color = Color(0xFFD3E3FD),
                        fontSize = 11.sp,
                        lineHeight = 14.sp,
                        fontWeight = FontWeight.Normal,
                    )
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
        val epTitle = if (ep.episodeCode.isNotBlank()) "${ep.episodeCode} : ${ep.name}" else ep.name
        Text(
            text = epTitle,
            color = if (highlightTitle) accent else VeloxColors.Foreground,
            fontSize = 12.5.sp,
            fontWeight = FontWeight.Medium,
            textAlign = TextAlign.Center,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
            modifier = Modifier.fillMaxWidth(),
        )
        if (showOverview) {
            val ov = ep.overview?.trim().orEmpty()
            if (ov.isNotEmpty()) {
                Spacer(Modifier.height(2.dp))
                Text(
                    text = ov,
                    color = Color.White.copy(alpha = 0.70f),
                    fontSize = 11.5.sp,
                    lineHeight = 15.sp,
                    maxLines = 2,
                    overflow = TextOverflow.Ellipsis,
                    modifier = Modifier.fillMaxWidth(),
                )
            }
        }
    }
}

@Composable
private fun YambySeasonEpisodeRow(
    ep: MediaItem,
    api: MediaServerApi,
    isThai: Boolean,
    onClick: () -> Unit,
) {
    val epImg = remember(ep.id, ep.primaryImageTag) {
        api.buildImageUrl(ep.id, "Primary", ep.primaryImageTag, 460)
    }
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(10.dp))
            .bounceClickable(scaleDown = 0.98f, onClick = onClick),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Box(
            modifier = Modifier
                .width(160.dp)
                .aspectRatio(16f / 9f)
                .clip(RoundedCornerShape(10.dp))
                .background(VeloxColors.Elevated),
        ) {
            AsyncImage(
                model = epImg,
                contentDescription = ep.name,
                contentScale = ContentScale.Crop,
                modifier = Modifier.fillMaxSize(),
            )
            val badgeTicks = if (ep.remainingSeconds > 0L) ep.remainingSeconds * 10_000_000L else ep.runTimeTicks
            val badgeText = formatYambyDuration(badgeTicks, isThai)
            if (badgeText.isNotEmpty()) {
                Box(
                    modifier = Modifier
                        .align(Alignment.BottomStart)
                        .padding(start = 6.dp, bottom = if (ep.progressFraction > 0f) 10.dp else 6.dp)
                        .clip(RoundedCornerShape(4.dp))
                        .background(Color(0xFF1F3854))
                        .padding(horizontal = 6.dp, vertical = 2.dp),
                ) {
                    Text(
                        text = badgeText,
                        color = Color(0xFFD3E3FD),
                        fontSize = 11.sp,
                        lineHeight = 14.sp,
                        fontWeight = FontWeight.Normal,
                    )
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
        Spacer(Modifier.width(12.dp))
        Column(modifier = Modifier.weight(1f)) {
            val epTitle = if (ep.episodeCode.isNotBlank()) "${ep.episodeCode} : ${ep.name}" else ep.name
            Text(
                text = epTitle,
                color = Color.White,
                fontSize = 14.sp,
                lineHeight = 19.sp,
                fontWeight = FontWeight.Medium,
                maxLines = 2,
                overflow = TextOverflow.Ellipsis,
            )
            val ov = ep.overview?.trim().orEmpty()
            if (ov.isNotEmpty()) {
                Spacer(Modifier.height(4.dp))
                Text(
                    text = ov,
                    color = Color.White.copy(alpha = 0.70f),
                    fontSize = 12.sp,
                    lineHeight = 16.sp,
                    maxLines = 2,
                    overflow = TextOverflow.Ellipsis,
                )
            }
        }
    }
}

@Composable
private fun YambyEpisodeJumpControls(
    listState: LazyListState,
    total: Int,
    accent: Color,
    isThai: Boolean,
) {
    val scope = rememberCoroutineScope()
    var menuOpen by remember { mutableStateOf(false) }
    var sliderIdx by remember(total) { mutableIntStateOf(0) }

    Box {
        Row(
            modifier = Modifier
                .clip(RoundedCornerShape(40.dp))
                .border(1.dp, accent, RoundedCornerShape(40.dp))
                .padding(horizontal = 4.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Box(
                modifier = Modifier
                    .size(24.dp)
                    .clip(RoundedCornerShape(12.dp))
                    .clickable {
                        val target = (listState.firstVisibleItemIndex - 1).coerceAtLeast(0)
                        scope.launch { listState.animateScrollToItem(target) }
                    },
                contentAlignment = Alignment.Center,
            ) {
                Icon(
                    imageVector = Icons.Rounded.ChevronLeft,
                    contentDescription = null,
                    tint = accent,
                    modifier = Modifier.size(18.dp),
                )
            }
            Box(
                modifier = Modifier
                    .width(30.dp)
                    .height(30.dp)
                    .clickable {
                        sliderIdx = listState.firstVisibleItemIndex.coerceIn(0, (total - 1).coerceAtLeast(0))
                        menuOpen = true
                    },
                contentAlignment = Alignment.Center,
            ) {
                Text(
                    text = "#",
                    color = accent,
                    fontSize = 13.sp,
                    fontWeight = FontWeight.Medium,
                )
            }
            Box(
                modifier = Modifier
                    .size(24.dp)
                    .clip(RoundedCornerShape(12.dp))
                    .clickable {
                        val target = (listState.firstVisibleItemIndex + 1).coerceAtMost((total - 1).coerceAtLeast(0))
                        scope.launch { listState.animateScrollToItem(target) }
                    },
                contentAlignment = Alignment.Center,
            ) {
                Icon(
                    imageVector = Icons.Rounded.ChevronRight,
                    contentDescription = null,
                    tint = accent,
                    modifier = Modifier.size(18.dp),
                )
            }
        }
        DropdownMenu(
            expanded = menuOpen,
            onDismissRequest = { menuOpen = false },
            containerColor = VeloxColors.Elevated,
        ) {
            Column(modifier = Modifier.padding(horizontal = 12.dp, vertical = 8.dp)) {
                Text(
                    text = if (isThai) "ข้ามไปที่ ${sliderIdx + 1} / $total" else "Jump to ${sliderIdx + 1} / $total",
                    color = Color.White,
                    fontSize = 12.sp,
                    fontWeight = FontWeight.Medium,
                )
                Slider(
                    value = sliderIdx.toFloat(),
                    onValueChange = { raw ->
                        val target = raw.roundToInt().coerceIn(0, (total - 1).coerceAtLeast(0))
                        sliderIdx = target
                        scope.launch { listState.scrollToItem(target) }
                    },
                    valueRange = 0f..(total - 1).coerceAtLeast(1).toFloat(),
                    colors = SliderDefaults.colors(
                        thumbColor = accent,
                        activeTrackColor = accent,
                    ),
                    modifier = Modifier.width(270.dp),
                )
            }
        }
    }
}

private fun formatChapterTime(ms: Long): String {
    val totalSec = (ms / 1000L).coerceAtLeast(0L)
    val h = totalSec / 3600L
    val m = (totalSec % 3600L) / 60L
    val s = totalSec % 60L
    return if (h > 0L) String.format(Locale.US, "%d:%02d:%02d", h, m, s)
    else String.format(Locale.US, "%02d:%02d", m, s)
}

internal fun formatEmbyDateTime(iso: String?, zoneId: ZoneId = ZoneId.systemDefault()): String? {
    if (iso.isNullOrBlank()) return null
    val clean = iso.trim()
    val formatter = DateTimeFormatter.ofPattern("yyyy/MM/dd HH:mm", Locale.US)
    val zoned = runCatching { Instant.parse(clean).atZone(zoneId) }.getOrNull()
        ?: runCatching { OffsetDateTime.parse(clean).atZoneSameInstant(zoneId) }.getOrNull()
    if (zoned != null) return zoned.format(formatter)
    return runCatching {
        val datePart = clean.substring(0, 10).replace("-", "/")
        val timePart = if (clean.length >= 16) clean.substring(11, 16) else ""
        if (timePart.isNotEmpty()) "$datePart $timePart" else datePart
    }.getOrNull()
}

internal fun formatStreamBitrate(bps: Long?): String? {
    if (bps == null || bps <= 0L) return null
    val kbps = bps / 1024.0
    val mbps = kbps / 1024.0
    return if (mbps > 1.0) String.format(Locale.US, "%.2f Mbps", mbps)
    else "${kbps.toInt()} kbps"
}

@Composable
private fun YambyMediaInfoBlock(
    source: MediaSource,
    dateCreated: String?,
    isThai: Boolean,
) {
    Column(modifier = Modifier.fillMaxWidth()) {
        val headerName = source.name.ifBlank { source.path?.substringAfterLast('/')?.substringAfterLast('\\').orEmpty() }
        val metaLine = buildList {
            source.container?.uppercase()?.takeIf { it.isNotBlank() }?.let { add(it) }
            source.size?.takeIf { it > 0L }?.let {
                add("${String.format(Locale.US, "%.2f", it / 1_073_741_824.0)} GB")
            }
            formatEmbyDateTime(dateCreated)?.let { dt ->
                add("${if (isThai) "เพิ่มแล้ว" else "Added"}: $dt")
            }
        }.joinToString("   ")
        val combinedHeader = listOf(headerName, metaLine).filter { it.isNotBlank() }.joinToString("\n")
        if (combinedHeader.isNotBlank()) {
            Text(
                text = combinedHeader,
                color = Color.White.copy(alpha = 0.90f),
                fontSize = 14.sp,
                fontWeight = FontWeight.Medium,
                lineHeight = 20.sp,
                modifier = Modifier.padding(horizontal = 16.dp),
            )
        }
        if (source.mediaStreams.isNotEmpty()) {
            Spacer(Modifier.height(8.dp))
            LazyRow(
                contentPadding = PaddingValues(horizontal = 16.dp),
                horizontalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                itemsIndexed(source.mediaStreams, key = { idx, st -> "ms_${source.id}_${idx}_${st.index}" }) { _, st ->
                    YambyStreamInfoCard(stream = st, isThai = isThai)
                }
            }
        }
    }
}

@Composable
private fun YambyStreamInfoCard(
    stream: MediaStream,
    isThai: Boolean,
) {
    val lines = buildList {
        add("${if (isThai) "ประเภท" else "Type"}: ${stream.type}")
        add("${if (isThai) "ดัชนี" else "Index"}: ${stream.index}")
        stream.displayTitle?.takeIf { it.isNotBlank() }?.let {
            add("${if (isThai) "ชื่อที่แสดง" else "DisplayTitle"}: $it")
        }
        stream.title?.takeIf { it.isNotBlank() }?.let {
            add("${if (isThai) "ชื่อเรื่อง" else "Title"}: $it")
        }
        stream.language?.takeIf { it.isNotBlank() }?.let {
            add("${if (isThai) "ภาษา" else "Language"}: $it")
        }
        stream.displayLanguage?.takeIf { it.isNotBlank() }?.let {
            add("${if (isThai) "ภาษาที่แสดง" else "DisplayLanguage"}: $it")
        }
        stream.codec?.takeIf { it.isNotBlank() }?.let {
            add("${if (isThai) "ตัวแปลงสัญญาณ" else "Codec"}: $it")
        }
        if ((stream.width ?: 0) > 0 && (stream.height ?: 0) > 0) {
            add("${if (isThai) "ความละเอียด" else "Resolution"}: ${stream.width}x${stream.height}")
        }
        stream.averageFrameRate?.takeIf { it > 0f }?.let {
            add("${if (isThai) "อัตราเฟรมเฉลี่ย" else "FrameRate"}: $it")
        }
        stream.videoRange?.takeIf { it.isNotBlank() }?.let {
            add("${if (isThai) "ช่วงวิดีโอ" else "VideoRange"}: $it")
        }
        stream.profile?.takeIf { it.isNotBlank() }?.let {
            add("${if (isThai) "โปรไฟล์" else "Profile"}: $it")
        }
        formatStreamBitrate(stream.bitRate)?.let {
            add("${if (isThai) "บิตเรต" else "Bitrate"}: $it")
        }
        stream.bitDepth?.takeIf { it > 0 }?.let {
            add("${if (isThai) "ความลึกของบิต" else "BitDepth"}: $it")
        }
        stream.colorSpace?.takeIf { it.isNotBlank() }?.let {
            add("${if (isThai) "ปริภูมิสี" else "ColorSpace"}: $it")
        }
        stream.pixelFormat?.takeIf { it.isNotBlank() }?.let {
            add("${if (isThai) "รูปแบบพิกเซล" else "PixelFormat"}: $it")
        }
        if (!stream.type.equals("Video", ignoreCase = true)) {
            add("${if (isThai) "เป็นค่าเริ่มต้น" else "Default"}: ${stream.isDefault}")
            add("${if (isThai) "ถูกบังคับ" else "Forced"}: ${stream.isForced}")
            add("${if (isThai) "เป็นภายนอก" else "External"}: ${stream.isExternal}")
        }
    }
    Column(
        modifier = Modifier
            .width(180.dp)
            .height(300.dp)
            .clip(RoundedCornerShape(16.dp))
            .background(Color(0xFF1B1E24))
            .padding(12.dp),
    ) {
        val streamIconRes = when {
            stream.type.equals("Video", ignoreCase = true) -> R.drawable.ic_yamby_video_stream
            stream.type.equals("Audio", ignoreCase = true) -> R.drawable.ic_yamby_audio_stream
            else -> R.drawable.ic_yamby_subtitle_stream
        }
        Icon(
            painter = painterResource(streamIconRes),
            contentDescription = null,
            tint = Color.White.copy(alpha = 0.88f),
            modifier = Modifier.size(24.dp),
        )
        Spacer(Modifier.height(4.dp))
        Text(
            text = lines.joinToString("\n"),
            color = Color.White.copy(alpha = 0.72f),
            fontSize = 12.sp,
            fontWeight = FontWeight.Normal,
            lineHeight = 16.sp,
        )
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
    icon: ImageVector? = null,
    painter: Painter? = null,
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
            .then(
                if (borderColor != Color.Transparent) {
                    Modifier.border(0.8.dp, borderColor, RoundedCornerShape(8.dp))
                } else Modifier,
            )
            .bounceClickable(scaleDown = 0.96f, onClick = onClick)
            .padding(horizontal = 12.dp, vertical = if (hasSecondary) 4.dp else 0.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        if (painter != null) {
            Icon(
                painter = painter,
                contentDescription = null,
                tint = Color.White.copy(alpha = 0.90f),
                modifier = Modifier.size(16.dp),
            )
        } else if (icon != null) {
            Icon(
                imageVector = icon,
                contentDescription = null,
                tint = Color.White.copy(alpha = 0.90f),
                modifier = Modifier.size(16.dp),
            )
        }
        Spacer(Modifier.width(9.dp))
        Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(
                text = primary,
                color = Color.White.copy(alpha = 0.94f),
                style = TextStyle(
                    fontSize = 13.5.sp,
                    lineHeight = 16.sp,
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
