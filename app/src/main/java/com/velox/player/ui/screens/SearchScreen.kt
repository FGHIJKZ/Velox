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
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import com.velox.player.data.api.MediaServerApi
import com.velox.player.data.model.AppSettings
import com.velox.player.ui.VeloxMainViewModel
import com.velox.player.ui.components.VeloxExpressiveLoader
import com.velox.player.ui.components.VeloxPosterCard
import com.velox.player.ui.i18n.VeloxStrings
import com.velox.player.ui.theme.VeloxColors

@Composable
fun SearchScreen(
    api: MediaServerApi,
    vm: VeloxMainViewModel,
    settings: AppSettings,
    strings: VeloxStrings,
    onOpenItem: (String) -> Unit,
    onOpenPerson: (String, String) -> Unit,
) {
    LaunchedEffect(api.server.id) {
        vm.ensureSearchServer(api.server.id)
    }

    val query = if (vm.searchServerId == api.server.id) vm.searchQuery else ""
    val results = if (vm.searchServerId == api.server.id) vm.searchResults else emptyList()
    val loading = vm.searchServerId == api.server.id && vm.searchLoading

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(VeloxColors.Background)
            .statusBarsPadding()
            .padding(horizontal = 16.dp),
    ) {
        OutlinedTextField(
            value = query,
            onValueChange = { vm.updateSearchQuery(api, it) },
            placeholder = { Text(if (strings.isThai) "ค้นหาหนัง ซีรีส์ หรือนักแสดง..." else "Search movies, series, people...") },
            leadingIcon = { Icon(Icons.Rounded.Search, contentDescription = null, tint = VeloxColors.Muted) },
            trailingIcon = {
                if (query.isNotEmpty()) {
                    IconButton(onClick = { vm.updateSearchQuery(api, "") }) {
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
