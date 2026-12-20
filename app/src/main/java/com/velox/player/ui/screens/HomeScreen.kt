package com.velox.player.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.AccountCircle
import androidx.compose.material.icons.outlined.Settings
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.Star
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil3.compose.AsyncImage
import com.velox.player.data.api.MediaServerApi
import com.velox.player.data.model.AppSettings
import com.velox.player.data.model.MediaItem
import com.velox.player.ui.components.VeloxContinueCard
import com.velox.player.ui.components.VeloxExpressiveLoader
import com.velox.player.ui.components.VeloxPosterCard
import com.velox.player.ui.components.bounceClickable
import com.velox.player.ui.i18n.VeloxStrings
import com.velox.player.ui.theme.VeloxColors
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.delay
import java.util.Locale

@Composable
fun HomeScreen(
    api: MediaServerApi,
    settings: AppSettings,
    strings: VeloxStrings,
    onOpenServers: () -> Unit,
    onOpenSettings: () -> Unit,
    onOpenLibrary: (viewId: String, title: String) -> Unit,
    onOpenItem: (itemId: String) -> Unit,
) {
    var loading by remember(api.server.id) { mutableStateOf(true) }
    var resumeItems by remember(api.server.id) { mutableStateOf<List<MediaItem>>(emptyList()) }
    var views by remember(api.server.id) { mutableStateOf<List<MediaItem>>(emptyList()) }
    var latest by remember(api.server.id) { mutableStateOf<List<MediaItem>>(emptyList()) }
    var libraryRows by remember(api.server.id) { mutableStateOf<List<Pair<MediaItem, List<MediaItem>>>>(emptyList()) }
    var topMovies by remember(api.server.id) { mutableStateOf<List<MediaItem>>(emptyList()) }
    var topSeries by remember(api.server.id) { mutableStateOf<List<MediaItem>>(emptyList()) }

    LaunchedEffect(api.server.id) {
        loading = true
        runCatching {
            coroutineScope {
                val r = async { runCatching { api.getResumeItems() }.getOrDefault(emptyList()) }
                val v = async { runCatching { api.getViews() }.getOrDefault(emptyList()) }
                val l = async { runCatching { api.getLatestItems() }.getOrDefault(emptyList()) }
                val tm = async { runCatching { api.getTopRated("Movie", 10) }.getOrDefault(emptyList()) }
                val ts = async { runCatching { api.getTopRated("Series", 10) }.getOrDefault(emptyList()) }
                val fetchedViews = v.await()
                views = fetchedViews
                resumeItems = r.await()
                latest = l.await()
                topMovies = tm.await()
                topSeries = ts.await()

                val perLib = fetchedViews.take(6).map { lib ->
                    async {
                        val libItems = runCatching { api.getLatestItems(parentId = lib.id, limit = 15) }
                            .getOrDefault(emptyList())
                        lib to libItems
                    }
                }.awaitAll().filter { it.second.isNotEmpty() }
                libraryRows = perLib
            }
        }
        loading = false
    }

    val heroItems = remember(latest, topMovies) {
        (latest + topMovies)
            .distinctBy { it.id }
            .filter { it.backdropImageTag != null || it.primaryImageTag != null }
            .take(6)
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(VeloxColors.Background)
            .statusBarsPadding(),
    ) {
        // Yamby Clean Top Bar: Account (left) | Centered Server Name | Settings + Server Badge (right)
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .height(54.dp)
                .padding(horizontal = 10.dp),
        ) {
            IconButton(
                onClick = onOpenServers,
                modifier = Modifier.align(Alignment.CenterStart),
            ) {
                Icon(
                    imageVector = Icons.Outlined.AccountCircle,
                    contentDescription = strings.servers,
                    tint = Color.White,
                    modifier = Modifier.size(28.dp),
                )
            }

            Text(
                text = api.server.name,
                color = Color.White,
                fontSize = 17.5.sp,
                fontWeight = FontWeight.Bold,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
                textAlign = TextAlign.Center,
                modifier = Modifier
                    .align(Alignment.Center)
                    .padding(horizontal = 88.dp),
            )

            Row(
                modifier = Modifier.align(Alignment.CenterEnd),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                IconButton(onClick = onOpenSettings) {
                    Icon(
                        imageVector = Icons.Outlined.Settings,
                        contentDescription = strings.settings,
                        tint = Color.White,
                        modifier = Modifier.size(24.dp),
                    )
                }
                Box(
                    modifier = Modifier
                        .size(30.dp)
                        .graphicsLayer { rotationZ = 45f }
                        .clip(RoundedCornerShape(6.dp))
                        .background(Color(0xFF52B54B))
                        .bounceClickable(scaleDown = 0.88f, onClick = onOpenServers),
                    contentAlignment = Alignment.Center,
                ) {
                    Icon(
                        imageVector = Icons.Rounded.PlayArrow,
                        contentDescription = strings.servers,
                        tint = Color.Black,
                        modifier = Modifier
                            .size(18.dp)
                            .graphicsLayer { rotationZ = -45f },
                    )
                }
                Spacer(Modifier.width(6.dp))
            }
        }

        LazyColumn(
            modifier = Modifier.fillMaxSize(),
            contentPadding = PaddingValues(top = 6.dp, bottom = 104.dp),
        ) {
            if (loading) {
                item {
                    Box(
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(420.dp),
                        contentAlignment = Alignment.Center,
                    ) {
                        VeloxExpressiveLoader(dotSize = 10.dp)
                    }
                }
                return@LazyColumn
            }

            // 1. Yamby Rounded Hero Banner Carousel with Next-Card Peek
            if (heroItems.isNotEmpty()) {
                item {
                    val pagerState = rememberPagerState(pageCount = { heroItems.size })
                    LaunchedEffect(heroItems.size) {
                        while (heroItems.size > 1) {
                            delay(5500)
                            val next = (pagerState.currentPage + 1) % heroItems.size
                            pagerState.animateScrollToPage(next)
                        }
                    }
                    HorizontalPager(
                        state = pagerState,
                        contentPadding = PaddingValues(start = 16.dp, end = 42.dp),
                        pageSpacing = 12.dp,
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(206.dp),
                    ) { page ->
                        val hero = heroItems[page]
                        val bgType = if (hero.backdropImageTag != null) "Backdrop" else "Primary"
                        val bgTag = hero.backdropImageTag ?: hero.primaryImageTag
                        val bgUrl = remember(hero.id, bgType, bgTag) {
                            api.buildImageUrl(hero.id, bgType, bgTag, 1080)
                        }
                        Box(
                            modifier = Modifier
                                .fillMaxSize()
                                .clip(RoundedCornerShape(20.dp))
                                .background(VeloxColors.Elevated)
                                .bounceClickable(scaleDown = 0.97f) { onOpenItem(hero.id) },
                        ) {
                            AsyncImage(
                                model = bgUrl,
                                contentDescription = hero.name,
                                contentScale = ContentScale.Crop,
                                modifier = Modifier.fillMaxSize(),
                            )
                            Box(
                                modifier = Modifier
                                    .fillMaxSize()
                                    .background(
                                        Brush.verticalGradient(
                                            0f to Color.Transparent,
                                            0.50f to Color(0x18000000),
                                            1f to Color(0xC0000000),
                                        ),
                                    ),
                            )
                            Text(
                                text = hero.name,
                                color = Color.White,
                                fontSize = 22.sp,
                                fontWeight = FontWeight.ExtraBold,
                                maxLines = 2,
                                overflow = TextOverflow.Ellipsis,
                                modifier = Modifier
                                    .align(Alignment.BottomEnd)
                                    .padding(start = 18.dp, end = 16.dp, bottom = 46.dp),
                            )
                            val metaParts = buildList {
                                if (hero.genres.isNotEmpty()) add(hero.genres.take(2).joinToString("·"))
                                if (hero.effectiveYear != null) add("${hero.effectiveYear}")
                            }
                            Row(
                                modifier = Modifier
                                    .align(Alignment.BottomEnd)
                                    .padding(end = 14.dp, bottom = 12.dp)
                                    .clip(CircleShape)
                                    .background(Color(0x99242014))
                                    .border(0.9.dp, Color(0xB3D4AF37), CircleShape)
                                    .padding(horizontal = 10.dp, vertical = 4.dp),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(5.dp),
                            ) {
                                if (hero.communityRating != null && hero.communityRating > 0) {
                                    Icon(
                                        imageVector = Icons.Rounded.Star,
                                        contentDescription = null,
                                        tint = Color(0xFFF3D27A),
                                        modifier = Modifier.size(13.dp),
                                    )
                                    Text(
                                        text = String.format(Locale.US, "%.1f", hero.communityRating),
                                        color = Color(0xFFF7E5B2),
                                        fontSize = 11.5.sp,
                                        fontWeight = FontWeight.Bold,
                                    )
                                }
                                if (metaParts.isNotEmpty()) {
                                    val prefix = if (hero.communityRating != null && hero.communityRating > 0) "| " else ""
                                    Text(
                                        text = prefix + metaParts.joinToString(" | "),
                                        color = Color(0xFFEBD9A8),
                                        fontSize = 11.5.sp,
                                        fontWeight = FontWeight.Medium,
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis,
                                    )
                                }
                            }
                        }
                    }
                    Spacer(Modifier.height(14.dp))
                }
            }

            // 2. คลังสื่อ (My Media) — 16:9 Rounded Cards + Centered Name Underneath
            if (views.isNotEmpty()) {
                item {
                    SectionHeader(title = strings.myMedia)
                    LazyRow(
                        contentPadding = PaddingValues(horizontal = 16.dp),
                        horizontalArrangement = Arrangement.spacedBy(12.dp),
                    ) {
                        items(views, key = { it.id }) { v ->
                            val url = remember(v.id, v.primaryImageTag) {
                                api.buildImageUrl(v.id, "Primary", v.primaryImageTag, 480)
                            }
                            Column(
                                modifier = Modifier
                                    .width(176.dp)
                                    .bounceClickable { onOpenLibrary(v.id, v.name) },
                                horizontalAlignment = Alignment.CenterHorizontally,
                            ) {
                                Box(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .aspectRatio(16f / 9f)
                                        .clip(RoundedCornerShape(14.dp))
                                        .background(VeloxColors.Elevated)
                                        .border(0.8.dp, VeloxColors.CardBorder, RoundedCornerShape(14.dp)),
                                    contentAlignment = Alignment.Center,
                                ) {
                                    AsyncImage(
                                        model = url,
                                        contentDescription = v.name,
                                        contentScale = ContentScale.Crop,
                                        modifier = Modifier.fillMaxSize(),
                                    )
                                }
                                Spacer(Modifier.height(6.dp))
                                Text(
                                    text = v.name,
                                    color = VeloxColors.Foreground,
                                    fontSize = 13.5.sp,
                                    fontWeight = FontWeight.Medium,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis,
                                    textAlign = TextAlign.Center,
                                    modifier = Modifier.fillMaxWidth(),
                                )
                            }
                        }
                    }
                    Spacer(Modifier.height(18.dp))
                }
            }

            // 3. ดูต่อ (Continue Watching)
            if (resumeItems.isNotEmpty()) {
                item {
                    SectionHeader(title = strings.continueWatching)
                    LazyRow(
                        contentPadding = PaddingValues(horizontal = 16.dp),
                        horizontalArrangement = Arrangement.spacedBy(12.dp),
                    ) {
                        items(resumeItems, key = { it.id }) { item ->
                            VeloxContinueCard(item = item, api = api, strings = strings) { onOpenItem(item.id) }
                        }
                    }
                    Spacer(Modifier.height(18.dp))
                }
            }

            // 4. Per-Library Latest Rows with "เพิ่มเติม" Action (matches screenshot!)
            if (libraryRows.isNotEmpty()) {
                libraryRows.forEach { (lib, libItems) ->
                    item(key = "lib_${lib.id}") {
                        SectionHeader(
                            title = lib.name,
                            actionLabel = if (strings.isThai) "เพิ่มเติม" else "More",
                            onAction = { onOpenLibrary(lib.id, lib.name) },
                        )
                        LazyRow(
                            contentPadding = PaddingValues(horizontal = 16.dp),
                            horizontalArrangement = Arrangement.spacedBy(10.dp),
                        ) {
                            items(libItems, key = { "${lib.id}_${it.id}" }) { item ->
                                VeloxPosterCard(item = item, api = api, showRating = settings.showRatingOnPoster) {
                                    onOpenItem(item.id)
                                }
                            }
                        }
                        Spacer(Modifier.height(18.dp))
                    }
                }
            } else if (latest.isNotEmpty()) {
                item {
                    SectionHeader(title = strings.latestAdded)
                    LazyRow(
                        contentPadding = PaddingValues(horizontal = 16.dp),
                        horizontalArrangement = Arrangement.spacedBy(10.dp),
                    ) {
                        items(latest, key = { it.id }) { item ->
                            VeloxPosterCard(item = item, api = api, showRating = settings.showRatingOnPoster) {
                                onOpenItem(item.id)
                            }
                        }
                    }
                    Spacer(Modifier.height(18.dp))
                }
            }

            // 5. Auto-Updating Top 10 Movies & Series
            if (topMovies.isNotEmpty()) {
                item {
                    Top10Row(strings.topMovies, topMovies, api, settings.showRatingOnPoster, onOpenItem)
                    Spacer(Modifier.height(18.dp))
                }
            }

            if (topSeries.isNotEmpty()) {
                item {
                    Top10Row(strings.topSeries, topSeries, api, settings.showRatingOnPoster, onOpenItem)
                }
            }
        }
    }
}

@Composable
private fun SectionHeader(
    title: String,
    actionLabel: String? = null,
    onAction: (() -> Unit)? = null,
) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 16.dp, vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(
            text = title,
            color = Color.White,
            fontSize = 18.sp,
            fontWeight = FontWeight.Bold,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
            modifier = Modifier.weight(1f),
        )
        if (actionLabel != null && onAction != null) {
            Text(
                text = actionLabel,
                color = VeloxColors.SkyAccent,
                fontSize = 14.sp,
                fontWeight = FontWeight.Medium,
                modifier = Modifier
                    .clip(RoundedCornerShape(8.dp))
                    .bounceClickable(scaleDown = 0.92f, onClick = onAction)
                    .padding(horizontal = 6.dp, vertical = 2.dp),
            )
        }
    }
}

@Composable
private fun Top10Row(
    title: String,
    items: List<MediaItem>,
    api: MediaServerApi,
    showRating: Boolean,
    onOpenItem: (String) -> Unit,
) {
    SectionHeader(title = title)
    LazyRow(
        contentPadding = PaddingValues(horizontal = 16.dp),
        horizontalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        itemsIndexed(items, key = { _, it -> it.id }) { idx, item ->
            Row(verticalAlignment = Alignment.Bottom) {
                Text(
                    text = "${idx + 1}",
                    color = VeloxColors.SkyAccent.copy(alpha = 0.85f),
                    fontSize = 46.sp,
                    fontWeight = FontWeight.Black,
                    modifier = Modifier.padding(end = 2.dp, bottom = 22.dp),
                )
                VeloxPosterCard(item = item, api = api, showRating = showRating, width = 108.dp) {
                    onOpenItem(item.id)
                }
            }
        }
    }
}
