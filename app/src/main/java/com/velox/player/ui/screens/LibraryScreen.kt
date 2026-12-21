package com.velox.player.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.automirrored.rounded.Sort
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.FilterChip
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
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.velox.player.data.api.MediaServerApi
import com.velox.player.data.model.AppSettings
import com.velox.player.data.model.MediaItem
import com.velox.player.ui.VeloxMainViewModel
import com.velox.player.ui.components.VeloxExpressiveLoader
import com.velox.player.ui.components.VeloxPosterCard
import com.velox.player.ui.i18n.VeloxStrings
import com.velox.player.ui.theme.LocalVeloxAccent
import com.velox.player.ui.theme.VeloxColors

@Composable
fun LibraryScreen(
    api: MediaServerApi,
    vm: VeloxMainViewModel,
    settings: AppSettings,
    strings: VeloxStrings,
    viewId: String?,
    title: String,
    initialGenre: String?,
    initialStudio: String? = null,
    initialSortBy: String = "DateCreated",
    onBack: () -> Unit,
    onOpenItem: (String) -> Unit,
) {
    val accent = LocalVeloxAccent.current
    val serverId = api.server.id
    val studioFilter = initialStudio?.takeIf { it.isNotBlank() }
    var selectedGenre by remember(viewId, initialGenre) { mutableStateOf(initialGenre?.takeIf { it.isNotBlank() }) }
    var sortBy by remember(viewId, initialSortBy) { mutableStateOf(initialSortBy.ifBlank { "DateCreated" }) }
    var sortMenuOpen by remember { mutableStateOf(false) }

    var genres by remember(serverId, viewId) {
        mutableStateOf(vm.getCachedGenres(serverId, viewId).orEmpty())
    }
    var items by remember(serverId, viewId, selectedGenre, studioFilter, sortBy) {
        mutableStateOf(vm.getCachedLibrary(serverId, viewId, selectedGenre, sortBy, studioFilter).orEmpty())
    }
    var loading by remember(serverId, viewId, selectedGenre, studioFilter, sortBy) {
        mutableStateOf(vm.getCachedLibrary(serverId, viewId, selectedGenre, sortBy, studioFilter) == null)
    }

    LaunchedEffect(serverId, viewId) {
        val cachedG = vm.getCachedGenres(serverId, viewId)
        if (cachedG != null) {
            genres = cachedG
            return@LaunchedEffect
        }
        val fetched = runCatching { api.getGenres(viewId) }.getOrDefault(emptyList())
        vm.putCachedGenres(serverId, viewId, fetched)
        genres = fetched
    }

    LaunchedEffect(serverId, viewId, selectedGenre, studioFilter, sortBy) {
        val cached = vm.getCachedLibrary(serverId, viewId, selectedGenre, sortBy, studioFilter)
        if (cached != null) {
            items = cached
            loading = false
            return@LaunchedEffect
        }
        loading = true
        val fetched = runCatching {
            api.getLibraryItems(
                parentId = viewId,
                genre = selectedGenre,
                studio = studioFilter,
                sortBy = sortBy,
                sortOrder = if (sortBy == "SortName") "Ascending" else "Descending",
                limit = 120,
            )
        }.getOrDefault(emptyList())
        vm.putCachedLibrary(serverId, viewId, selectedGenre, sortBy, fetched, studioFilter)
        items = fetched
        loading = false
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
            IconButton(onClick = onBack) {
                Icon(Icons.AutoMirrored.Rounded.ArrowBack, contentDescription = null, tint = Color.White)
            }
            Text(
                text = selectedGenre?.let { "$title • $it" } ?: title,
                color = Color.White,
                fontSize = 19.sp,
                fontWeight = FontWeight.Bold,
                modifier = Modifier.weight(1f),
            )
            Box {
                IconButton(onClick = { sortMenuOpen = true }) {
                    Icon(Icons.AutoMirrored.Rounded.Sort, contentDescription = null, tint = Color.White)
                }
                DropdownMenu(
                    expanded = sortMenuOpen,
                    onDismissRequest = { sortMenuOpen = false },
                    containerColor = VeloxColors.Elevated,
                ) {
                    val sortOptions = listOf(
                        "DateCreated" to if (strings.isThai) "เพิ่มล่าสุด" else "Recently Added",
                        "PlayCount,CommunityRating,DateCreated" to if (strings.isThai) "ยอดนิยม" else "Popular",
                        "CommunityRating" to if (strings.isThai) "คะแนนสูงสุด" else "Top Rated",
                        "ProductionYear" to if (strings.isThai) "ปีที่ฉาย" else "Release Year",
                        "SortName" to if (strings.isThai) "ชื่อเรื่อง (ก-ฮ)" else "Title (A-Z)",
                    )
                    sortOptions.forEach { (key, label) ->
                        DropdownMenuItem(
                            text = { Text(label, color = if (sortBy == key) accent else Color.White) },
                            onClick = {
                                sortBy = key
                                sortMenuOpen = false
                            },
                        )
                    }
                }
            }
        }

        if (genres.isNotEmpty()) {
            LazyRow(
                contentPadding = PaddingValues(horizontal = 16.dp, vertical = 4.dp),
                horizontalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                item {
                    FilterChip(
                        selected = selectedGenre == null,
                        onClick = { selectedGenre = null },
                        label = { Text(strings.allGenres) },
                    )
                }
                items(genres) { g ->
                    FilterChip(
                        selected = selectedGenre == g,
                        onClick = { selectedGenre = if (selectedGenre == g) null else g },
                        label = { Text(g) },
                    )
                }
            }
        }

        if (loading) {
            Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                VeloxExpressiveLoader()
            }
        } else if (items.isEmpty()) {
            Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                Text(strings.noData, color = VeloxColors.Muted)
            }
        } else {
            LazyVerticalGrid(
                columns = GridCells.Fixed(3),
                contentPadding = PaddingValues(start = 16.dp, end = 16.dp, top = 8.dp, bottom = 36.dp),
                horizontalArrangement = Arrangement.spacedBy(10.dp),
                verticalArrangement = Arrangement.spacedBy(14.dp),
            ) {
                items(items, key = { it.id }) { item ->
                    VeloxPosterCard(
                        item = item,
                        api = api,
                        showRating = settings.showRatingOnPoster,
                        width = 120.dp,
                        blurRating = settings.blurRating,
                        blurRadius = settings.blurRadius,
                    ) {
                        onOpenItem(item.id)
                    }
                }
            }
        }
    }
}
