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
import com.velox.player.ui.screens.formatEmbyDateTime
import com.velox.player.ui.screens.formatStreamBitrate
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.ZoneId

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
        assertTrue(emptySettings.homeFloatHide)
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
    fun shortBadgePrefersServerDisplayTitleAndDetectsScope4KByWidth() {
        val withDisplayTitle = MediaSource(
            mediaStreams = listOf(
                MediaStream(type = "Video", codec = "h264", width = 3840, height = 1608, displayTitle = "4K H264"),
            ),
        )
        assertEquals("4K H264", withDisplayTitle.shortBadge)

        val scope4KFallback = MediaSource(
            mediaStreams = listOf(
                MediaStream(type = "Video", codec = "hevc", width = 3840, height = 1600, displayTitle = null),
            ),
        )
        assertEquals("4K HEVC", scope4KFallback.shortBadge)

        val fhdFallback = MediaSource(
            mediaStreams = listOf(
                MediaStream(type = "Video", codec = "h264", width = 1920, height = 804, displayTitle = null),
            ),
        )
        assertEquals("1080p H264", fhdFallback.shortBadge)
    }

    @Test
    fun formatEmbyDateTimeConvertsUtcToLocalTimezone() {
        val bangkok = ZoneId.of("Asia/Bangkok")
        assertEquals(
            "2024/12/29 17:28",
            formatEmbyDateTime("2024-12-29T10:28:15.0000000Z", bangkok),
        )
        assertEquals(
            "2024/12/29 17:28",
            formatEmbyDateTime("2024-12-29T10:28:15+00:00", bangkok),
        )
    }

    @Test
    fun formatStreamBitrateUsesBase1024LikeYamby() {
        assertEquals("3.29 Mbps", formatStreamBitrate(3_450_000L))
        assertEquals("187 kbps", formatStreamBitrate(192_000L))
        assertEquals(null, formatStreamBitrate(0L))
    }
}
