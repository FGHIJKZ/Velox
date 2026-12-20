package com.velox.player.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.OutlinedTextField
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
import androidx.compose.ui.unit.dp
import com.velox.player.data.api.MediaServerApi
import com.velox.player.data.model.AppSettings
import com.velox.player.data.model.MediaItem
import com.velox.player.ui.components.VeloxExpressiveLoader
import com.velox.player.ui.components.VeloxPosterCard
import com.velox.player.ui.i18n.VeloxStrings
import com.velox.player.ui.theme.VeloxColors
import kotlinx.coroutines.delay

@Composable
fun SearchScreen(
    api: MediaServerApi,
    settings: AppSettings,
    strings: VeloxStrings,
    onOpenItem: (String) -> Unit,
    onOpenPerson: (String, String) -> Unit,
) {
    var query by remember { mutableStateOf("") }
    var results by remember { mutableStateOf<List<MediaItem>>(emptyList()) }
    var loading by remember { mutableStateOf(false) }

    LaunchedEffect(query) {
        if (query.trim().length < 2) {
            results = emptyList()
            return@LaunchedEffect
        }
        delay(320)
        loading = true
        results = runCatching { api.searchItems(query) }.getOrDefault(emptyList())
        loading = false
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(VeloxColors.Background)
            .statusBarsPadding()
            .padding(horizontal = 16.dp),
    ) {
        OutlinedTextField(
            value = query,
            onValueChange = { query = it },
            placeholder = { Text(if (strings.isThai) "ค้นหาหนัง ซีรีส์ หรือนักแสดง..." else "Search movies, series, people...") },
            leadingIcon = { Icon(Icons.Rounded.Search, contentDescription = null, tint = VeloxColors.Muted) },
            trailingIcon = {
                if (query.isNotEmpty()) {
                    IconButton(onClick = { query = "" }) {
                        Icon(Icons.Rounded.Close, contentDescription = null, tint = VeloxColors.Muted)
                    }
                }
            },
            singleLine = true,
            shape = RoundedCornerShape(999.dp),
            modifier = Modifier
                .fillMaxWidth()
                .padding(vertical = 12.dp),
        )

        if (loading) {
            Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                VeloxExpressiveLoader()
            }
        } else if (results.isEmpty() && query.trim().length >= 2) {
            Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                Text(strings.noData, color = VeloxColors.Muted)
            }
        } else {
            LazyVerticalGrid(
                columns = GridCells.Fixed(3),
                contentPadding = PaddingValues(top = 8.dp, bottom = 104.dp),
                horizontalArrangement = Arrangement.spacedBy(10.dp),
                verticalArrangement = Arrangement.spacedBy(14.dp),
            ) {
                items(results, key = { it.id }) { item ->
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
