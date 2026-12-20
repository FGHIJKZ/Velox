package com.velox.player.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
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
import com.velox.player.ui.components.VeloxExpressiveLoader
import com.velox.player.ui.components.VeloxPosterCard
import com.velox.player.ui.i18n.VeloxStrings
import com.velox.player.ui.theme.VeloxColors

@Composable
fun FavoritesScreen(
    api: MediaServerApi,
    settings: AppSettings,
    strings: VeloxStrings,
    onOpenItem: (String) -> Unit,
    onOpenPerson: (String, String) -> Unit,
) {
    var items by remember(api.server.id) { mutableStateOf<List<MediaItem>>(emptyList()) }
    var loading by remember(api.server.id) { mutableStateOf(true) }

    LaunchedEffect(api.server.id) {
        loading = true
        items = runCatching { api.getFavorites() }.getOrDefault(emptyList())
        loading = false
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(VeloxColors.Background)
            .statusBarsPadding(),
    ) {
        Text(
            text = strings.favorites,
            color = Color.White,
            fontSize = 22.sp,
            fontWeight = FontWeight.Bold,
            modifier = Modifier.padding(horizontal = 16.dp, vertical = 14.dp),
        )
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
                contentPadding = PaddingValues(start = 16.dp, end = 16.dp, top = 4.dp, bottom = 104.dp),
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
                        if (item.type.equals("Person", true)) onOpenPerson(item.id, item.name)
                        else onOpenItem(item.id)
                    }
                }
            }
        }
    }
}
