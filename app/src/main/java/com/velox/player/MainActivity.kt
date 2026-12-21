package com.velox.player

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.animation.core.CubicBezierEasing
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInHorizontally
import androidx.compose.animation.slideOutHorizontally
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import androidx.lifecycle.compose.LocalLifecycleOwner
import androidx.lifecycle.viewmodel.compose.viewModel
import kotlinx.coroutines.launch
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.navigation.NavType
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import androidx.navigation.compose.rememberNavController
import androidx.navigation.navArgument
import com.velox.player.data.api.MediaServerApi
import com.velox.player.data.model.AppSettings
import com.velox.player.data.model.MediaItem
import com.velox.player.data.model.PlayerEngine
import com.velox.player.data.model.UpdateInfo
import com.velox.player.data.storage.VeloxPrefs
import com.velox.player.player.PlayerActivity
import com.velox.player.ui.VeloxMainViewModel
import com.velox.player.ui.components.VeloxFloatingNavBar
import com.velox.player.ui.components.VeloxSplashOverlay
import com.velox.player.ui.components.VeloxUpdateDialog
import com.velox.player.ui.i18n.VeloxStrings
import com.velox.player.ui.screens.DetailScreen
import com.velox.player.ui.screens.FavoritesScreen
import com.velox.player.ui.screens.HomeScreen
import com.velox.player.ui.screens.LibraryScreen
import com.velox.player.ui.screens.PersonScreen
import com.velox.player.ui.screens.SearchScreen
import com.velox.player.ui.screens.ServersScreen
import com.velox.player.ui.screens.SettingsScreen
import com.velox.player.ui.theme.VeloxColors
import com.velox.player.ui.theme.VeloxTheme

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        enableEdgeToEdge(
            statusBarStyle = SystemBarStyle.dark(android.graphics.Color.TRANSPARENT),
            navigationBarStyle = SystemBarStyle.dark(android.graphics.Color.TRANSPARENT),
        )
        super.onCreate(savedInstanceState)
        enableHighRefreshRate()

        val prefs = (application as VeloxApp).prefs
        setContent {
            val settings by prefs.settingsFlow.collectAsState(initial = AppSettings())
            VeloxTheme(settings = settings) {
                VeloxRootApp(
                    prefs = prefs,
                    settings = settings,
                    onLaunchPlayer = { item, sourceId, engine, startMs, audioLang, subLang ->
                        val intent = Intent(this, PlayerActivity::class.java).apply {
                            putExtra(PlayerActivity.EXTRA_ITEM_ID, item.id)
                            putExtra(
                                PlayerActivity.EXTRA_TITLE,
                                if (item.isEpisode && !item.seriesName.isNullOrBlank()) {
                                    "${item.seriesName} • ${item.episodeCode} : ${item.name}"
                                } else item.name,
                            )
                            putExtra(PlayerActivity.EXTRA_SOURCE_ID, sourceId ?: "")
                            putExtra(PlayerActivity.EXTRA_ENGINE, engine.name)
                            putExtra(PlayerActivity.EXTRA_START_MS, startMs)
                            putExtra(PlayerActivity.EXTRA_SERIES_ID, item.seriesId ?: "")
                            putExtra(PlayerActivity.EXTRA_SEASON_ID, item.seasonId ?: "")
                            putExtra(PlayerActivity.EXTRA_AUDIO_LANG, audioLang ?: "")
                            putExtra(PlayerActivity.EXTRA_SUB_LANG, subLang ?: "")
                        }
                        startActivity(intent)
                    },
                )
            }
        }
    }

    private fun enableHighRefreshRate() {
        runCatching {
            val disp = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) display else @Suppress("DEPRECATION") windowManager.defaultDisplay
            val best = disp?.supportedModes?.maxByOrNull { it.refreshRate }
            if (best != null) {
                val lp = window.attributes
                lp.preferredDisplayModeId = best.modeId
                window.attributes = lp
            }
        }
    }
}

@Composable
private fun VeloxRootApp(
    prefs: VeloxPrefs,
    settings: AppSettings,
    onLaunchPlayer: (MediaItem, String?, PlayerEngine, Long, String?, String?) -> Unit,
) {
    val scope = rememberCoroutineScope()
    val mainVm: VeloxMainViewModel = viewModel()
    val servers by prefs.serversFlow.collectAsState(initial = null)
    val strings = remember(settings.language) { VeloxStrings(settings.language == "th") }
    var splashDismissed by remember { mutableStateOf(false) }
    var homeReady by remember { mutableStateOf(false) }
    var hideNavOnScroll by remember { mutableStateOf(false) }
    var pendingUpdate by remember { mutableStateOf<UpdateInfo?>(null) }

    LaunchedEffect(Unit) {
        val loadedSettings = prefs.getSettings()
        if (loadedSettings.skipLaunchScreen) splashDismissed = true
        if (loadedSettings.autoCheckUpdate) {
            pendingUpdate = MediaServerApi.checkGitHubUpdate(BuildConfig.VERSION_CODE)
        }
    }

    val showSplash = !splashDismissed && !settings.skipLaunchScreen

    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(VeloxColors.Background),
    ) {
        val loadedServers = servers
        if (loadedServers != null) {
            val activeServer = loadedServers.firstOrNull { it.isActive } ?: loadedServers.firstOrNull()
            val api = remember(
                activeServer?.id,
                activeServer?.baseUrl,
                activeServer?.accessToken,
                activeServer?.serverType,
                settings.ignoreSslErrors,
            ) {
                activeServer?.let { MediaServerApi(it.copy(allowInsecureSsl = settings.ignoreSslErrors)) }
            }

            // Auto-correct previously misclassified Emby/Jellyfin serverType on startup without re-login
            LaunchedEffect(activeServer?.id, activeServer?.baseUrl) {
                if (activeServer != null && api != null) {
                    val detected = api.detectServerType()
                    if (detected != null && detected != activeServer.serverType) {
                        prefs.upsertServer(activeServer.copy(serverType = detected))
                    }
                }
            }

            if (api == null) {
                LaunchedEffect(Unit) { homeReady = true }
                ServersScreen(
                    servers = loadedServers,
                    prefs = prefs,
                    strings = strings,
                    canPop = false,
                    onBack = {},
                    onConnected = {},
                )
            } else {
                val nav = rememberNavController()
                var mainTab by remember { mutableIntStateOf(0) }
                val homeListState = remember(api.server.id) { LazyListState() }
                val lifecycleOwner = LocalLifecycleOwner.current
                val yambyEasing = remember { CubicBezierEasing(0.22f, 1f, 0.36f, 1f) }

                DisposableEffect(lifecycleOwner, api) {
                    val observer = LifecycleEventObserver { _, event ->
                        if (event == Lifecycle.Event.ON_RESUME) {
                            mainVm.refreshRealtimeRows(api)
                        }
                    }
                    lifecycleOwner.lifecycle.addObserver(observer)
                    onDispose { lifecycleOwner.lifecycle.removeObserver(observer) }
                }

                val animDur = if (settings.listAnimation) 340 else 0
                val popDur = if (settings.listAnimation) 280 else 0
                NavHost(
                    navController = nav,
                    startDestination = "main",
                    enterTransition = {
                        slideInHorizontally(tween(animDur, easing = yambyEasing)) { it }
                    },
                    exitTransition = {
                        slideOutHorizontally(tween(animDur, easing = yambyEasing)) { -it / 4 } + fadeOut(tween(animDur), targetAlpha = 0.72f)
                    },
                    popEnterTransition = {
                        slideInHorizontally(tween(popDur, easing = yambyEasing)) { -it / 4 } + fadeIn(tween(popDur), initialAlpha = 0.72f)
                    },
                    popExitTransition = {
                        slideOutHorizontally(tween(popDur, easing = yambyEasing)) { it }
                    },
                ) {
                    composable("main") {
                        Box(Modifier.fillMaxSize()) {
                            when (mainTab) {
                                0 -> HomeScreen(
                                    api = api,
                                    vm = mainVm,
                                    listState = homeListState,
                                    servers = loadedServers,
                                    hiddenLibraryIds = activeServer?.hiddenLibraryIds ?: emptySet(),
                                    settings = settings,
                                    strings = strings,
                                    onSwitchServer = { id ->
                                        scope.launch { prefs.setActiveServer(id) }
                                    },
                                    onToggleLibrary = { libId ->
                                        activeServer?.let { srv ->
                                            scope.launch { prefs.toggleHiddenLibrary(srv.id, libId) }
                                        }
                                    },
                                    onOpenServers = { nav.navigate("servers") },
                                    onOpenSettings = { nav.navigate("settings") },
                                    onOpenLibrary = { viewId, title ->
                                        nav.navigate("library?viewId=${Uri.encode(viewId)}&title=${Uri.encode(title)}&genre=&sortBy=DateCreated")
                                    },
                                    onOpenTop10All = {
                                        val topTitle = if (strings.isThai) "ยอดนิยมประจำสัปดาห์นี้" else "Weekly Popular"
                                        nav.navigate("library?viewId=&title=${Uri.encode(topTitle)}&genre=&sortBy=${Uri.encode("PlayCount,CommunityRating,DateCreated")}")
                                    },
                                    onOpenItem = { id -> nav.navigate("detail/${Uri.encode(id)}") },
                                    onScrollDownChanged = { hideNavOnScroll = it },
                                    onReady = { homeReady = true },
                                )
                                1 -> SearchScreen(
                                    api = api,
                                    vm = mainVm,
                                    settings = settings,
                                    strings = strings,
                                    onOpenItem = { id -> nav.navigate("detail/${Uri.encode(id)}") },
                                    onOpenPerson = { id, name -> nav.navigate("person/${Uri.encode(id)}/${Uri.encode(name)}") },
                                )
                                else -> FavoritesScreen(
                                    api = api,
                                    vm = mainVm,
                                    settings = settings,
                                    strings = strings,
                                    onOpenItem = { id -> nav.navigate("detail/${Uri.encode(id)}") },
                                    onOpenPerson = { id, name -> nav.navigate("person/${Uri.encode(id)}/${Uri.encode(name)}") },
                                )
                            }
                            VeloxFloatingNavBar(
                                selectedIndex = mainTab,
                                onSelect = {
                                    hideNavOnScroll = false
                                    mainTab = it
                                },
                                floating = settings.homeFloat,
                                hidden = settings.homeFloatHide && hideNavOnScroll && mainTab == 0,
                                modifier = Modifier.align(Alignment.BottomCenter),
                            )
                        }
                    }

                    composable("servers") {
                        ServersScreen(
                            servers = loadedServers,
                            prefs = prefs,
                            strings = strings,
                            canPop = true,
                            onBack = { nav.popBackStack() },
                            onConnected = { nav.popBackStack() },
                        )
                    }

                    composable("settings") {
                        SettingsScreen(
                            settings = settings,
                            prefs = prefs,
                            strings = strings,
                            onOpenServers = { nav.navigate("servers") },
                            onBack = { nav.popBackStack() },
                        )
                    }

                    composable(
                        route = "library?viewId={viewId}&title={title}&genre={genre}&studio={studio}&sortBy={sortBy}",
                        arguments = listOf(
                            navArgument("viewId") { type = NavType.StringType; defaultValue = "" },
                            navArgument("title") { type = NavType.StringType; defaultValue = "Library" },
                            navArgument("genre") { type = NavType.StringType; defaultValue = "" },
                            navArgument("studio") { type = NavType.StringType; defaultValue = "" },
                            navArgument("sortBy") { type = NavType.StringType; defaultValue = "DateCreated" },
                        ),
                    ) { entry ->
                        val viewId = entry.arguments?.getString("viewId")?.takeIf { it.isNotBlank() }
                        val title = entry.arguments?.getString("title")?.takeIf { it.isNotBlank() } ?: strings.library
                        val genre = entry.arguments?.getString("genre")?.takeIf { it.isNotBlank() }
                        val studio = entry.arguments?.getString("studio")?.takeIf { it.isNotBlank() }
                        val sortBy = entry.arguments?.getString("sortBy")?.takeIf { it.isNotBlank() } ?: "DateCreated"
                        LibraryScreen(
                            api = api,
                            vm = mainVm,
                            settings = settings,
                            strings = strings,
                            viewId = viewId,
                            title = title,
                            initialGenre = genre,
                            initialStudio = studio,
                            initialSortBy = sortBy,
                            onBack = { nav.popBackStack() },
                            onOpenItem = { id -> nav.navigate("detail/${Uri.encode(id)}") },
                        )
                    }

                    composable(
                        route = "detail/{itemId}",
                        arguments = listOf(navArgument("itemId") { type = NavType.StringType }),
                    ) { entry ->
                        val itemId = entry.arguments?.getString("itemId").orEmpty()
                        var detailHideNav by remember(itemId) { mutableStateOf(false) }
                        Box(Modifier.fillMaxSize()) {
                            DetailScreen(
                                itemId = itemId,
                                api = api,
                                settings = settings,
                                strings = strings,
                                onBack = { nav.popBackStack() },
                                onOpenItem = { id -> nav.navigate("detail/${Uri.encode(id)}") },
                                onOpenPerson = { id, name -> nav.navigate("person/${Uri.encode(id)}/${Uri.encode(name)}") },
                                onOpenGenre = { g ->
                                    nav.navigate("library?viewId=&title=${Uri.encode(strings.library)}&genre=${Uri.encode(g)}&studio=&sortBy=DateCreated")
                                },
                                onOpenStudio = { s ->
                                    nav.navigate("library?viewId=&title=${Uri.encode(s)}&genre=&studio=${Uri.encode(s)}&sortBy=DateCreated")
                                },
                                onScrollDownChanged = { detailHideNav = it },
                                onPlay = onLaunchPlayer,
                            )
                            VeloxFloatingNavBar(
                                selectedIndex = mainTab,
                                onSelect = { tab ->
                                    hideNavOnScroll = false
                                    mainTab = tab
                                    nav.popBackStack("main", inclusive = false)
                                },
                                floating = settings.homeFloat,
                                hidden = settings.homeFloatHide && detailHideNav,
                                modifier = Modifier.align(Alignment.BottomCenter),
                            )
                        }
                    }

                    composable(
                        route = "person/{personId}/{name}",
                        arguments = listOf(
                            navArgument("personId") { type = NavType.StringType },
                            navArgument("name") { type = NavType.StringType },
                        ),
                    ) { entry ->
                        val pid = entry.arguments?.getString("personId").orEmpty()
                        val name = entry.arguments?.getString("name").orEmpty()
                        PersonScreen(
                            personId = pid,
                            initialName = name,
                            api = api,
                            settings = settings,
                            strings = strings,
                            onBack = { nav.popBackStack() },
                            onOpenItem = { id -> nav.navigate("detail/${Uri.encode(id)}") },
                        )
                    }
                }
            }
        }

        // Classic v1.7.0 Splash waiting smoothly for Home data before zoom-fading out
        VeloxSplashOverlay(
            visible = showSplash,
            isReady = homeReady,
            onFinished = { splashDismissed = true },
        )

        val updateToShow = pendingUpdate
        if (updateToShow != null && !showSplash) {
            VeloxUpdateDialog(
                update = updateToShow,
                strings = strings,
                onDismiss = { pendingUpdate = null },
            )
        }
    }
}
