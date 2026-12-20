package com.velox.player.ui.screens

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
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.AccountCircle
import androidx.compose.material.icons.outlined.Settings
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.Dns
import androidx.compose.material.icons.rounded.Settings
import androidx.compose.material.icons.rounded.Star
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.painterResource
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
import com.velox.player.ui.components.VeloxContinueCard
import com.velox.player.ui.components.VeloxExpressiveLoader
import com.velox.player.ui.components.VeloxPosterCard
import com.velox.player.ui.components.bounceClickable
import com.velox.player.ui.i18n.VeloxStrings
import com.velox.player.ui.theme.LocalVeloxAccent
import com.velox.player.ui.theme.VeloxColors
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.distinctUntilChanged
import java.util.Locale

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun HomeScreen(
    api: MediaServerApi,
    servers: List<ServerProfile>,
    settings: AppSettings,
    strings: VeloxStrings,
    onSwitchServer: (String) -> Unit,
    onOpenServers: () -> Unit,
    onOpenSettings: () -> Unit,
    onOpenLibrary: (viewId: String, title: String) -> Unit,
    onOpenItem: (itemId: String) -> Unit,
    onScrollDownChanged: (Boolean) -> Unit = {},
    onReady: () -> Unit = {},
) {
    val accent = LocalVeloxAccent.current
    val listState = rememberLazyListState()
    var loading by remember(api.server.id) { mutableStateOf(true) }
    var heroItems by remember(api.server.id) { mutableStateOf<List<MediaItem>>(emptyList()) }
    var resumeItems by remember(api.server.id) { mutableStateOf<List<MediaItem>>(emptyList()) }
    var views by remember(api.server.id) { mutableStateOf<List<MediaItem>>(emptyList()) }
    var latest by remember(api.server.id) { mutableStateOf<List<MediaItem>>(emptyList()) }
    var libraryRows by remember(api.server.id) { mutableStateOf<List<Pair<MediaItem, List<MediaItem>>>>(emptyList()) }
    var topMovies by remember(api.server.id) { mutableStateOf<List<MediaItem>>(emptyList()) }
    var topSeries by remember(api.server.id) { mutableStateOf<List<MediaItem>>(emptyList()) }

    var showAccountSheet by remember { mutableStateOf(false) }
    var serverPopupOpen by remember { mutableStateOf(false) }

    LaunchedEffect(listState) {
        var prevIndex = 0
        var prevOffset = 0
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

    LaunchedEffect(api.server.id) {
        loading = true
        runCatching {
            coroutineScope {
                // Stage 1: fast above-the-fold data (Yamby Backdrop Hero + My Media + Continue Watching)
                val h = async { runCatching { api.getHeroBannerItems(8) }.getOrDefault(emptyList()) }
                val r = async { runCatching { api.getResumeItems() }.getOrDefault(emptyList()) }
                val v = async { runCatching { api.getViews() }.getOrDefault(emptyList()) }
                val l = async { runCatching { api.getLatestItems() }.getOrDefault(emptyList()) }
                val fetchedViews = v.await()
                val fetchedLatest = l.await()
                val fetchedHero = h.await()
                views = fetchedViews
                resumeItems = r.await()
                latest = fetchedLatest
                heroItems = fetchedHero.ifEmpty {
                    fetchedLatest.filter { it.backdropImageTag != null }.take(6)
                }
                loading = false
                onReady()

                // Stage 2: below-the-fold rows stream in cleanly without blocking Splash/Home
                val tm = async { runCatching { api.getTopRated("Movie", 10) }.getOrDefault(emptyList()) }
                val ts = async { runCatching { api.getTopRated("Series", 10) }.getOrDefault(emptyList()) }
                val perLibDef = fetchedViews.take(6).map { lib ->
                    async {
                        val libItems = runCatching { api.getLatestItems(parentId = lib.id, limit = 15) }
                            .getOrDefault(emptyList())
                        lib to libItems
                    }
                }
                topMovies = tm.await()
                topSeries = ts.await()
                libraryRows = perLibDef.awaitAll().filter { it.second.isNotEmpty() }
            }
        }
        loading = false
        onReady()
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(VeloxColors.Background)
            .statusBarsPadding(),
    ) {
        // Exact Yamby 3-button Top Bar: Account Sheet (left) | Server Name (center) | Settings + Quick Server Popup (right)
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .height(52.dp)
                .padding(horizontal = 16.dp),
        ) {
            Icon(
                imageVector = Icons.Outlined.AccountCircle,
                contentDescription = if (strings.isThai) "บัญชีผู้ใช้" else "Account",
                tint = Color(0xFFE2E8F0),
                modifier = Modifier
                    .align(Alignment.CenterStart)
                    .size(26.dp)
                    .bounceClickable(scaleDown = 0.88f) { showAccountSheet = true },
            )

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
                        contentDescription = api.server.serverType.label,
                        modifier = Modifier
                            .size(26.dp)
                            .bounceClickable(scaleDown = 0.88f) { serverPopupOpen = true },
                    )
                    DropdownMenu(
                        expanded = serverPopupOpen,
                        onDismissRequest = { serverPopupOpen = false },
                        containerColor = VeloxColors.Elevated,
                    ) {
                        servers.forEach { srv ->
                            val isActive = srv.id == api.server.id
                            DropdownMenuItem(
                                text = {
                                    Row(
                                        verticalAlignment = Alignment.CenterVertically,
                                        horizontalArrangement = Arrangement.spacedBy(10.dp),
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
                                            modifier = Modifier.size(20.dp),
                                        )
                                        Column(modifier = Modifier.widthIn(max = 200.dp)) {
                                            Text(
                                                text = srv.name,
                                                color = if (isActive) accent else Color.White,
                                                fontSize = 14.sp,
                                                fontWeight = if (isActive) FontWeight.Bold else FontWeight.Medium,
                                                maxLines = 1,
                                                overflow = TextOverflow.Ellipsis,
                                            )
                                            Text(
                                                text = srv.username,
                                                color = VeloxColors.Muted,
                                                fontSize = 11.5.sp,
                                                maxLines = 1,
                                            )
                                        }
                                    }
                                },
                                onClick = {
                                    serverPopupOpen = false
                                    if (!isActive) onSwitchServer(srv.id)
                                },
                            )
                        }
                        HorizontalDivider(color = VeloxColors.CardBorder)
                        DropdownMenuItem(
                            text = {
                                Row(
                                    verticalAlignment = Alignment.CenterVertically,
                                    horizontalArrangement = Arrangement.spacedBy(10.dp),
                                ) {
                                    Icon(Icons.Rounded.Add, contentDescription = null, tint = accent, modifier = Modifier.size(20.dp))
                                    Text(
                                        text = if (strings.isThai) "จัดการ / เพิ่มเซิร์ฟเวอร์" else "Manage / Add Server",
                                        color = accent,
                                        fontSize = 14.sp,
                                        fontWeight = FontWeight.SemiBold,
                                    )
                                }
                            },
                            onClick = {
                                serverPopupOpen = false
                                onOpenServers()
                            },
                        )
                    }
                }
            }
        }

        LazyColumn(
            state = listState,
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

            // 1. Yamby Rounded Hero Banner Carousel (controlled by showDailyRecommend)
            if (settings.showDailyRecommend && heroItems.isNotEmpty()) {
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

            // 4. Per-Library Latest Rows with "เพิ่มเติม" Action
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
            } else if (latest.isNotEmpty()) {
                item {
                    SectionHeader(title = strings.latestAdded)
                    LazyRow(
                        contentPadding = PaddingValues(horizontal = 16.dp),
                        horizontalArrangement = Arrangement.spacedBy(10.dp),
                    ) {
                        items(latest, key = { it.id }) { item ->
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

            // 5. Auto-Updating Top 10 Movies & Series
            if (topMovies.isNotEmpty()) {
                item {
                    Top10Row(strings.topMovies, topMovies, api, settings, onOpenItem)
                    Spacer(Modifier.height(18.dp))
                }
            }

            if (topSeries.isNotEmpty()) {
                item {
                    Top10Row(strings.topSeries, topSeries, api, settings, onOpenItem)
                }
            }
        }
    }

    // Yamby-style Account Modal Sheet (left top-bar icon)
    if (showAccountSheet) {
        ModalBottomSheet(
            onDismissRequest = { showAccountSheet = false },
            containerColor = VeloxColors.Surface,
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 20.dp, vertical = 10.dp),
            ) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(16.dp))
                        .background(VeloxColors.Elevated)
                        .border(0.8.dp, VeloxColors.CardBorder, RoundedCornerShape(16.dp))
                        .padding(14.dp),
                ) {
                    Box(
                        modifier = Modifier
                            .size(46.dp)
                            .clip(CircleShape)
                            .background(accent.copy(alpha = 0.22f)),
                        contentAlignment = Alignment.Center,
                    ) {
                        Text(
                            text = api.server.username.firstOrNull()?.uppercase() ?: "U",
                            color = accent,
                            fontSize = 20.sp,
                            fontWeight = FontWeight.ExtraBold,
                        )
                    }
                    Spacer(Modifier.width(14.dp))
                    Column(modifier = Modifier.weight(1f)) {
                        Text(
                            text = api.server.username,
                            color = Color.White,
                            fontSize = 16.sp,
                            fontWeight = FontWeight.Bold,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                        )
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(6.dp),
                        ) {
                            Text(
                                text = api.server.name,
                                color = VeloxColors.Foreground.copy(alpha = 0.85f),
                                fontSize = 13.sp,
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis,
                            )
                            Box(
                                modifier = Modifier
                                    .clip(CircleShape)
                                    .background(
                                        if (api.server.serverType == ServerType.EMBY) Color(0x3352B54B)
                                        else Color(0x33AA5CC3),
                                    )
                                    .padding(horizontal = 7.dp, vertical = 1.dp),
                            ) {
                                Text(
                                    text = api.server.serverType.label,
                                    color = if (api.server.serverType == ServerType.EMBY) Color(0xFF7BE074) else Color(0xFFD69BFF),
                                    fontSize = 10.5.sp,
                                    fontWeight = FontWeight.Bold,
                                )
                            }
                        }
                        Text(
                            text = api.server.baseUrl,
                            color = VeloxColors.Muted,
                            fontSize = 11.5.sp,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                        )
                    }
                }
                Spacer(Modifier.height(14.dp))
                AccountSheetRow(
                    icon = Icons.Rounded.Dns,
                    title = if (strings.isThai) "จัดการเซิร์ฟเวอร์" else "Manage Servers",
                    subtitle = if (strings.isThai) "${servers.size} เซิร์ฟเวอร์ที่บันทึกไว้" else "${servers.size} saved servers",
                ) {
                    showAccountSheet = false
                    onOpenServers()
                }
                AccountSheetRow(
                    icon = Icons.Rounded.Settings,
                    title = strings.settings,
                    subtitle = if (strings.isThai) "รูปลักษณ์ เครื่องเล่น และซับไตเติล" else "Appearance, player & subtitles",
                ) {
                    showAccountSheet = false
                    onOpenSettings()
                }
                Spacer(Modifier.height(22.dp))
            }
        }
    }
}

@Composable
private fun AccountSheetRow(
    icon: androidx.compose.ui.graphics.vector.ImageVector,
    title: String,
    subtitle: String,
    onClick: () -> Unit,
) {
    val accent = LocalVeloxAccent.current
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(12.dp))
            .bounceClickable(scaleDown = 0.97f, onClick = onClick)
            .padding(horizontal = 10.dp, vertical = 12.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(icon, contentDescription = null, tint = accent, modifier = Modifier.size(22.dp))
        Spacer(Modifier.width(14.dp))
        Column {
            Text(title, color = Color.White, fontSize = 15.sp, fontWeight = FontWeight.SemiBold)
            Text(subtitle, color = VeloxColors.Muted, fontSize = 12.sp)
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
private fun Top10Row(
    title: String,
    items: List<MediaItem>,
    api: MediaServerApi,
    settings: AppSettings,
    onOpenItem: (String) -> Unit,
) {
    val accent = LocalVeloxAccent.current
    SectionHeader(title = title)
    LazyRow(
        contentPadding = PaddingValues(horizontal = 16.dp),
        horizontalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        itemsIndexed(items, key = { _, it -> it.id }) { idx, item ->
            Row(verticalAlignment = Alignment.Bottom) {
                Text(
                    text = "${idx + 1}",
                    color = accent.copy(alpha = 0.85f),
                    fontSize = 46.sp,
                    fontWeight = FontWeight.Black,
                    modifier = Modifier.padding(end = 2.dp, bottom = 22.dp),
                )
                VeloxPosterCard(
                    item = item,
                    api = api,
                    showRating = settings.showRatingOnPoster,
                    width = 108.dp,
                    blurRating = settings.blurRating,
                    blurRadius = settings.blurRadius,
                ) { onOpenItem(item.id) }
            }
        }
    }
}
