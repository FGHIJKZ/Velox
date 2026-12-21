package com.velox.player.ui.screens

import android.os.Build
import androidx.compose.foundation.Image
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
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material.icons.outlined.AccountCircle
import androidx.compose.material.icons.outlined.Movie
import androidx.compose.material.icons.outlined.Settings
import androidx.compose.material.icons.outlined.Tv
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.Star
import androidx.compose.material3.Checkbox
import androidx.compose.material3.CheckboxDefaults
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.material3.pulltorefresh.PullToRefreshBox
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.blur
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil3.compose.AsyncImage
import com.velox.player.R
import com.velox.player.data.api.MediaServerApi
import com.velox.player.data.model.AppSettings
import com.velox.player.data.model.MediaItem
import com.velox.player.data.model.ServerProfile
import com.velox.player.data.model.ServerType
import com.velox.player.ui.VeloxMainViewModel
import com.velox.player.ui.components.VeloxContinueCard
import com.velox.player.ui.components.VeloxExpressiveLoader
import com.velox.player.ui.components.VeloxPosterCard
import com.velox.player.ui.components.bounceClickable
import com.velox.player.ui.i18n.VeloxStrings
import com.velox.player.ui.theme.LocalVeloxAccent
import com.velox.player.ui.theme.VeloxColors
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.distinctUntilChanged
import java.util.Locale

private val YambyPopupBg = Color(0xFF1A1E24)

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun HomeScreen(
    api: MediaServerApi,
    vm: VeloxMainViewModel,
    listState: LazyListState,
    servers: List<ServerProfile>,
    hiddenLibraryIds: Set<String>,
    settings: AppSettings,
    strings: VeloxStrings,
    onSwitchServer: (String) -> Unit,
    onToggleLibrary: (String) -> Unit,
    onOpenServers: () -> Unit,
    onOpenSettings: () -> Unit,
    onOpenLibrary: (viewId: String, title: String) -> Unit,
    onOpenTop10All: () -> Unit,
    onOpenItem: (itemId: String) -> Unit,
    onScrollDownChanged: (Boolean) -> Unit = {},
    onReady: () -> Unit = {},
) {
    val accent = LocalVeloxAccent.current
    val home = vm.homeState
    var serverPopupOpen by remember { mutableStateOf(false) }
    var libraryPopupOpen by remember { mutableStateOf(false) }

    LaunchedEffect(api.server.id) {
        vm.ensureHomeLoaded(api, hiddenLibraryIds, force = false, onReady = onReady)
    }

    LaunchedEffect(listState) {
        var prevIndex = listState.firstVisibleItemIndex
        var prevOffset = listState.firstVisibleItemScrollOffset
        snapshotFlow { listState.firstVisibleItemIndex to listState.firstVisibleItemScrollOffset }
            .distinctUntilChanged()
            .collect { (idx, off) ->
                val scrollingDown = when {
                    idx > prevIndex -> true
                    idx < prevIndex -> false
                    off > prevOffset + 24 -> true
                    off < prevOffset - 24 -> false
                    else -> return@collect
                }
                if (idx == 0 && off < 40) onScrollDownChanged(false)
                else onScrollDownChanged(scrollingDown)
                prevIndex = idx
                prevOffset = off
            }
    }

    val visibleViews = remember(home.allViews, hiddenLibraryIds) {
        home.allViews.filterNot { it.id in hiddenLibraryIds }
    }
    val visibleLibraryRows = remember(visibleViews, home.libraryRowsById) {
        visibleViews.mapNotNull { lib ->
            home.libraryRowsById[lib.id]?.takeIf { it.isNotEmpty() }?.let { lib to it }
        }
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(VeloxColors.Background)
            .statusBarsPadding(),
    ) {
        // Exact Yamby 3-button Top Bar:
        // Left Account icon -> server switcher popup | Center server name | Settings gear | Right Emby/Jellyfin logo -> library visibility popup
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .height(52.dp)
                .padding(horizontal = 16.dp),
        ) {
            Box(modifier = Modifier.align(Alignment.CenterStart)) {
                Icon(
                    imageVector = Icons.Outlined.AccountCircle,
                    contentDescription = if (strings.isThai) "สลับเซิร์ฟเวอร์" else "Switch Server",
                    tint = Color(0xFFE2E8F0),
                    modifier = Modifier
                        .size(26.dp)
                        .bounceClickable(scaleDown = 0.88f, onLongClick = onOpenServers) {
                            serverPopupOpen = true
                        },
                )
                DropdownMenu(
                    expanded = serverPopupOpen,
                    onDismissRequest = { serverPopupOpen = false },
                    shape = RoundedCornerShape(16.dp),
                    containerColor = YambyPopupBg,
                ) {
                    servers.forEach { srv ->
                        val isActive = srv.id == api.server.id
                        DropdownMenuItem(
                            text = {
                                Row(
                                    verticalAlignment = Alignment.CenterVertically,
                                    horizontalArrangement = Arrangement.spacedBy(10.dp),
                                    modifier = Modifier.widthIn(min = 176.dp, max = 260.dp),
                                ) {
                                    if (isActive) {
                                        Icon(
                                            imageVector = Icons.Rounded.Check,
                                            contentDescription = null,
                                            tint = accent,
                                            modifier = Modifier.size(18.dp),
                                        )
                                    } else {
                                        Spacer(Modifier.width(18.dp))
                                    }
                                    Image(
                                        painter = painterResource(
                                            if (srv.serverType == ServerType.JELLYFIN) R.drawable.ic_jellyfin_logo
                                            else R.drawable.ic_emby_logo,
                                        ),
                                        contentDescription = null,
                                        modifier = Modifier.size(24.dp),
                                    )
                                    Text(
                                        text = srv.name,
                                        color = if (isActive) accent else Color.White,
                                        fontSize = 15.sp,
                                        fontWeight = if (isActive) FontWeight.SemiBold else FontWeight.Medium,
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis,
                                    )
                                }
                            },
                            onClick = {
                                serverPopupOpen = false
                                if (!isActive) onSwitchServer(srv.id)
                            },
                        )
                    }
                }
            }

            Text(
                text = api.server.name,
                color = Color(0xFFF1F5F9),
                fontSize = 17.sp,
                fontWeight = FontWeight.SemiBold,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
                textAlign = TextAlign.Center,
                modifier = Modifier
                    .align(Alignment.Center)
                    .padding(horizontal = 76.dp),
            )

            Row(
                modifier = Modifier.align(Alignment.CenterEnd),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(14.dp),
            ) {
                Icon(
                    imageVector = Icons.Outlined.Settings,
                    contentDescription = strings.settings,
                    tint = Color(0xFFE2E8F0),
                    modifier = Modifier
                        .size(24.dp)
                        .bounceClickable(scaleDown = 0.88f, onClick = onOpenSettings),
                )
                Box {
                    Image(
                        painter = painterResource(
                            if (api.server.serverType == ServerType.JELLYFIN) R.drawable.ic_jellyfin_logo
                            else R.drawable.ic_emby_logo,
                        ),
                        contentDescription = if (strings.isThai) "เลือกคลังสื่อที่แสดง" else "Filter Libraries",
                        modifier = Modifier
                            .size(26.dp)
                            .bounceClickable(scaleDown = 0.88f) { libraryPopupOpen = true },
                    )
                    DropdownMenu(
                        expanded = libraryPopupOpen,
                        onDismissRequest = { libraryPopupOpen = false },
                        shape = RoundedCornerShape(16.dp),
                        containerColor = YambyPopupBg,
                    ) {
                        home.allViews.forEach { lib ->
                            val isShown = lib.id !in hiddenLibraryIds
                            DropdownMenuItem(
                                text = {
                                    Row(
                                        verticalAlignment = Alignment.CenterVertically,
                                        horizontalArrangement = Arrangement.spacedBy(10.dp),
                                        modifier = Modifier.widthIn(min = 190.dp, max = 260.dp),
                                    ) {
                                        Checkbox(
                                            checked = isShown,
                                            onCheckedChange = null,
                                            colors = CheckboxDefaults.colors(
                                                checkedColor = accent,
                                                checkmarkColor = Color(0xFF071B36),
                                                uncheckedColor = VeloxColors.Muted,
                                            ),
                                            modifier = Modifier.size(20.dp),
                                        )
                                        Icon(
                                            imageVector = if (lib.collectionType.equals("tvshows", true)) {
                                                Icons.Outlined.Tv
                                            } else {
                                                Icons.Outlined.Movie
                                            },
                                            contentDescription = null,
                                            tint = Color(0xFFD2D8E2),
                                            modifier = Modifier.size(20.dp),
                                        )
                                        Text(
                                            text = lib.name,
                                            color = Color(0xFFF1F5F9),
                                            fontSize = 14.5.sp,
                                            maxLines = 1,
                                            overflow = TextOverflow.Ellipsis,
                                        )
                                    }
                                },
                                onClick = {
                                    onToggleLibrary(lib.id)
                                    if (!isShown) vm.ensureLibraryRowLoaded(api, lib)
                                },
                            )
                        }
                    }
                }
            }
        }

        PullToRefreshBox(
            isRefreshing = home.refreshing,
            onRefresh = { vm.ensureHomeLoaded(api, hiddenLibraryIds, force = true) },
            modifier = Modifier.fillMaxSize(),
        ) {
            LazyColumn(
                state = listState,
                modifier = Modifier.fillMaxSize(),
                contentPadding = PaddingValues(top = 6.dp, bottom = 104.dp),
            ) {
                if (home.loading && !home.loaded) {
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

                // 1. Yamby Rounded Hero Banner Carousel
                if (settings.showDailyRecommend && home.heroItems.isNotEmpty()) {
                    item(key = "hero_carousel") {
                        val heroItems = home.heroItems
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
                            contentPadding = PaddingValues(start = 16.dp, end = 40.dp),
                            pageSpacing = 12.dp,
                            modifier = Modifier
                                .fillMaxWidth()
                                .height(186.dp),
                        ) { page ->
                            val hero = heroItems[page]
                            val bgType = if (hero.backdropImageTag != null) "Backdrop" else "Primary"
                            val bgTag = hero.backdropImageTag ?: hero.primaryImageTag
                            val bgUrl = remember(hero.id, bgType, bgTag) {
                                api.buildImageUrl(hero.id, bgType, bgTag, 1080)
                            }
                            val logoUrl = remember(hero.id, hero.logoImageTag) {
                                hero.logoImageTag?.let { api.buildImageUrl(hero.id, "Logo", it, 500) }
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
                                                0.48f to Color(0x18000000),
                                                1f to Color(0xC2000000),
                                            ),
                                        ),
                                )
                                if (logoUrl != null) {
                                    AsyncImage(
                                        model = logoUrl,
                                        contentDescription = hero.name,
                                        contentScale = ContentScale.Fit,
                                        alignment = Alignment.BottomEnd,
                                        modifier = Modifier
                                            .align(Alignment.BottomEnd)
                                            .padding(end = 16.dp, bottom = 44.dp)
                                            .widthIn(max = 190.dp)
                                            .heightIn(max = 64.dp),
                                    )
                                } else {
                                    Text(
                                        text = hero.name,
                                        color = Color.White,
                                        fontSize = 21.sp,
                                        fontWeight = FontWeight.ExtraBold,
                                        maxLines = 2,
                                        overflow = TextOverflow.Ellipsis,
                                        textAlign = TextAlign.End,
                                        modifier = Modifier
                                            .align(Alignment.BottomEnd)
                                            .padding(start = 24.dp, end = 16.dp, bottom = 44.dp),
                                    )
                                }
                                val hasRating = hero.communityRating != null && hero.communityRating > 0
                                val metaParts = buildList {
                                    if (hero.genres.isNotEmpty()) add(hero.genres.take(2).joinToString("·"))
                                    if (hero.effectiveYear != null) add("${hero.effectiveYear}")
                                }
                                if (hasRating || metaParts.isNotEmpty()) {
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
                                        if (hasRating) {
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
                                            val prefix = if (hasRating) "| " else ""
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
                        }
                        Spacer(Modifier.height(14.dp))
                    }
                }

                // 2. คลังสื่อ (My Media) — filtered by right-button library popup
                if (visibleViews.isNotEmpty()) {
                    item(key = "my_media") {
                        SectionHeader(title = strings.myMedia)
                        LazyRow(
                            contentPadding = PaddingValues(horizontal = 16.dp),
                            horizontalArrangement = Arrangement.spacedBy(12.dp),
                        ) {
                            items(visibleViews, key = { it.id }) { v ->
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
                if (home.resumeItems.isNotEmpty()) {
                    item(key = "continue_watching") {
                        SectionHeader(title = strings.continueWatching)
                        LazyRow(
                            contentPadding = PaddingValues(horizontal = 16.dp),
                            horizontalArrangement = Arrangement.spacedBy(12.dp),
                        ) {
                            items(home.resumeItems, key = { it.id }) { item ->
                                VeloxContinueCard(
                                    item = item,
                                    api = api,
                                    strings = strings,
                                    useEpThumb = settings.useEpThumb,
                                ) { onOpenItem(item.id) }
                            }
                        }
                        Spacer(Modifier.height(18.dp))
                    }
                }

                // 4. Unified Realtime Weekly Top 10 (Movies + Series)
                if (home.weeklyTop10.isNotEmpty()) {
                    item(key = "weekly_top10") {
                        WeeklyTop10Section(
                            items = home.weeklyTop10,
                            api = api,
                            settings = settings,
                            strings = strings,
                            onOpenAll = onOpenTop10All,
                            onOpenItem = onOpenItem,
                        )
                        Spacer(Modifier.height(20.dp))
                    }
                }

                // 5. Per-Library Latest Rows (filtered by right-button library popup)
                if (visibleLibraryRows.isNotEmpty()) {
                    visibleLibraryRows.forEach { (lib, libItems) ->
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
                                    VeloxPosterCard(
                                        item = item,
                                        api = api,
                                        showRating = settings.showRatingOnPoster,
                                        blurRating = settings.blurRating,
                                        blurRadius = settings.blurRadius,
                                    ) { onOpenItem(item.id) }
                                }
                            }
                            Spacer(Modifier.height(18.dp))
                        }
                    }
                } else if (home.latest.isNotEmpty()) {
                    item(key = "latest_fallback") {
                        SectionHeader(title = strings.latestAdded)
                        LazyRow(
                            contentPadding = PaddingValues(horizontal = 16.dp),
                            horizontalArrangement = Arrangement.spacedBy(10.dp),
                        ) {
                            items(home.latest, key = { it.id }) { item ->
                                VeloxPosterCard(
                                    item = item,
                                    api = api,
                                    showRating = settings.showRatingOnPoster,
                                    blurRating = settings.blurRating,
                                    blurRadius = settings.blurRadius,
                                ) { onOpenItem(item.id) }
                            }
                        }
                        Spacer(Modifier.height(18.dp))
                    }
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
    val accent = LocalVeloxAccent.current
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
                color = accent,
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
private fun WeeklyTop10Section(
    items: List<MediaItem>,
    api: MediaServerApi,
    settings: AppSettings,
    strings: VeloxStrings,
    onOpenAll: () -> Unit,
    onOpenItem: (String) -> Unit,
) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 16.dp, vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Row(
            modifier = Modifier.weight(1f),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            Text(
                text = if (strings.isThai) "ยอดนิยมประจำสัปดาห์นี้" else "Weekly Popular",
                color = Color.White,
                fontSize = 19.sp,
                fontWeight = FontWeight.ExtraBold,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
            )
            Row(
                modifier = Modifier
                    .clip(RoundedCornerShape(7.dp))
                    .background(Color(0xFFE11D2E))
                    .padding(horizontal = 8.dp, vertical = 3.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(5.dp),
            ) {
                Box(
                    modifier = Modifier
                        .size(5.dp)
                        .clip(CircleShape)
                        .background(Color.White),
                )
                Text(
                    text = "TOP 10",
                    color = Color.White,
                    fontSize = 11.sp,
                    fontWeight = FontWeight.ExtraBold,
                    letterSpacing = 0.5.sp,
                )
            }
        }
        Row(
            modifier = Modifier
                .clip(RoundedCornerShape(8.dp))
                .bounceClickable(scaleDown = 0.92f, onClick = onOpenAll)
                .padding(horizontal = 4.dp, vertical = 2.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Text(
                text = if (strings.isThai) "ดูทั้งหมด" else "See all",
                color = Color(0xFFD2D8E2),
                fontSize = 13.5.sp,
                fontWeight = FontWeight.Medium,
            )
            Icon(
                imageVector = Icons.AutoMirrored.Rounded.KeyboardArrowRight,
                contentDescription = null,
                tint = Color(0xFFD2D8E2),
                modifier = Modifier.size(18.dp),
            )
        }
    }

    LazyRow(
        contentPadding = PaddingValues(horizontal = 16.dp),
        horizontalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        itemsIndexed(items, key = { _, it -> "top10_${it.id}" }) { idx, item ->
            Top10RankedCard(
                rank = idx + 1,
                item = item,
                api = api,
                showRating = settings.showRatingOnPoster,
                blurRating = settings.blurRating,
                blurRadius = settings.blurRadius,
                onClick = { onOpenItem(item.id) },
            )
        }
    }
}

@Composable
private fun Top10RankedCard(
    rank: Int,
    item: MediaItem,
    api: MediaServerApi,
    showRating: Boolean,
    blurRating: String,
    blurRadius: Float,
    onClick: () -> Unit,
) {
    val leadSpace = if (rank >= 10) 46.dp else 30.dp
    val posterWidth = 118.dp
    val posterHeight = 177.dp
    val imgUrl = remember(item.id, item.primaryImageTag) {
        api.buildImageUrl(item.id, "Primary", item.primaryImageTag, 360)
    }
    val shouldBlur = remember(item.officialRating, blurRating) {
        if (blurRating.isBlank() || item.officialRating.isNullOrBlank()) false
        else {
            val rating = item.officialRating.trim().lowercase(Locale.US)
            blurRating.split(",")
                .map { it.trim().lowercase(Locale.US) }
                .filter { it.isNotEmpty() }
                .any { rating == it || rating.contains(it) }
        }
    }
    val badge = item.resolutionBadge
    val badgeColor = when (badge) {
        "4K" -> Color(0xFF9333EA)
        "1080p" -> Color(0xFFE11D2E)
        "720p" -> Color(0xFF0EA5E9)
        else -> Color(0xFF475569)
    }
    val subLine = remember(item.effectiveYear, item.genres) {
        buildList {
            item.effectiveYear?.let { add(it.toString()) }
            item.genres.firstOrNull()?.takeIf { it.isNotBlank() }?.let { add(it) }
        }.joinToString(" · ")
    }

    Column(
        modifier = Modifier
            .width(leadSpace + posterWidth)
            .bounceClickable(scaleDown = 0.95f, onClick = onClick),
    ) {
        Box(
            modifier = Modifier
                .width(leadSpace + posterWidth)
                .height(posterHeight),
        ) {
            // Hollow outlined rank numeral anchored behind the left edge of the poster
            Box(
                modifier = Modifier
                    .align(Alignment.BottomStart)
                    .padding(bottom = 2.dp),
            ) {
                Text(
                    text = "$rank",
                    color = VeloxColors.Background,
                    fontSize = 68.sp,
                    fontWeight = FontWeight.Black,
                    letterSpacing = if (rank >= 10) (-6).sp else 0.sp,
                )
                Text(
                    text = "$rank",
                    style = TextStyle(
                        fontSize = 68.sp,
                        fontWeight = FontWeight.Black,
                        color = Color(0xFFDCE2EC),
                        letterSpacing = if (rank >= 10) (-6).sp else 0.sp,
                        drawStyle = Stroke(width = 4.5f, join = StrokeJoin.Round),
                    ),
                )
            }

            Box(
                modifier = Modifier
                    .align(Alignment.TopEnd)
                    .width(posterWidth)
                    .height(posterHeight)
                    .clip(RoundedCornerShape(12.dp))
                    .background(VeloxColors.Elevated)
                    .border(0.7.dp, VeloxColors.CardBorder, RoundedCornerShape(12.dp)),
            ) {
                AsyncImage(
                    model = imgUrl,
                    contentDescription = item.name,
                    contentScale = ContentScale.Crop,
                    modifier = Modifier
                        .fillMaxSize()
                        .then(
                            if (shouldBlur && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                                Modifier.blur(blurRadius.dp)
                            } else Modifier,
                        ),
                )
                if (shouldBlur && Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
                    Box(
                        modifier = Modifier
                            .fillMaxSize()
                            .background(Color(0xDD0A0D12)),
                    )
                }

                if (showRating && item.communityRating != null && item.communityRating > 0) {
                    Row(
                        modifier = Modifier
                            .align(Alignment.TopStart)
                            .padding(6.dp)
                            .clip(RoundedCornerShape(6.dp))
                            .background(Color(0xB80A0D12))
                            .padding(horizontal = 6.dp, vertical = 2.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(3.dp),
                    ) {
                        Icon(
                            imageVector = Icons.Rounded.Star,
                            contentDescription = null,
                            tint = Color(0xFFFACC15),
                            modifier = Modifier.size(11.dp),
                        )
                        Text(
                            text = String.format(Locale.US, "%.1f", item.communityRating),
                            color = Color.White,
                            fontSize = 11.5.sp,
                            fontWeight = FontWeight.Bold,
                        )
                    }
                }

                if (badge != null) {
                    Box(
                        modifier = Modifier
                            .align(Alignment.BottomEnd)
                            .padding(6.dp)
                            .clip(RoundedCornerShape(5.dp))
                            .background(badgeColor)
                            .padding(horizontal = 6.dp, vertical = 2.dp),
                    ) {
                        Text(
                            text = badge,
                            color = Color.White,
                            fontSize = 10.5.sp,
                            fontWeight = FontWeight.ExtraBold,
                        )
                    }
                }
            }
        }

        Spacer(Modifier.height(7.dp))
        Text(
            text = item.name,
            color = Color.White,
            fontSize = 13.5.sp,
            fontWeight = FontWeight.SemiBold,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
            modifier = Modifier.padding(start = leadSpace),
        )
        if (subLine.isNotEmpty()) {
            Text(
                text = subLine,
                color = VeloxColors.Muted,
                fontSize = 12.sp,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
                modifier = Modifier.padding(start = leadSpace),
            )
        }
    }
}
