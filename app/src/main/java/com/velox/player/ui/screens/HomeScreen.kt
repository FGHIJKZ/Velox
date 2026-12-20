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
import androidx.compose.material.icons.rounded.Dns
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.Settings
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
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil3.compose.AsyncImage
import com.velox.player.R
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
                resumeItems = r.await()
                views = v.await()
                latest = l.await()
                topMovies = tm.await()
                topSeries = ts.await()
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

    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(VeloxColors.Background),
    ) {
        LazyColumn(
            modifier = Modifier.fillMaxSize(),
            contentPadding = PaddingValues(bottom = 104.dp),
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

            // Full-Bleed Yamby Cinematic Hero Carousel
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
                    Box(
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(330.dp),
                    ) {
                        HorizontalPager(
                            state = pagerState,
                            modifier = Modifier.fillMaxSize(),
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
                                    .bounceClickable(scaleDown = 0.98f) { onOpenItem(hero.id) },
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
                                                0f to Color(0x99000000),
                                                0.38f to Color(0x20000000),
                                                0.78f to Color(0xD80A0D12),
                                                1f to VeloxColors.Background,
                                            ),
                                        ),
                                )
                                Column(
                                    modifier = Modifier
                                        .align(Alignment.BottomStart)
                                        .padding(horizontal = 18.dp, vertical = 22.dp),
                                ) {
                                    Text(
                                        text = hero.name,
                                        color = Color.White,
                                        fontSize = 23.sp,
                                        fontWeight = FontWeight.ExtraBold,
                                        maxLines = 2,
                                        overflow = TextOverflow.Ellipsis,
                                    )
                                    Spacer(Modifier.height(6.dp))
                                    Row(
                                        verticalAlignment = Alignment.CenterVertically,
                                        horizontalArrangement = Arrangement.spacedBy(10.dp),
                                    ) {
                                        if (hero.communityRating != null && hero.communityRating > 0) {
                                            Row(verticalAlignment = Alignment.CenterVertically) {
                                                Icon(Icons.Rounded.Star, contentDescription = null, tint = VeloxColors.Amber, modifier = Modifier.size(14.dp))
                                                Spacer(Modifier.width(3.dp))
                                                Text(
                                                    String.format(Locale.US, "%.1f", hero.communityRating),
                                                    color = Color.White,
                                                    fontSize = 12.5.sp,
                                                    fontWeight = FontWeight.Bold,
                                                )
                                            }
                                        }
                                        if (hero.effectiveYear != null) {
                                            Text("${hero.effectiveYear}", color = VeloxColors.Muted, fontSize = 12.5.sp)
                                        }
                                        if (hero.genres.isNotEmpty()) {
                                            Text(
                                                hero.genres.take(2).joinToString(" • "),
                                                color = VeloxColors.SkyAccent,
                                                fontSize = 12.sp,
                                                maxLines = 1,
                                            )
                                        }
                                    }
                                    Spacer(Modifier.height(10.dp))
                                    Row(
                                        modifier = Modifier
                                            .clip(RoundedCornerShape(10.dp))
                                            .background(VeloxColors.SkyAccent)
                                            .padding(horizontal = 14.dp, vertical = 6.dp),
                                        verticalAlignment = Alignment.CenterVertically,
                                    ) {
                                        Icon(Icons.Rounded.PlayArrow, contentDescription = null, tint = VeloxColors.OnSkyAccent, modifier = Modifier.size(18.dp))
                                        Spacer(Modifier.width(4.dp))
                                        Text(
                                            text = if (strings.isThai) "ดูรายละเอียด" else "View Details",
                                            color = VeloxColors.OnSkyAccent,
                                            fontSize = 12.5.sp,
                                            fontWeight = FontWeight.Bold,
                                        )
                                    }
                                }
                            }
                        }

                        // Pager dots
                        Row(
                            modifier = Modifier
                                .align(Alignment.BottomEnd)
                                .padding(end = 18.dp, bottom = 26.dp),
                            horizontalArrangement = Arrangement.spacedBy(5.dp),
                        ) {
                            repeat(heroItems.size) { i ->
                                val active = i == pagerState.currentPage
                                Box(
                                    modifier = Modifier
                                        .height(6.dp)
                                        .width(if (active) 18.dp else 6.dp)
                                        .clip(CircleShape)
                                        .background(if (active) VeloxColors.SkyAccent else Color(0x55FFFFFF)),
                                )
                            }
                        }
                    }
                }
            } else {
                item { Spacer(Modifier.statusBarsPadding().height(56.dp)) }
            }

            if (resumeItems.isNotEmpty()) {
                item {
                    SectionTitle(strings.continueWatching)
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

            if (views.isNotEmpty()) {
                item {
                    SectionTitle(strings.myMedia)
                    LazyRow(
                        contentPadding = PaddingValues(horizontal = 16.dp),
                        horizontalArrangement = Arrangement.spacedBy(10.dp),
                    ) {
                        items(views, key = { it.id }) { v ->
                            val url = remember(v.id, v.primaryImageTag) {
                                api.buildImageUrl(v.id, "Primary", v.primaryImageTag, 400)
                            }
                            Box(
                                modifier = Modifier
                                    .width(154.dp)
                                    .height(86.dp)
                                    .clip(RoundedCornerShape(14.dp))
                                    .background(VeloxColors.Elevated)
                                    .border(0.8.dp, VeloxColors.CardBorder, RoundedCornerShape(14.dp))
                                    .bounceClickable { onOpenLibrary(v.id, v.name) },
                            ) {
                                AsyncImage(
                                    model = url,
                                    contentDescription = v.name,
                                    contentScale = ContentScale.Crop,
                                    modifier = Modifier.fillMaxSize(),
                                )
                                Box(
                                    modifier = Modifier
                                        .fillMaxSize()
                                        .background(
                                            Brush.verticalGradient(
                                                0f to Color(0x28000000),
                                                1f to Color(0xCC000000),
                                            ),
                                        ),
                                )
                                Text(
                                    text = v.name,
                                    color = Color.White,
                                    fontSize = 14.sp,
                                    fontWeight = FontWeight.Bold,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis,
                                    modifier = Modifier
                                        .align(Alignment.BottomStart)
                                        .padding(10.dp),
                                )
                            }
                        }
                    }
                    Spacer(Modifier.height(20.dp))
                }
            }

            if (latest.isNotEmpty()) {
                item {
                    SectionTitle(strings.latestAdded)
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
                    Spacer(Modifier.height(20.dp))
                }
            }

            if (topMovies.isNotEmpty()) {
                item {
                    Top10Row(strings.topMovies, topMovies, api, settings.showRatingOnPoster, onOpenItem)
                    Spacer(Modifier.height(20.dp))
                }
            }

            if (topSeries.isNotEmpty()) {
                item {
                    Top10Row(strings.topSeries, topSeries, api, settings.showRatingOnPoster, onOpenItem)
                }
            }
        }

        // Translucent Floating Top Header over Hero Banner
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .statusBarsPadding()
                .padding(horizontal = 14.dp, vertical = 8.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Row(
                modifier = Modifier
                    .clip(CircleShape)
                    .background(Color(0x9912161E))
                    .border(0.7.dp, Color(0x24FFFFFF), CircleShape)
                    .bounceClickable(scaleDown = 0.94f) { onOpenServers() }
                    .padding(start = 6.dp, end = 12.dp, top = 5.dp, bottom = 5.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Image(
                    painter = painterResource(R.drawable.velox_logo),
                    contentDescription = "Velox",
                    modifier = Modifier
                        .size(26.dp)
                        .clip(CircleShape),
                )
                Spacer(Modifier.width(8.dp))
                Text(
                    text = api.server.name,
                    color = Color.White,
                    fontSize = 14.sp,
                    fontWeight = FontWeight.Bold,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                )
            }
            Spacer(Modifier.weight(1f))
            IconButton(
                onClick = onOpenServers,
                modifier = Modifier
                    .size(38.dp)
                    .clip(CircleShape)
                    .background(Color(0x8812161E)),
            ) {
                Icon(Icons.Rounded.Dns, contentDescription = strings.servers, tint = Color.White, modifier = Modifier.size(19.dp))
            }
            Spacer(Modifier.width(8.dp))
            IconButton(
                onClick = onOpenSettings,
                modifier = Modifier
                    .size(38.dp)
                    .clip(CircleShape)
                    .background(Color(0x8812161E)),
            ) {
                Icon(Icons.Rounded.Settings, contentDescription = strings.settings, tint = Color.White, modifier = Modifier.size(20.dp))
            }
        }
    }
}

@Composable
private fun SectionTitle(title: String) {
    Text(
        text = title,
        color = Color.White,
        fontSize = 17.5.sp,
        fontWeight = FontWeight.Bold,
        modifier = Modifier.padding(horizontal = 16.dp, vertical = 10.dp),
    )
}

@Composable
private fun Top10Row(
    title: String,
    items: List<MediaItem>,
    api: MediaServerApi,
    showRating: Boolean,
    onOpenItem: (String) -> Unit,
) {
    SectionTitle(title)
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
