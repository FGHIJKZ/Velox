package com.velox.player

import com.velox.player.data.api.deduplicateItems
import com.velox.player.data.model.MediaItem
import com.velox.player.data.model.normalizeServerUrl
import com.velox.player.ui.i18n.formatYambyTrackLabels
import org.junit.Assert.assertEquals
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
}
