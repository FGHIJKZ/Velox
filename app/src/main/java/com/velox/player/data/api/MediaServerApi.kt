package com.velox.player.data.api

import com.velox.player.data.model.ChapterItem
import com.velox.player.data.model.ExternalLink
import com.velox.player.data.model.MediaItem
import com.velox.player.data.model.MediaSource
import com.velox.player.data.model.MediaStream
import com.velox.player.data.model.PersonRef
import com.velox.player.data.model.PlaybackResolution
import com.velox.player.data.model.ServerProfile
import com.velox.player.data.model.ServerType
import com.velox.player.data.model.UpdateInfo
import com.velox.player.data.model.normalizeServerUrl
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.withContext
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.booleanOrNull
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.doubleOrNull
import kotlinx.serialization.json.floatOrNull
import kotlinx.serialization.json.intOrNull
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import kotlinx.serialization.json.longOrNull
import okhttp3.HttpUrl.Companion.toHttpUrlOrNull
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import java.security.SecureRandom
import java.security.cert.X509Certificate
import java.util.UUID
import java.util.concurrent.TimeUnit
import javax.net.ssl.SSLContext
import javax.net.ssl.TrustManager
import javax.net.ssl.X509TrustManager

private const val LIST_FIELDS =
    "Overview,PrimaryImageAspectRatio,ProductionYear,PremiereDate,CommunityRating,OfficialRating,RunTimeTicks,Genres,ProviderIds,RecursiveItemCount,ChildCount,UserData"

private const val DETAIL_FIELDS =
    "Overview,Genres,People,MediaSources,MediaStreams,Chapters,ProductionYear,PremiereDate,EndDate,Status,DateCreated,CommunityRating,CriticRating,OfficialRating,Taglines,Studios,Tags,TagItems,ExternalUrls,Path,RunTimeTicks,ProviderIds,RecursiveItemCount,ChildCount,UserData"

private val jsonParser = Json { ignoreUnknownKeys = true; isLenient = true }
private val jsonMediaType = "application/json; charset=utf-8".toMediaType()

fun buildVeloxOkHttpClient(allowInsecureSsl: Boolean = true): OkHttpClient {
    val builder = OkHttpClient.Builder()
        .connectTimeout(15, TimeUnit.SECONDS)
        .readTimeout(25, TimeUnit.SECONDS)
        .writeTimeout(20, TimeUnit.SECONDS)
    if (allowInsecureSsl) {
        runCatching {
            val trustAll = object : X509TrustManager {
                override fun checkClientTrusted(chain: Array<X509Certificate>, authType: String) {}
                override fun checkServerTrusted(chain: Array<X509Certificate>, authType: String) {}
                override fun getAcceptedIssuers(): Array<X509Certificate> = emptyArray()
            }
            val sslCtx = SSLContext.getInstance("TLS")
            sslCtx.init(null, arrayOf<TrustManager>(trustAll), SecureRandom())
            builder.sslSocketFactory(sslCtx.socketFactory, trustAll)
            builder.hostnameVerifier { _, _ -> true }
        }
    }
    return builder.build()
}

class MediaServerApi(
    val server: ServerProfile,
    private val client: OkHttpClient = buildVeloxOkHttpClient(server.allowInsecureSsl),
) {
    private val apiBase: String get() = server.apiBase

    val authHeaders: Map<String, String>
        get() = mapOf(
            "X-Emby-Token" to server.accessToken,
            "X-MediaBrowser-Token" to server.accessToken,
            "X-Emby-Authorization" to
                "MediaBrowser Client=\"Velox\", Device=\"Android\", DeviceId=\"velox-${server.id.take(8)}\", Version=\"2.0.0\", Token=\"${server.accessToken}\"",
        )

    private fun reqBuilder(path: String, query: Map<String, String?> = emptyMap()): Request.Builder {
        val full = "$apiBase$path"
        val urlBuilder = full.toHttpUrlOrNull()?.newBuilder()
            ?: throw IllegalArgumentException("Invalid URL: $full")
        query.forEach { (k, v) -> if (!v.isNullOrBlank()) urlBuilder.addQueryParameter(k, v) }
        val rb = Request.Builder().url(urlBuilder.build())
        authHeaders.forEach { (k, v) -> rb.header(k, v) }
        return rb
    }

    private suspend fun getJson(path: String, query: Map<String, String?> = emptyMap()): JsonObject =
        withContext(Dispatchers.IO) {
            client.newCall(reqBuilder(path, query).get().build()).execute().use { resp ->
                if (!resp.isSuccessful) throw IllegalStateException("HTTP ${resp.code} on $path")
                val body = resp.body?.string().orEmpty()
                jsonParser.parseToJsonElement(body).jsonObject
            }
        }

    private suspend fun getJsonArray(path: String, query: Map<String, String?> = emptyMap()): JsonArray =
        withContext(Dispatchers.IO) {
            client.newCall(reqBuilder(path, query).get().build()).execute().use { resp ->
                if (!resp.isSuccessful) throw IllegalStateException("HTTP ${resp.code} on $path")
                val body = resp.body?.string().orEmpty()
                val el = jsonParser.parseToJsonElement(body)
                if (el is JsonArray) el else el.jsonObject["Items"]?.jsonArray ?: JsonArray(emptyList())
            }
        }

    private suspend fun postJson(path: String, payload: String, query: Map<String, String?> = emptyMap()): JsonObject =
        withContext(Dispatchers.IO) {
            val req = reqBuilder(path, query).post(payload.toRequestBody(jsonMediaType)).build()
            client.newCall(req).execute().use { resp ->
                if (!resp.isSuccessful) throw IllegalStateException("HTTP ${resp.code} on $path")
                val body = resp.body?.string().orEmpty()
                if (body.isBlank()) JsonObject(emptyMap())
                else jsonParser.parseToJsonElement(body).jsonObject
            }
        }

    fun buildImageUrl(
        itemId: String,
        type: String = "Primary",
        tag: String? = null,
        maxWidth: Int = 500,
    ): String {
        val sb = StringBuilder("$apiBase/Items/$itemId/Images/$type?maxWidth=$maxWidth&quality=90")
        if (!tag.isNullOrBlank()) sb.append("&tag=$tag")
        sb.append("&api_key=${server.accessToken}")
        return sb.toString()
    }

    fun buildIndexedImageUrl(
        itemId: String,
        type: String,
        index: Int,
        tag: String? = null,
        maxWidth: Int = 720,
    ): String {
        val sb = StringBuilder("$apiBase/Items/$itemId/Images/$type/$index?maxWidth=$maxWidth&quality=90")
        if (!tag.isNullOrBlank()) sb.append("&tag=$tag")
        sb.append("&api_key=${server.accessToken}")
        return sb.toString()
    }

    suspend fun getViews(): List<MediaItem> {
        val obj = getJson("/Users/${server.userId}/Views")
        return parseItems(obj["Items"]?.jsonArray).filter {
            val ct = it.collectionType.orEmpty().lowercase()
            ct != "music" && ct != "books" && ct != "playlists"
        }
    }

    suspend fun getResumeItems(limit: Int = 16): List<MediaItem> {
        val obj = getJson(
            "/Users/${server.userId}/Items/Resume",
            mapOf(
                "Limit" to "$limit",
                "Recursive" to "true",
                "MediaTypes" to "Video",
                "Fields" to LIST_FIELDS,
            ),
        )
        return parseItems(obj["Items"]?.jsonArray)
    }

    suspend fun getLatestItems(parentId: String? = null, limit: Int = 18): List<MediaItem> {
        val arr = getJsonArray(
            "/Users/${server.userId}/Items/Latest",
            mapOf(
                "ParentId" to parentId,
                "Limit" to "$limit",
                "IncludeItemTypes" to "Movie,Series",
                "Fields" to LIST_FIELDS,
            ),
        )
        return deduplicateItems(parseItems(arr))
    }

    suspend fun getHeroBannerItems(limit: Int = 8): List<MediaItem> {
        val obj = getJson(
            "/Users/${server.userId}/Items",
            mapOf(
                "Recursive" to "true",
                "IncludeItemTypes" to "Movie,Series",
                "ImageTypes" to "Backdrop",
                "EnableImageTypes" to "Primary,Backdrop,Logo,Thumb",
                "SortBy" to "DateCreated",
                "SortOrder" to "Descending",
                "Limit" to "30",
                "Fields" to LIST_FIELDS,
            ),
        )
        val deduped = deduplicateItems(parseItems(obj["Items"]?.jsonArray))
            .filter { it.backdropImageTag != null }
        return deduped
            .sortedByDescending { item ->
                val hasLogo = if (item.logoImageTag != null) 4 else 0
                val hasRating = if ((item.communityRating ?: 0.0) > 0.0) 2 else 0
                val hasGenre = if (item.genres.isNotEmpty()) 1 else 0
                hasLogo + hasRating + hasGenre
            }
            .take(limit)
    }

    suspend fun detectServerType(): ServerType? = withContext(Dispatchers.IO) {
        runCatching {
            val obj = getJson("/System/Info/Public")
            val prod = obj["ProductName"]?.jsonPrimitive?.contentOrNull.orEmpty()
            if (prod.contains("jellyfin", true)) ServerType.JELLYFIN else ServerType.EMBY
        }.getOrNull()
    }

    suspend fun getTopRated(type: String, limit: Int = 10): List<MediaItem> {
        val obj = getJson(
            "/Users/${server.userId}/Items",
            mapOf(
                "Recursive" to "true",
                "IncludeItemTypes" to type,
                "SortBy" to "CommunityRating,DateCreated",
                "SortOrder" to "Descending",
                "Limit" to "${limit * 2}",
                "Fields" to LIST_FIELDS,
            ),
        )
        return deduplicateItems(parseItems(obj["Items"]?.jsonArray)).take(limit)
    }

    /**
     * Unified weekly Top 10 (Movies + Series) for the server:
     * 1. Tries Playback Reporting plugin (/user_usage_stats/submit_custom_query) for real global 7-day plays.
     * 2. Falls back / tops up with /Users/{userId}/Items sorted by PlayCount,CommunityRating,DateCreated.
     */
    suspend fun getWeeklyTop10(limit: Int = 10): List<MediaItem> {
        val pluginItems = runCatching {
            val sql =
                "SELECT ItemId, COUNT(*) AS Plays FROM PlaybackActivity " +
                    "WHERE DateCreated >= datetime('now', '-7 days') " +
                    "AND ItemType IN ('Movie','Episode') " +
                    "GROUP BY ItemId ORDER BY Plays DESC LIMIT 40"
            val escapedSql = sql.replace("\\", "\\\\").replace("\"", "\\\"")
            val payload = """{"CustomQueryString":"$escapedSql","ReplaceUserId":false}"""
            val resp = postJson("/user_usage_stats/submit_custom_query", payload)
            val rows = resp["results"]?.jsonArray.orEmpty()
            val rankedIds = rows.mapNotNull { el ->
                runCatching { el.jsonArray.firstOrNull()?.jsonPrimitive?.contentOrNull?.takeIf { it.isNotBlank() } }.getOrNull()
            }.distinct()
            if (rankedIds.isEmpty()) return@runCatching emptyList()

            val itemsObj = getJson(
                "/Users/${server.userId}/Items",
                mapOf(
                    "Ids" to rankedIds.joinToString(","),
                    "Fields" to LIST_FIELDS,
                ),
            )
            val byId = parseItems(itemsObj["Items"]?.jsonArray).associateBy { it.id }
            val ordered = rankedIds.mapNotNull { byId[it] }

            val missingSeriesIds = ordered
                .filter { it.isEpisode && !it.seriesId.isNullOrBlank() && !byId.containsKey(it.seriesId) }
                .mapNotNull { it.seriesId }
                .distinct()
            val seriesById = if (missingSeriesIds.isNotEmpty()) {
                runCatching {
                    val sObj = getJson(
                        "/Users/${server.userId}/Items",
                        mapOf(
                            "Ids" to missingSeriesIds.joinToString(","),
                            "Fields" to LIST_FIELDS,
                        ),
                    )
                    parseItems(sObj["Items"]?.jsonArray).associateBy { it.id }
                }.getOrDefault(emptyMap())
            } else emptyMap()

            val normalized = mutableListOf<MediaItem>()
            val seenIds = HashSet<String>()
            for (item in ordered) {
                val target = if (item.isEpisode && !item.seriesId.isNullOrBlank()) {
                    byId[item.seriesId] ?: seriesById[item.seriesId] ?: continue
                } else {
                    item
                }
                if (target.id.isNotBlank() && seenIds.add(target.id)) {
                    normalized.add(target)
                }
            }
            normalized
        }.getOrDefault(emptyList())

        val fallbackItems = if (pluginItems.size < limit) {
            runCatching {
                val obj = getJson(
                    "/Users/${server.userId}/Items",
                    mapOf(
                        "Recursive" to "true",
                        "IncludeItemTypes" to "Movie,Series",
                        "SortBy" to "PlayCount,CommunityRating,DateCreated",
                        "SortOrder" to "Descending",
                        "Limit" to "${limit * 3}",
                        "Fields" to LIST_FIELDS,
                    ),
                )
                parseItems(obj["Items"]?.jsonArray)
            }.getOrDefault(emptyList())
        } else emptyList()

        return deduplicateItems(pluginItems + fallbackItems).take(limit)
    }

    suspend fun getLibraryItems(
        parentId: String? = null,
        genre: String? = null,
        studio: String? = null,
        sortBy: String = "DateCreated",
        sortOrder: String = "Descending",
        startIndex: Int = 0,
        limit: Int = 60,
    ): List<MediaItem> {
        val obj = getJson(
            "/Users/${server.userId}/Items",
            mapOf(
                "ParentId" to parentId,
                "Recursive" to "true",
                "IncludeItemTypes" to "Movie,Series",
                "Genres" to genre,
                "Studios" to studio,
                "SortBy" to sortBy,
                "SortOrder" to sortOrder,
                "StartIndex" to "$startIndex",
                "Limit" to "$limit",
                "Fields" to LIST_FIELDS,
            ),
        )
        return deduplicateItems(parseItems(obj["Items"]?.jsonArray))
    }

    suspend fun getGenres(parentId: String? = null): List<String> {
        val obj = getJson(
            "/Genres",
            mapOf(
                "UserId" to server.userId,
                "ParentId" to parentId,
                "Recursive" to "true",
                "SortBy" to "SortName",
                "SortOrder" to "Ascending",
            ),
        )
        return parseItems(obj["Items"]?.jsonArray).mapNotNull { it.name.takeIf(String::isNotBlank) }
    }

    suspend fun searchItems(query: String, limit: Int = 50): List<MediaItem> {
        if (query.isBlank()) return emptyList()
        val obj = getJson(
            "/Users/${server.userId}/Items",
            mapOf(
                "SearchTerm" to query.trim(),
                "Recursive" to "true",
                "IncludeItemTypes" to "Movie,Series,Episode,Person",
                "Limit" to "$limit",
                "Fields" to LIST_FIELDS,
            ),
        )
        return deduplicateItems(parseItems(obj["Items"]?.jsonArray))
    }

    suspend fun getFavorites(limit: Int = 100): List<MediaItem> {
        val obj = getJson(
            "/Users/${server.userId}/Items",
            mapOf(
                "Recursive" to "true",
                "Filters" to "IsFavorite",
                "IncludeItemTypes" to "Movie,Series,Episode,Person",
                "SortBy" to "DateCreated,SortName",
                "SortOrder" to "Descending",
                "Limit" to "$limit",
                "Fields" to LIST_FIELDS,
            ),
        )
        return deduplicateItems(parseItems(obj["Items"]?.jsonArray))
    }

    suspend fun getItemDetail(itemId: String): MediaItem {
        val obj = getJson("/Users/${server.userId}/Items/$itemId", mapOf("Fields" to DETAIL_FIELDS))
        return parseItem(obj)
    }

    suspend fun findAlternateVersions(item: MediaItem): List<MediaItem> {
        if (!item.isMovie) return listOf(item)
        val tmdb = item.providerIds.entries.firstOrNull { it.key.equals("tmdb", true) }?.value
        val imdb = item.providerIds.entries.firstOrNull { it.key.equals("imdb", true) }?.value
        val q = when {
            !tmdb.isNullOrBlank() -> "tmdb.$tmdb"
            !imdb.isNullOrBlank() -> "imdb.$imdb"
            else -> return listOf(item)
        }
        return runCatching {
            val obj = getJson(
                "/Users/${server.userId}/Items",
                mapOf(
                    "Recursive" to "true",
                    "IncludeItemTypes" to "Movie",
                    "AnyProviderIdEquals" to q,
                    "Limit" to "10",
                    "Fields" to DETAIL_FIELDS,
                ),
            )
            val list = parseItems(obj["Items"]?.jsonArray)
            if (list.any { it.id == item.id }) list else listOf(item) + list
        }.getOrDefault(listOf(item))
    }

    suspend fun getSeasons(seriesId: String): List<MediaItem> {
        val obj = getJson(
            "/Shows/$seriesId/Seasons",
            mapOf("UserId" to server.userId, "Fields" to LIST_FIELDS),
        )
        return parseItems(obj["Items"]?.jsonArray)
    }

    suspend fun getEpisodes(seriesId: String, seasonId: String? = null): List<MediaItem> {
        val obj = getJson(
            "/Shows/$seriesId/Episodes",
            mapOf(
                "UserId" to server.userId,
                "SeasonId" to seasonId,
                "Fields" to DETAIL_FIELDS,
            ),
        )
        return parseItems(obj["Items"]?.jsonArray)
    }

    suspend fun getSeriesNextUp(seriesId: String, limit: Int = 20): List<MediaItem> {
        return runCatching {
            val obj = getJson(
                "/Shows/NextUp",
                mapOf(
                    "UserId" to server.userId,
                    "SeriesId" to seriesId,
                    "Limit" to "$limit",
                    "Fields" to DETAIL_FIELDS,
                    "EnableUserData" to "true",
                ),
            )
            parseItems(obj["Items"]?.jsonArray)
        }.getOrDefault(emptyList())
    }

    suspend fun getSimilar(itemId: String, limit: Int = 14): List<MediaItem> {
        return runCatching {
            val obj = getJson(
                "/Items/$itemId/Similar",
                mapOf("UserId" to server.userId, "Limit" to "$limit", "Fields" to LIST_FIELDS),
            )
            deduplicateItems(parseItems(obj["Items"]?.jsonArray))
        }.getOrDefault(emptyList())
    }

    suspend fun getItemCollections(itemId: String): List<MediaItem> {
        return runCatching {
            val obj = getJson(
                "/Users/${server.userId}/Items",
                mapOf(
                    "IncludeItemTypes" to "BoxSet",
                    "Recursive" to "true",
                    "ListItemIds" to itemId,
                    "Fields" to LIST_FIELDS,
                ),
            )
            parseItems(obj["Items"]?.jsonArray)
        }.getOrDefault(emptyList())
    }

    suspend fun getPersonDetail(personId: String): MediaItem {
        val obj = getJson(
            "/Users/${server.userId}/Items/$personId",
            mapOf("Fields" to "Overview,PremiereDate,ProductionYear,UserData"),
        )
        return parseItem(obj)
    }

    /** Parallel 3-type fetch so Episodes never crowd out Movies or Series. */
    suspend fun getPersonWorks(personId: String): Triple<List<MediaItem>, List<MediaItem>, List<MediaItem>> =
        coroutineScope {
            val moviesDef = async { fetchPersonByType(personId, "Movie", 100) }
            val seriesDef = async { fetchPersonByType(personId, "Series", 100) }
            val epsDef = async { fetchPersonByType(personId, "Episode", 50) }
            Triple(moviesDef.await(), seriesDef.await(), epsDef.await())
        }

    private suspend fun fetchPersonByType(personId: String, type: String, limit: Int): List<MediaItem> {
        return runCatching {
            val obj = getJson(
                "/Users/${server.userId}/Items",
                mapOf(
                    "PersonIds" to personId,
                    "Recursive" to "true",
                    "IncludeItemTypes" to type,
                    "SortBy" to "ProductionYear,CommunityRating,SortName",
                    "SortOrder" to "Descending",
                    "Limit" to "$limit",
                    "Fields" to LIST_FIELDS,
                ),
            )
            deduplicateItems(parseItems(obj["Items"]?.jsonArray))
        }.getOrDefault(emptyList())
    }

    suspend fun setFavorite(itemId: String, favorite: Boolean) = withContext(Dispatchers.IO) {
        val url = reqBuilder("/Users/${server.userId}/FavoriteItems/$itemId")
        val req = if (favorite) url.post("".toRequestBody(jsonMediaType)).build() else url.delete().build()
        client.newCall(req).execute().close()
    }

    suspend fun setPlayed(itemId: String, played: Boolean) = withContext(Dispatchers.IO) {
        val url = reqBuilder("/Users/${server.userId}/PlayedItems/$itemId")
        val req = if (played) url.post("".toRequestBody(jsonMediaType)).build() else url.delete().build()
        client.newCall(req).execute().close()
    }

    suspend fun resolvePlayback(itemId: String, preferredSourceId: String? = null): PlaybackResolution {
        val payload = """
            {
              "UserId": "${server.userId}",
              "EnableDirectPlay": true,
              "EnableDirectStream": true,
              "EnableTranscoding": true,
              "AutoOpenLiveStream": true,
              "MaxStreamingBitrate": 140000000
            }
        """.trimIndent()
        val obj = runCatching {
            postJson("/Items/$itemId/PlaybackInfo", payload, mapOf("UserId" to server.userId))
        }.getOrNull()
        val playSessionId = obj?.get("PlaySessionId")?.jsonPrimitive?.contentOrNull ?: UUID.randomUUID().toString()
        val sources = obj?.get("MediaSources")?.jsonArray?.mapNotNull { parseMediaSource(it.jsonObject) }.orEmpty()
        val chosen = sources.firstOrNull { it.id == preferredSourceId } ?: sources.firstOrNull()
        val sourceId = chosen?.id ?: preferredSourceId ?: itemId
        val ext = chosen?.container?.takeIf { it.isNotBlank() } ?: "mkv"

        val streamUrl = when {
            !chosen?.directStreamUrl.isNullOrBlank() -> resolveAbsoluteUrl(chosen!!.directStreamUrl!!)
            else -> "$apiBase/Videos/$itemId/stream.$ext?Static=true&MediaSourceId=$sourceId&api_key=${server.accessToken}"
        }

        val extSubs = chosen?.subtitleStreams?.filter { it.isExternal }?.mapNotNull { st ->
            val subUrl = when {
                !st.deliveryUrl.isNullOrBlank() -> resolveAbsoluteUrl(st.deliveryUrl)
                else -> "$apiBase/Videos/$itemId/$sourceId/Subtitles/${st.index}/Stream.${st.codec ?: "srt"}?api_key=${server.accessToken}"
            }
            subUrl to st
        }.orEmpty()

        return PlaybackResolution(
            streamUrl = streamUrl,
            playSessionId = playSessionId,
            mediaSourceId = sourceId,
            externalSubtitles = extSubs,
        )
    }

    private fun resolveAbsoluteUrl(pathOrUrl: String): String {
        val clean = if (pathOrUrl.startsWith("http://") || pathOrUrl.startsWith("https://")) {
            pathOrUrl
        } else {
            val base = server.baseUrl.trimEnd('/')
            val rel = if (pathOrUrl.startsWith("/")) pathOrUrl else "/$pathOrUrl"
            "$base$rel"
        }
        return if (clean.contains("api_key=", true)) clean
        else clean + (if (clean.contains("?")) "&" else "?") + "api_key=${server.accessToken}"
    }

    suspend fun reportProgress(
        itemId: String,
        mediaSourceId: String,
        playSessionId: String,
        positionTicks: Long,
        isPaused: Boolean,
        stopped: Boolean = false,
    ) = withContext(Dispatchers.IO) {
        val endpoint = if (stopped) "/Sessions/Playing/Stopped" else "/Sessions/Playing/Progress"
        val body = """
            {
              "ItemId": "$itemId",
              "MediaSourceId": "$mediaSourceId",
              "PlaySessionId": "$playSessionId",
              "PositionTicks": $positionTicks,
              "IsPaused": $isPaused,
              "PlayMethod": "DirectPlay"
            }
        """.trimIndent()
        runCatching {
            val req = reqBuilder(endpoint).post(body.toRequestBody(jsonMediaType)).build()
            client.newCall(req).execute().close()
        }
    }

    companion object {
        suspend fun login(
            rawUrl: String,
            username: String,
            password: String,
            allowInsecureSsl: Boolean = true,
        ): ServerProfile = withContext(Dispatchers.IO) {
            val baseUrl = normalizeServerUrl(rawUrl)
            require(baseUrl.isNotBlank()) { "กรุณากรอกที่อยู่เซิร์ฟเวอร์" }
            val client = buildVeloxOkHttpClient(allowInsecureSsl)
            val deviceId = "velox-${UUID.randomUUID().toString().take(8)}"
            val authHeader =
                "MediaBrowser Client=\"Velox\", Device=\"Android\", DeviceId=\"$deviceId\", Version=\"2.0.0\""

            var detectedPrefix = ""
            var detectedType = ServerType.JELLYFIN
            var serverName = baseUrl.removePrefix("https://").removePrefix("http://").substringBefore("/")

            for (prefix in listOf("", "/emby")) {
                val ok = runCatching {
                    val req = Request.Builder()
                        .url("$baseUrl$prefix/System/Info/Public")
                        .header("X-Emby-Authorization", authHeader)
                        .get()
                        .build()
                    client.newCall(req).execute().use { resp ->
                        if (resp.isSuccessful) {
                            val obj = jsonParser.parseToJsonElement(resp.body?.string().orEmpty()).jsonObject
                            serverName = obj["ServerName"]?.jsonPrimitive?.contentOrNull ?: serverName
                            val prod = obj["ProductName"]?.jsonPrimitive?.contentOrNull.orEmpty()
                            detectedPrefix = prefix
                            detectedType = if (prod.contains("jellyfin", true)) {
                                ServerType.JELLYFIN
                            } else {
                                ServerType.EMBY
                            }
                            true
                        } else false
                    }
                }.getOrDefault(false)
                if (ok) break
            }

            val escapedUser = username.replace("\\", "\\\\").replace("\"", "\\\"")
            val escapedPass = password.replace("\\", "\\\\").replace("\"", "\\\"")
            val loginBody = """{"Username":"$escapedUser","Pw":"$escapedPass"}"""
            val req = Request.Builder()
                .url("$baseUrl$detectedPrefix/Users/AuthenticateByName")
                .header("X-Emby-Authorization", authHeader)
                .post(loginBody.toRequestBody(jsonMediaType))
                .build()

            client.newCall(req).execute().use { resp ->
                if (!resp.isSuccessful) {
                    throw IllegalStateException("เข้าสู่ระบบไม่สำเร็จ (HTTP ${resp.code})")
                }
                val root = jsonParser.parseToJsonElement(resp.body?.string().orEmpty()).jsonObject
                val token = root["AccessToken"]?.jsonPrimitive?.contentOrNull
                    ?: throw IllegalStateException("ไม่พบ AccessToken จากเซิร์ฟเวอร์")
                val userObj = root["User"]?.jsonObject
                val userId = userObj?.get("Id")?.jsonPrimitive?.contentOrNull
                    ?: throw IllegalStateException("ไม่พบ UserId จากเซิร์ฟเวอร์")
                val uName = userObj["Name"]?.jsonPrimitive?.contentOrNull ?: username

                ServerProfile(
                    id = UUID.randomUUID().toString(),
                    name = serverName,
                    baseUrl = baseUrl,
                    apiPrefix = detectedPrefix,
                    serverType = detectedType,
                    userId = userId,
                    username = uName,
                    accessToken = token,
                    allowInsecureSsl = allowInsecureSsl,
                    isActive = true,
                )
            }
        }

        suspend fun checkGitHubUpdate(currentVersionCode: Int): UpdateInfo? = withContext(Dispatchers.IO) {
            runCatching {
                val client = buildVeloxOkHttpClient(false)
                val req = Request.Builder()
                    .url("https://raw.githubusercontent.com/FGHIJKZ/Velox/main/update.json")
                    .get()
                    .build()
                client.newCall(req).execute().use { resp ->
                    if (!resp.isSuccessful) return@use null
                    val body = resp.body?.string().orEmpty()
                    val info = jsonParser.decodeFromString<UpdateInfo>(body)
                    if (info.versionCode > currentVersionCode && info.apkUrl.isNotBlank()) info else null
                }
            }.getOrNull()
        }
    }
}

fun deduplicateItems(items: List<MediaItem>): List<MediaItem> {
    val map = LinkedHashMap<String, MediaItem>()
    for (item in items) {
        val tmdb = item.providerIds.entries.firstOrNull { it.key.equals("tmdb", true) }?.value
        val key = if (!tmdb.isNullOrBlank() && (item.isMovie || item.isSeries)) {
            "${item.type.lowercase()}:tmdb:$tmdb"
        } else {
            item.id
        }
        val existing = map[key]
        if (existing == null) {
            map[key] = item
        } else {
            val mergedIds = (existing.alternateItemIds + existing.id + item.id).distinct()
            map[key] = existing.copy(alternateItemIds = mergedIds)
        }
    }
    return map.values.toList()
}

private fun parseItems(arr: JsonArray?): List<MediaItem> =
    arr?.mapNotNull { runCatching { parseItem(it.jsonObject) }.getOrNull() }.orEmpty()

private fun parseItem(o: JsonObject): MediaItem {
    val imageTags = o["ImageTags"]?.jsonObject
    val backdrops = o["BackdropImageTags"]?.jsonArray
    val parentBackdrops = o["ParentBackdropImageTags"]?.jsonArray
    val userData = o["UserData"]?.jsonObject
    val providerMap = o["ProviderIds"]?.jsonObject?.entries?.associate {
        it.key to (it.value.jsonPrimitive.contentOrNull.orEmpty())
    }.orEmpty()

    val backdropTagsList = backdrops?.mapNotNull { it.jsonPrimitive.contentOrNull }.orEmpty()
    val studiosList = o["Studios"]?.jsonArray?.mapNotNull {
        runCatching { it.jsonObject["Name"]?.jsonPrimitive?.contentOrNull }.getOrNull()
    }.orEmpty()
    val tagsFromStrings = o["Tags"]?.jsonArray?.mapNotNull {
        runCatching { it.jsonPrimitive.contentOrNull }.getOrNull()
    }.orEmpty()
    val tagsFromItems = o["TagItems"]?.jsonArray?.mapNotNull {
        runCatching { it.jsonObject["Name"]?.jsonPrimitive?.contentOrNull }.getOrNull()
    }.orEmpty()
    val tagsList = (tagsFromStrings + tagsFromItems).distinct()
    val extUrlsList = o["ExternalUrls"]?.jsonArray?.mapNotNull {
        runCatching {
            val u = it.jsonObject
            val n = u["Name"]?.jsonPrimitive?.contentOrNull.orEmpty()
            val href = u["Url"]?.jsonPrimitive?.contentOrNull.orEmpty()
            if (n.isNotBlank() && href.isNotBlank()) ExternalLink(n, href) else null
        }.getOrNull()
    }.orEmpty()

    return MediaItem(
        id = o["Id"]?.jsonPrimitive?.contentOrNull.orEmpty(),
        name = o["Name"]?.jsonPrimitive?.contentOrNull.orEmpty(),
        type = o["Type"]?.jsonPrimitive?.contentOrNull.orEmpty(),
        overview = o["Overview"]?.jsonPrimitive?.contentOrNull,
        productionYear = o["ProductionYear"]?.jsonPrimitive?.intOrNull,
        premiereDate = o["PremiereDate"]?.jsonPrimitive?.contentOrNull,
        endDate = o["EndDate"]?.jsonPrimitive?.contentOrNull,
        status = o["Status"]?.jsonPrimitive?.contentOrNull,
        dateCreated = o["DateCreated"]?.jsonPrimitive?.contentOrNull,
        communityRating = o["CommunityRating"]?.jsonPrimitive?.doubleOrNull,
        criticRating = o["CriticRating"]?.jsonPrimitive?.intOrNull,
        officialRating = o["OfficialRating"]?.jsonPrimitive?.contentOrNull,
        tagline = o["Taglines"]?.jsonArray?.firstOrNull()?.jsonPrimitive?.contentOrNull,
        runTimeTicks = o["RunTimeTicks"]?.jsonPrimitive?.longOrNull,
        seriesId = o["SeriesId"]?.jsonPrimitive?.contentOrNull,
        seriesName = o["SeriesName"]?.jsonPrimitive?.contentOrNull,
        seasonId = o["SeasonId"]?.jsonPrimitive?.contentOrNull,
        seasonName = o["SeasonName"]?.jsonPrimitive?.contentOrNull,
        parentIndexNumber = o["ParentIndexNumber"]?.jsonPrimitive?.intOrNull,
        indexNumber = o["IndexNumber"]?.jsonPrimitive?.intOrNull,
        indexNumberEnd = o["IndexNumberEnd"]?.jsonPrimitive?.intOrNull,
        childCount = o["ChildCount"]?.jsonPrimitive?.intOrNull,
        recursiveItemCount = o["RecursiveItemCount"]?.jsonPrimitive?.intOrNull,
        collectionType = o["CollectionType"]?.jsonPrimitive?.contentOrNull,
        primaryImageTag = imageTags?.get("Primary")?.jsonPrimitive?.contentOrNull,
        backdropImageTag = backdropTagsList.firstOrNull(),
        backdropImageTags = backdropTagsList,
        logoImageTag = imageTags?.get("Logo")?.jsonPrimitive?.contentOrNull,
        parentLogoImageTag = o["ParentLogoImageTag"]?.jsonPrimitive?.contentOrNull,
        parentBackdropImageTag = parentBackdrops?.firstOrNull()?.jsonPrimitive?.contentOrNull,
        parentBackdropItemId = o["ParentBackdropItemId"]?.jsonPrimitive?.contentOrNull,
        genres = o["Genres"]?.jsonArray?.mapNotNull { it.jsonPrimitive.contentOrNull }.orEmpty(),
        studios = studiosList,
        tags = tagsList,
        externalUrls = extUrlsList,
        people = o["People"]?.jsonArray?.mapNotNull {
            runCatching {
                val p = it.jsonObject
                PersonRef(
                    id = p["Id"]?.jsonPrimitive?.contentOrNull.orEmpty(),
                    name = p["Name"]?.jsonPrimitive?.contentOrNull.orEmpty(),
                    role = p["Role"]?.jsonPrimitive?.contentOrNull,
                    type = p["Type"]?.jsonPrimitive?.contentOrNull,
                    primaryImageTag = p["PrimaryImageTag"]?.jsonPrimitive?.contentOrNull,
                )
            }.getOrNull()
        }.orEmpty(),
        mediaSources = o["MediaSources"]?.jsonArray?.mapNotNull {
            runCatching { parseMediaSource(it.jsonObject) }.getOrNull()
        }.orEmpty(),
        chapters = o["Chapters"]?.jsonArray?.mapNotNull {
            runCatching {
                val c = it.jsonObject
                ChapterItem(
                    name = c["Name"]?.jsonPrimitive?.contentOrNull.orEmpty(),
                    startPositionTicks = c["StartPositionTicks"]?.jsonPrimitive?.longOrNull ?: 0L,
                    imageTag = c["ImageTag"]?.jsonPrimitive?.contentOrNull,
                )
            }.getOrNull()
        }.orEmpty(),
        providerIds = providerMap,
        playbackPositionTicks = userData?.get("PlaybackPositionTicks")?.jsonPrimitive?.longOrNull ?: 0L,
        played = userData?.get("Played")?.jsonPrimitive?.booleanOrNull ?: false,
        playCount = userData?.get("PlayCount")?.jsonPrimitive?.intOrNull ?: 0,
        isFavorite = userData?.get("IsFavorite")?.jsonPrimitive?.booleanOrNull ?: false,
        unplayedItemCount = userData?.get("UnplayedItemCount")?.jsonPrimitive?.intOrNull,
    )
}

private fun parseMediaSource(o: JsonObject): MediaSource {
    return MediaSource(
        id = o["Id"]?.jsonPrimitive?.contentOrNull.orEmpty(),
        name = o["Name"]?.jsonPrimitive?.contentOrNull.orEmpty(),
        path = o["Path"]?.jsonPrimitive?.contentOrNull,
        container = o["Container"]?.jsonPrimitive?.contentOrNull,
        size = o["Size"]?.jsonPrimitive?.longOrNull,
        bitrate = o["Bitrate"]?.jsonPrimitive?.longOrNull,
        runTimeTicks = o["RunTimeTicks"]?.jsonPrimitive?.longOrNull,
        directStreamUrl = o["DirectStreamUrl"]?.jsonPrimitive?.contentOrNull,
        transcodingUrl = o["TranscodingUrl"]?.jsonPrimitive?.contentOrNull,
        supportsDirectPlay = o["SupportsDirectPlay"]?.jsonPrimitive?.booleanOrNull ?: true,
        supportsDirectStream = o["SupportsDirectStream"]?.jsonPrimitive?.booleanOrNull ?: true,
        mediaStreams = o["MediaStreams"]?.jsonArray?.mapNotNull {
            runCatching {
                val s = it.jsonObject
                MediaStream(
                    index = s["Index"]?.jsonPrimitive?.intOrNull ?: 0,
                    type = s["Type"]?.jsonPrimitive?.contentOrNull.orEmpty(),
                    codec = s["Codec"]?.jsonPrimitive?.contentOrNull,
                    language = s["Language"]?.jsonPrimitive?.contentOrNull,
                    displayLanguage = s["DisplayLanguage"]?.jsonPrimitive?.contentOrNull,
                    title = s["Title"]?.jsonPrimitive?.contentOrNull,
                    displayTitle = s["DisplayTitle"]?.jsonPrimitive?.contentOrNull,
                    bitRate = s["BitRate"]?.jsonPrimitive?.longOrNull,
                    bitDepth = s["BitDepth"]?.jsonPrimitive?.intOrNull,
                    averageFrameRate = s["AverageFrameRate"]?.jsonPrimitive?.floatOrNull,
                    profile = s["Profile"]?.jsonPrimitive?.contentOrNull,
                    colorSpace = s["ColorSpace"]?.jsonPrimitive?.contentOrNull,
                    pixelFormat = s["PixelFormat"]?.jsonPrimitive?.contentOrNull,
                    channels = s["Channels"]?.jsonPrimitive?.intOrNull,
                    width = s["Width"]?.jsonPrimitive?.intOrNull,
                    height = s["Height"]?.jsonPrimitive?.intOrNull,
                    videoRange = s["VideoRange"]?.jsonPrimitive?.contentOrNull,
                    isDefault = s["IsDefault"]?.jsonPrimitive?.booleanOrNull ?: false,
                    isForced = s["IsForced"]?.jsonPrimitive?.booleanOrNull ?: false,
                    isExternal = s["IsExternal"]?.jsonPrimitive?.booleanOrNull ?: false,
                    deliveryUrl = s["DeliveryUrl"]?.jsonPrimitive?.contentOrNull,
                )
            }.getOrNull()
        }.orEmpty(),
    )
}
