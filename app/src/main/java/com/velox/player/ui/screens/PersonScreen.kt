package com.velox.player.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.outlined.FavoriteBorder
import androidx.compose.material.icons.rounded.Favorite
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil3.compose.AsyncImage
import com.velox.player.data.api.MediaServerApi
import com.velox.player.data.model.AppSettings
import com.velox.player.data.model.MediaItem
import com.velox.player.ui.components.VeloxExpressiveLoader
import com.velox.player.ui.components.VeloxPosterCard
import com.velox.player.ui.i18n.VeloxStrings
import com.velox.player.ui.theme.VeloxColors
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.launch

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun PersonScreen(
    personId: String,
    initialName: String,
    api: MediaServerApi,
    settings: AppSettings,
    strings: VeloxStrings,
    onBack: () -> Unit,
    onOpenItem: (String) -> Unit,
) {
    val scope = rememberCoroutineScope()
    var loading by remember(personId) { mutableStateOf(true) }
    var person by remember(personId) { mutableStateOf<MediaItem?>(null) }
    var movies by remember(personId) { mutableStateOf<List<MediaItem>>(emptyList()) }
    var series by remember(personId) { mutableStateOf<List<MediaItem>>(emptyList()) }
    var episodes by remember(personId) { mutableStateOf<List<MediaItem>>(emptyList()) }
    var isFav by remember(personId) { mutableStateOf(false) }
    var expandBio by remember(personId) { mutableStateOf(false) }
    var sheetData by remember { mutableStateOf<Pair<String, List<MediaItem>>?>(null) }

    LaunchedEffect(personId) {
        loading = true
        runCatching {
            coroutineScope {
                val pDef = async { api.getPersonDetail(personId) }
                val wDef = async { api.getPersonWorks(personId) }
                val p = pDef.await()
                val (m, s, e) = wDef.await()
                person = p
                isFav = p.isFavorite
                movies = m
                series = s
                episodes = e
            }
        }
        loading = false
    }

    val scroll = rememberScrollState()
    val screenH = LocalConfiguration.current.screenHeightDp
    val heroH = (screenH * 0.54f).coerceIn(460f, 560f).dp
    val contentTop = (heroH.value * 0.50f).coerceIn(235f, 275f).dp
    val barAlpha = ((scroll.value - 380f) / 220f).coerceIn(0f, 1f)

    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(VeloxColors.Background),
    ) {
        if (loading) {
            Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                VeloxExpressiveLoader(dotSize = 10.dp)
            }
        } else {
            val p = person
            val portraitUrl = remember(p?.id, p?.primaryImageTag) {
                p?.let { api.buildImageUrl(it.id, "Primary", it.primaryImageTag, 900) }
            }
            // Layer 1: Yamby Full-Bleed Parallax Portrait
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(heroH)
                    .graphicsLayer {
                        translationY = -scroll.value * 0.28f
                        alpha = (1f - scroll.value / 950f).coerceIn(0.1f, 1f)
                    },
            ) {
                AsyncImage(
                    model = portraitUrl,
                    contentDescription = p?.name ?: initialName,
                    contentScale = ContentScale.Crop,
                    modifier = Modifier.fillMaxSize(),
                )
                Box(
                    modifier = Modifier
                        .fillMaxSize()
                        .background(
                            Brush.verticalGradient(
                                0f to Color(0x38000000),
                                0.52f to Color.Transparent,
                                0.82f to Color(0xCC0A0D12),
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
                    .padding(top = contentTop, bottom = 48.dp),
            ) {
                Column(modifier = Modifier.padding(horizontal = 16.dp)) {
                    Text(
                        text = p?.name?.ifBlank { initialName } ?: initialName,
                        color = Color.White,
                        fontSize = 30.sp,
                        fontWeight = FontWeight.ExtraBold,
                    )
                    if (p?.effectiveYear != null) {
                        Spacer(Modifier.height(4.dp))
                        Text(
                            text = "${p.effectiveYear}",
                            color = Color.White.copy(alpha = 0.82f),
                            fontSize = 14.sp,
                            fontWeight = FontWeight.SemiBold,
                        )
                    }
                    val bio = p?.overview?.trim().orEmpty()
                    if (bio.isNotEmpty()) {
                        Spacer(Modifier.height(12.dp))
                        Text(
                            text = bio,
                            color = Color.White.copy(alpha = 0.90f),
                            fontSize = 14.sp,
                            lineHeight = 20.sp,
                            maxLines = if (expandBio) Int.MAX_VALUE else 3,
                            overflow = TextOverflow.Ellipsis,
                            modifier = Modifier.clickable { expandBio = !expandBio },
                        )
                    }
                }

                Spacer(Modifier.height(22.dp))
                if (movies.isNotEmpty()) {
                    WorksRow(strings.movies, strings.more, movies, api, settings.showRatingOnPoster, onOpenItem) {
                        sheetData = strings.movies to movies
                    }
                }
                if (series.isNotEmpty()) {
                    WorksRow(strings.series, strings.more, series, api, settings.showRatingOnPoster, onOpenItem) {
                        sheetData = strings.series to series
                    }
                }
                if (episodes.isNotEmpty()) {
                    WorksRow(strings.episodes, strings.more, episodes, api, settings.showRatingOnPoster, onOpenItem) {
                        sheetData = strings.episodes to episodes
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
                text = person?.name ?: initialName,
                color = Color.White.copy(alpha = barAlpha),
                fontSize = 18.sp,
                fontWeight = FontWeight.Bold,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
                modifier = Modifier.weight(1f),
            )
            IconButton(
                onClick = {
                    val next = !isFav
                    isFav = next
                    scope.launch { runCatching { api.setFavorite(personId, next) } }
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

    val openSheet = sheetData
    if (openSheet != null) {
        ModalBottomSheet(
            onDismissRequest = { sheetData = null },
            containerColor = VeloxColors.Surface,
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .heightIn(max = 580.dp)
                    .padding(horizontal = 16.dp),
            ) {
                Text(
                    text = "${openSheet.first} (${openSheet.second.size})",
                    color = Color.White,
                    fontSize = 18.sp,
                    fontWeight = FontWeight.Bold,
                    modifier = Modifier.padding(bottom = 12.dp),
                )
                LazyVerticalGrid(
                    columns = GridCells.Fixed(3),
                    contentPadding = PaddingValues(bottom = 28.dp),
                    horizontalArrangement = Arrangement.spacedBy(10.dp),
                    verticalArrangement = Arrangement.spacedBy(14.dp),
                ) {
                    items(openSheet.second, key = { it.id }) { item ->
                        VeloxPosterCard(item = item, api = api, showRating = settings.showRatingOnPoster, width = 120.dp) {
                            sheetData = null
                            onOpenItem(item.id)
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun WorksRow(
    title: String,
    moreLabel: String,
    items: List<MediaItem>,
    api: MediaServerApi,
    showRating: Boolean,
    onOpenItem: (String) -> Unit,
    onViewAll: () -> Unit,
) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 16.dp, vertical = 8.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(
            text = title,
            color = Color.White,
            fontSize = 17.sp,
            fontWeight = FontWeight.Bold,
            modifier = Modifier.weight(1f),
        )
        Text(
            text = moreLabel,
            color = VeloxColors.SkyAccent,
            fontSize = 13.5.sp,
            fontWeight = FontWeight.SemiBold,
            modifier = Modifier
                .clickable(onClick = onViewAll)
                .padding(horizontal = 6.dp, vertical = 4.dp),
        )
    }
    LazyRow(
        contentPadding = PaddingValues(horizontal = 16.dp),
        horizontalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        items(items, key = { it.id }) { item ->
            VeloxPosterCard(item = item, api = api, showRating = showRating) { onOpenItem(item.id) }
        }
    }
    Spacer(Modifier.height(18.dp))
}
