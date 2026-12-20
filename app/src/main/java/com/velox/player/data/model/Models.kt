package com.velox.player.data.model

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

const val TICKS_PER_SECOND = 10_000_000L

@Serializable
enum class ServerType {
    EMBY,
    JELLYFIN;

    val label: String
        get() = if (this == EMBY) "Emby" else "Jellyfin"
}

@Serializable
enum class PlayerEngine {
    MPV,
    EXO;

    val label: String
        get() = if (this == MPV) "MPV" else "ExoPlayer"
}

@Serializable
data class ServerProfile(
    val id: String,
    val name: String,
    val baseUrl: String,
    val apiPrefix: String = "",
    val serverType: ServerType = ServerType.EMBY,
    val userId: String,
    val username: String,
    val accessToken: String,
    val allowInsecureSsl: Boolean = true,
    val isActive: Boolean = true,
    val altUrls: List<String> = emptyList(),
) {
    val apiBase: String
        get() {
            val clean = baseUrl.trimEnd('/')
            return if (apiPrefix.isBlank()) clean else "$clean/${apiPrefix.trim('/')}"
        }
}

@Serializable
data class AppSettings(
    val language: String = "th",
    val defaultEngine: PlayerEngine = PlayerEngine.MPV,
    val holdPlayAltEngine: Boolean = true,
    val subFontSize: Float = 54f,
    val subBorderSize: Float = 1.6f,
    val subShadowOffset: Float = 1.0f,
    val subBottomMargin: Float = 24f,
    val subBackground: Boolean = false,
    val subColorHex: Long = 0xFFFFFFFFL,
    val mpvTurboStartup: Boolean = true,
    val mpvHwdec: String = "auto-safe",
    val mpvGpuNext: Boolean = false,
    val mpvCacheMb: Int = 64,
    val mpvForceStereo: Boolean = false,
    val volumeBoost: Int = 0,
    val longPressSpeed: Float = 2.0f,
    val seekStepSeconds: Int = 10,
    val showRatingOnPoster: Boolean = true,
    val preferredAudioLang: String = "tha",
    val preferredSubLang: String = "tha",
)

@Serializable
data class UpdateInfo(
    val versionCode: Int = 0,
    val versionName: String = "",
    val apkUrl: String = "",
    val notes: String = "",
    val forceUpdate: Boolean = false,
    val minVersionCode: Int = 0,
)

@Serializable
data class MediaItem(
    val id: String = "",
    val name: String = "",
    val type: String = "",
    val overview: String? = null,
    val productionYear: Int? = null,
    val premiereDate: String? = null,
    val communityRating: Double? = null,
    val officialRating: String? = null,
    val runTimeTicks: Long? = null,
    val seriesId: String? = null,
    val seriesName: String? = null,
    val seasonId: String? = null,
    val seasonName: String? = null,
    val parentIndexNumber: Int? = null,
    val indexNumber: Int? = null,
    val childCount: Int? = null,
    val recursiveItemCount: Int? = null,
    val collectionType: String? = null,
    val primaryImageTag: String? = null,
    val backdropImageTag: String? = null,
    val logoImageTag: String? = null,
    val parentLogoImageTag: String? = null,
    val parentBackdropImageTag: String? = null,
    val parentBackdropItemId: String? = null,
    val genres: List<String> = emptyList(),
    val people: List<PersonRef> = emptyList(),
    val mediaSources: List<MediaSource> = emptyList(),
    val chapters: List<ChapterItem> = emptyList(),
    val providerIds: Map<String, String> = emptyMap(),
    val playbackPositionTicks: Long = 0L,
    val played: Boolean = false,
    val isFavorite: Boolean = false,
    val unplayedItemCount: Int? = null,
    val alternateItemIds: List<String> = emptyList(),
) {
    val isSeries: Boolean get() = type.equals("Series", ignoreCase = true)
    val isEpisode: Boolean get() = type.equals("Episode", ignoreCase = true)
    val isMovie: Boolean get() = type.equals("Movie", ignoreCase = true)
    val isPlayable: Boolean get() = isMovie || isEpisode

    val effectiveYear: Int?
        get() = productionYear ?: premiereDate?.take(4)?.toIntOrNull()

    val episodeCount: Int?
        get() = recursiveItemCount ?: childCount

    val episodeCode: String
        get() {
            val s = parentIndexNumber
            val e = indexNumber
            return when {
                s != null && e != null -> "S${s}E$e"
                e != null -> "E$e"
                else -> ""
            }
        }

    val runtimeMinutes: Int?
        get() = runTimeTicks?.let { (it / (TICKS_PER_SECOND * 60)).toInt().coerceAtLeast(1) }

    val progressFraction: Float
        get() {
            val total = runTimeTicks ?: return 0f
            if (total <= 0L || playbackPositionTicks <= 0L) return 0f
            return (playbackPositionTicks.toFloat() / total.toFloat()).coerceIn(0f, 1f)
        }

    val remainingSeconds: Long
        get() {
            val total = runTimeTicks ?: return 0L
            if (playbackPositionTicks <= 0L || total <= playbackPositionTicks) return 0L
            return (total - playbackPositionTicks) / TICKS_PER_SECOND
        }
}

@Serializable
data class PersonRef(
    val id: String = "",
    val name: String = "",
    val role: String? = null,
    val type: String? = null,
    val primaryImageTag: String? = null,
)

@Serializable
data class MediaSource(
    val id: String = "",
    val name: String = "",
    val container: String? = null,
    val size: Long? = null,
    val bitrate: Long? = null,
    val directStreamUrl: String? = null,
    val transcodingUrl: String? = null,
    val supportsDirectPlay: Boolean = true,
    val supportsDirectStream: Boolean = true,
    val mediaStreams: List<MediaStream> = emptyList(),
) {
    val videoStream: MediaStream? get() = mediaStreams.firstOrNull { it.type == "Video" }
    val audioStreams: List<MediaStream> get() = mediaStreams.filter { it.type == "Audio" }
    val subtitleStreams: List<MediaStream> get() = mediaStreams.filter { it.type == "Subtitle" }

    val shortBadge: String
        get() {
            val v = videoStream
            val h = v?.height ?: 0
            val res = when {
                h >= 2000 -> "4K"
                h >= 1000 -> "1080p"
                h >= 700 -> "720p"
                h > 0 -> "${h}p"
                else -> container?.uppercase() ?: "HD"
            }
            val codec = v?.codec?.uppercase()?.takeIf { it.isNotBlank() }
            return listOfNotNull(res, codec).joinToString(" ")
        }
}

@Serializable
data class MediaStream(
    val index: Int = 0,
    val type: String = "",
    val codec: String? = null,
    val language: String? = null,
    val title: String? = null,
    val displayTitle: String? = null,
    val channels: Int? = null,
    val width: Int? = null,
    val height: Int? = null,
    val videoRange: String? = null,
    val isDefault: Boolean = false,
    val isExternal: Boolean = false,
    val deliveryUrl: String? = null,
) {
    val bestTitle: String
        get() = displayTitle?.takeIf { it.isNotBlank() }
            ?: title?.takeIf { it.isNotBlank() }
            ?: language?.uppercase()
            ?: "Track #$index"
}

@Serializable
data class ChapterItem(
    val name: String = "",
    val startPositionTicks: Long = 0L,
) {
    val startMs: Long get() = startPositionTicks / 10_000L
}

data class PlaybackResolution(
    val streamUrl: String,
    val playSessionId: String,
    val mediaSourceId: String,
    val externalSubtitles: List<Pair<String, MediaStream>>,
)

fun normalizeServerUrl(raw: String): String {
    var u = raw.trim()
    if (u.isEmpty()) return ""
    if (!u.startsWith("http://", ignoreCase = true) && !u.startsWith("https://", ignoreCase = true)) {
        u = "http://$u"
    }
    return u.trimEnd('/')
}
