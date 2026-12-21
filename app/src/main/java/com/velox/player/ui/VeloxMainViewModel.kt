package com.velox.player.ui

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.velox.player.data.api.MediaServerApi
import com.velox.player.data.model.MediaItem
import kotlinx.coroutines.Job
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

data class HomeUiState(
    val serverId: String = "",
    val loaded: Boolean = false,
    val loading: Boolean = false,
    val refreshing: Boolean = false,
    val heroItems: List<MediaItem> = emptyList(),
    val resumeItems: List<MediaItem> = emptyList(),
    val allViews: List<MediaItem> = emptyList(),
    val latest: List<MediaItem> = emptyList(),
    val libraryRowsById: Map<String, List<MediaItem>> = emptyMap(),
    val weeklyTop10: List<MediaItem> = emptyList(),
)

data class FavoritesUiState(
    val serverId: String = "",
    val loaded: Boolean = false,
    val loading: Boolean = false,
    val items: List<MediaItem> = emptyList(),
)

/**
 * Process-scoped UI cache above NavHost so returning from Detail/Settings/Library
 * or switching bottom tabs renders immediately with zero spinner reload.
 */
class VeloxMainViewModel : ViewModel() {
    var homeState by mutableStateOf(HomeUiState())
        private set

    var favoritesState by mutableStateOf(FavoritesUiState())
        private set

    var searchServerId by mutableStateOf("")
        private set
    var searchQuery by mutableStateOf("")
        private set
    var searchResults by mutableStateOf<List<MediaItem>>(emptyList())
        private set
    var searchLoading by mutableStateOf(false)
        private set

    private var homeJob: Job? = null
    private var realtimeJob: Job? = null
    private var favoritesJob: Job? = null
    private var searchJob: Job? = null
    private val libraryLoadingIds = HashSet<String>()

    private val libraryCache = object : LinkedHashMap<String, List<MediaItem>>(24, 0.75f, true) {
        override fun removeEldestEntry(eldest: MutableMap.MutableEntry<String, List<MediaItem>>?): Boolean =
            size > 24
    }
    private val genresCache = HashMap<String, List<String>>()

    fun ensureHomeLoaded(
        api: MediaServerApi,
        hiddenIds: Set<String>,
        force: Boolean = false,
        onReady: () -> Unit = {},
    ) {
        val serverId = api.server.id
        if (!force && homeState.loaded && homeState.serverId == serverId) {
            onReady()
            return
        }
        homeJob?.cancel()
        val keepExisting = force && homeState.loaded && homeState.serverId == serverId
        homeState = if (keepExisting) {
            homeState.copy(refreshing = true)
        } else {
            HomeUiState(serverId = serverId, loading = true)
        }

        homeJob = viewModelScope.launch {
            runCatching {
                coroutineScope {
                    val h = async { runCatching { api.getHeroBannerItems(8) }.getOrDefault(emptyList()) }
                    val r = async { runCatching { api.getResumeItems() }.getOrDefault(emptyList()) }
                    val v = async { runCatching { api.getViews() }.getOrDefault(emptyList()) }
                    val l = async { runCatching { api.getLatestItems() }.getOrDefault(emptyList()) }

                    val fetchedViews = v.await()
                    val fetchedLatest = l.await()
                    val fetchedHero = h.await()
                    val fetchedResume = r.await()

                    homeState = homeState.copy(
                        serverId = serverId,
                        loaded = true,
                        loading = false,
                        allViews = fetchedViews,
                        resumeItems = fetchedResume,
                        latest = fetchedLatest,
                        heroItems = fetchedHero.ifEmpty {
                            fetchedLatest.filter { it.backdropImageTag != null }.take(6)
                        },
                    )
                    onReady()

                    val topDef = async { runCatching { api.getWeeklyTop10(10) }.getOrDefault(emptyList()) }
                    val perLibDef = fetchedViews.filterNot { it.id in hiddenIds }.take(8).map { lib ->
                        async {
                            val libItems = runCatching { api.getLatestItems(parentId = lib.id, limit = 15) }
                                .getOrDefault(emptyList())
                            lib.id to libItems
                        }
                    }
                    val fetchedTop = topDef.await()
                    val fetchedRows = perLibDef.awaitAll().toMap()
                    homeState = homeState.copy(
                        weeklyTop10 = fetchedTop,
                        libraryRowsById = if (keepExisting) homeState.libraryRowsById + fetchedRows else fetchedRows,
                        refreshing = false,
                    )
                }
            }.onFailure {
                homeState = homeState.copy(loading = false, refreshing = false)
                onReady()
            }
        }
    }

    /** Silently refreshes Continue Watching and Weekly Top 10 without resetting scroll or showing loaders. */
    fun refreshRealtimeRows(api: MediaServerApi) {
        if (!homeState.loaded || homeState.serverId != api.server.id || homeState.loading) return
        realtimeJob?.cancel()
        val serverId = api.server.id
        realtimeJob = viewModelScope.launch {
            coroutineScope {
                val r = async { runCatching { api.getResumeItems() }.getOrNull() }
                val t = async { runCatching { api.getWeeklyTop10(10) }.getOrNull() }
                val newResume = r.await()
                val newTop = t.await()
                if (homeState.serverId == serverId) {
                    homeState = homeState.copy(
                        resumeItems = newResume ?: homeState.resumeItems,
                        weeklyTop10 = newTop ?: homeState.weeklyTop10,
                    )
                }
            }
        }
    }

    fun ensureLibraryRowLoaded(api: MediaServerApi, lib: MediaItem) {
        val serverId = api.server.id
        if (homeState.serverId != serverId || lib.id in homeState.libraryRowsById) return
        val lockKey = "$serverId:${lib.id}"
        if (!libraryLoadingIds.add(lockKey)) return
        viewModelScope.launch {
            try {
                val items = runCatching { api.getLatestItems(parentId = lib.id, limit = 15) }
                    .getOrDefault(emptyList())
                if (homeState.serverId == serverId) {
                    homeState = homeState.copy(libraryRowsById = homeState.libraryRowsById + (lib.id to items))
                }
            } finally {
                libraryLoadingIds.remove(lockKey)
            }
        }
    }

    fun ensureFavoritesLoaded(api: MediaServerApi, force: Boolean = false) {
        val serverId = api.server.id
        val sameServerLoaded = favoritesState.loaded && favoritesState.serverId == serverId
        if (!force && sameServerLoaded) {
            // Silent refresh in background so heart changes sync without blanking screen
            favoritesJob?.cancel()
            favoritesJob = viewModelScope.launch {
                val fresh = runCatching { api.getFavorites() }.getOrNull()
                if (fresh != null && favoritesState.serverId == serverId) {
                    favoritesState = favoritesState.copy(items = fresh)
                }
            }
            return
        }
        favoritesJob?.cancel()
        favoritesState = FavoritesUiState(serverId = serverId, loaded = false, loading = true)
        favoritesJob = viewModelScope.launch {
            val fetched = runCatching { api.getFavorites() }.getOrDefault(emptyList())
            if (favoritesState.serverId == serverId) {
                favoritesState = FavoritesUiState(serverId = serverId, loaded = true, loading = false, items = fetched)
            }
        }
    }

    fun ensureSearchServer(serverId: String) {
        if (searchServerId != serverId) {
            searchJob?.cancel()
            searchServerId = serverId
            searchQuery = ""
            searchResults = emptyList()
            searchLoading = false
        }
    }

    fun updateSearchQuery(api: MediaServerApi, query: String) {
        val serverId = api.server.id
        if (searchServerId != serverId) {
            searchServerId = serverId
        }
        searchQuery = query
        searchJob?.cancel()
        if (query.trim().length < 2) {
            searchResults = emptyList()
            searchLoading = false
            return
        }
        searchJob = viewModelScope.launch {
            delay(320)
            searchLoading = true
            val found = runCatching { api.searchItems(query) }.getOrDefault(emptyList())
            if (searchServerId == serverId && searchQuery == query) {
                searchResults = found
                searchLoading = false
            }
        }
    }

    private fun libKey(serverId: String, viewId: String?, genre: String?, studio: String?, sortBy: String): String =
        "$serverId|${viewId.orEmpty()}|${genre.orEmpty()}|${studio.orEmpty()}|$sortBy"

    fun getCachedLibrary(serverId: String, viewId: String?, genre: String?, sortBy: String, studio: String? = null): List<MediaItem>? =
        synchronized(libraryCache) { libraryCache[libKey(serverId, viewId, genre, studio, sortBy)] }

    fun putCachedLibrary(serverId: String, viewId: String?, genre: String?, sortBy: String, items: List<MediaItem>, studio: String? = null) {
        synchronized(libraryCache) { libraryCache[libKey(serverId, viewId, genre, studio, sortBy)] = items }
    }

    fun getCachedGenres(serverId: String, viewId: String?): List<String>? =
        genresCache["$serverId|${viewId.orEmpty()}"]

    fun putCachedGenres(serverId: String, viewId: String?, genres: List<String>) {
        genresCache["$serverId|${viewId.orEmpty()}"] = genres
    }
}
