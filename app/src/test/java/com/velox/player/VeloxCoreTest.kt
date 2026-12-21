package com.velox.player

import com.velox.player.data.api.deduplicateItems
import com.velox.player.data.model.AppSettings
import com.velox.player.data.model.MediaItem
import com.velox.player.data.model.MediaSource
import com.velox.player.data.model.MediaStream
import com.velox.player.data.model.PlayerEngine
import com.velox.player.data.model.ServerProfile
import com.velox.player.data.model.ServerType
import com.velox.player.data.model.VeloxBackupPayload
import com.velox.player.data.model.normalizeServerUrl
import com.velox.player.ui.i18n.formatYambyTrackLabels
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class VeloxCoreTest {
    @Test
    fun normalizeServerUrlAddsSchemeAndTrimsSlash() {
        assertEquals("http://192.168.1.5:8096", normalizeServerUrl(" 192.168.1.5:8096/ "))
        assertEquals("https://emby.demo.com", normalizeServerUrl("https://emby.demo.com///"))
    }

    @Test
    fun deduplicateItemsMergesDuplicateMoviesByTmdb() {
        val m1 = MediaItem(id = "a", name = "Dune 4K", type = "Movie", providerIds = mapOf("Tmdb" to "438631"))
        val m2 = MediaItem(id = "b", name = "Dune 1080p", type = "Movie", providerIds = mapOf("tmdb" to "438631"))
        val merged = deduplicateItems(listOf(m1, m2))
        assertEquals(1, merged.size)
        assertEquals(listOf("a", "b"), merged.first().alternateItemIds)
    }

    @Test
    fun yambyTrackLabelsLocalizeThaiAndCodec() {
        val (pri, sec) = formatYambyTrackLabels("tha", "Thai", "application/x-subrip", true)
        assertEquals("ไทย (subrip)", pri)
        assertEquals("Thai", sec)
    }

    @Test
    fun appSettingsAndBackupPayloadRoundTripAndEmptyDecode() {
        val json = Json {
            ignoreUnknownKeys = true
            encodeDefaults = true
        }
        val emptySettings = json.decodeFromString<AppSettings>("{}")
        assertEquals("sky", emptySettings.themeId)
        assertEquals(400, emptySettings.imageCacheLimitMb)
        assertEquals(PlayerEngine.MPV, emptySettings.defaultEngine)
        assertTrue(emptySettings.homeFloat)
        assertFalse(emptySettings.mpvDebugStats)

        val customSettings = emptySettings.copy(
            themeId = "emerald",
            themeModeNight = "system",
            imageCacheLimitMb = 1000,
            blurRating = "R,NC-17",
            blurRadius = 24f,
            gestureLeft = "volume",
            doucliRight = "pause",
            rewindSeconds = 15,
            forwardSeconds = 20,
            behaviorGoHome = "pip",
            preferredAudioLang = "eng",
            defaultEngine = PlayerEngine.EXO,
            mpvHwdec = "mediacodec-copy",
            mpvDeband = true,
            screenshotPause = true,
            screenshotShare = true,
            screenshotCut = false,
            subColorHex = 0xFFFFE066L,
        )
        val payload = VeloxBackupPayload(
            version = 1,
            settings = customSettings,
            servers = listOf(
                ServerProfile(
                    id = "srv-1",
                    name = "Home Emby",
                    baseUrl = "https://emby.example.com",
                    serverType = ServerType.EMBY,
                    userId = "u1",
                    username = "tester",
                    accessToken = "tok123",
                ),
            ),
        )
        val encoded = json.encodeToString(payload)
        val decoded = json.decodeFromString<VeloxBackupPayload>(encoded)
        assertEquals(payload, decoded)

        val emptyPayload = json.decodeFromString<VeloxBackupPayload>("{}")
        assertEquals(1, emptyPayload.version)
        assertEquals(emptySettings, emptyPayload.settings)
        assertTrue(emptyPayload.servers.isEmpty())
    }

    @Test
    fun serverProfileHiddenLibrariesRoundTripAndLegacyDecode() {
        val json = Json { ignoreUnknownKeys = true; encodeDefaults = true }
        val srv = ServerProfile(
            id = "s1",
            name = "Emby Main",
            baseUrl = "https://emby.local",
            serverType = ServerType.EMBY,
            userId = "u1",
            username = "admin",
            accessToken = "tok",
            hiddenLibraryIds = setOf("lib-live", "lib-music"),
        )
        val encoded = json.encodeToString(srv)
        val decoded = json.decodeFromString<ServerProfile>(encoded)
        assertEquals(setOf("lib-live", "lib-music"), decoded.hiddenLibraryIds)

        val legacyJson = """{"id":"s2","name":"Old","baseUrl":"http://x","userId":"u","username":"a","accessToken":"t"}"""
        val legacy = json.decodeFromString<ServerProfile>(legacyJson)
        assertTrue(legacy.hiddenLibraryIds.isEmpty())
    }

    @Test
    fun mediaItemResolutionBadgeMapsHeights() {
        fun itemWithHeight(h: Int?) = MediaItem(
            id = "i1",
            name = "Sample",
            type = "Movie",
            mediaSources = if (h == null) emptyList() else listOf(
                MediaSource(
                    id = "ms1",
                    mediaStreams = listOf(MediaStream(index = 0, type = "Video", height = h)),
                ),
            ),
        )
        assertEquals("4K", itemWithHeight(2160).resolutionBadge)
        assertEquals("1080p", itemWithHeight(1080).resolutionBadge)
        assertEquals("720p", itemWithHeight(720).resolutionBadge)
        assertEquals("480p", itemWithHeight(480).resolutionBadge)
        assertNull(itemWithHeight(null).resolutionBadge)
    }
}
