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
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Dns
import androidx.compose.material.icons.rounded.Settings
import androidx.compose.material3.CircularProgressIndicator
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
import com.velox.player.ui.components.VeloxPosterCard
import com.velox.player.ui.components.bounceClickable
import com.velox.player.ui.i18n.VeloxStrings
import com.velox.player.ui.theme.VeloxColors
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope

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

    LazyColumn(
        modifier = Modifier
            .fillMaxSize()
            .background(VeloxColors.Background)
            .statusBarsPadding(),
        contentPadding = PaddingValues(bottom = 104.dp),
    ) {
        item {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 16.dp, vertical = 10.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Image(
                    painter = painterResource(R.drawable.velox_logo),
                    contentDescription = "Velox",
                    modifier = Modifier
                        .size(34.dp)
                        .clip(RoundedCornerShape(9.dp)),
                )
                Spacer(Modifier.width(10.dp))
                Column(modifier = Modifier.weight(1f)) {
                    Text(
                        text = api.server.name,
                        color = Color.White,
                        fontSize = 17.sp,
                        fontWeight = FontWeight.Bold,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                    )
                    Text(
                        text = "${api.server.serverType.label} • ${api.server.username}",
                        color = VeloxColors.Muted,
                        fontSize = 11.5.sp,
                    )
                }
                IconButton(onClick = onOpenServers) {
                    Icon(Icons.Rounded.Dns, contentDescription = strings.servers, tint = Color.White)
                }
                IconButton(onClick = onOpenSettings) {
                    Icon(Icons.Rounded.Settings, contentDescription = strings.settings, tint = Color.White)
                }
            }
        }

        if (loading) {
            item {
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(340.dp),
                    contentAlignment = Alignment.Center,
                ) {
                    CircularProgressIndicator(color = VeloxColors.SkyAccent)
                }
            }
            return@LazyColumn
        }

        if (resumeItems.isNotEmpty()) {
            item {
                SectionTitle(strings.continueWatching)
                LazyRow(
                    contentPadding = PaddingValues(horizontal = 16.dp),
                    horizontalArrangement = Arrangement.spacedBy(12.dp),
                ) {
                    items(resumeItems, key = { it.id }) { item ->
                        VeloxContinueCard(item = item, api = api) { onOpenItem(item.id) }
                    }
                }
                Spacer(Modifier.height(20.dp))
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
                                .width(152.dp)
                                .height(86.dp)
                                .clip(RoundedCornerShape(12.dp))
                                .background(VeloxColors.Elevated)
                                .border(0.8.dp, VeloxColors.CardBorder, RoundedCornerShape(12.dp))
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
                                            0f to Color(0x30000000),
                                            1f to Color(0xC8000000),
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
                Spacer(Modifier.height(22.dp))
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
                Spacer(Modifier.height(22.dp))
            }
        }

        if (topMovies.isNotEmpty()) {
            item {
                Top10Row(
                    title = strings.topMovies,
                    items = topMovies,
                    api = api,
                    showRating = settings.showRatingOnPoster,
                    onOpenItem = onOpenItem,
                )
                Spacer(Modifier.height(22.dp))
            }
        }

        if (topSeries.isNotEmpty()) {
            item {
                Top10Row(
                    title = strings.topSeries,
                    items = topSeries,
                    api = api,
                    showRating = settings.showRatingOnPoster,
                    onOpenItem = onOpenItem,
                )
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
