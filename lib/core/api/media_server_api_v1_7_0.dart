import 'package:dio/dio.dart';

import '../models/media_item_v1_4_6.dart';
import '../models/server_profile.dart';
import 'dio_factory.dart';

class ServerProbeResult {
  const ServerProbeResult({
    required this.baseUrl,
    required this.apiPrefix,
    required this.serverType,
    required this.serverName,
    required this.version,
  });

  final String baseUrl;
  final String apiPrefix;
  final ServerType serverType;
  final String serverName;
  final String version;
}

class AuthResult {
  const AuthResult({
    required this.accessToken,
    required this.userId,
    required this.username,
  });

  final String accessToken;
  final String userId;
  final String username;
}

String redactSecretsInText(String input) {
  return input.replaceAllMapped(
    RegExp(r'(api_key|ApiKey|token)=([^&\s]+)', caseSensitive: false),
    (m) => '${m.group(1)}=***',
  );
}

class PagedMediaResult {
  const PagedMediaResult({
    required this.items,
    required this.totalRecordCount,
  });

  final List<MediaItem> items;
  final int totalRecordCount;
}

class MediaServerApi {
  MediaServerApi({
    required this.server,
    required this.token,
    required this.deviceId,
    required this.deviceName,
    Dio? dio,
  }) : _dio = dio ?? createServerDio(allowInsecureSsl: server.allowInsecureSsl);

  final ServerProfile server;
  final String token;
  final String deviceId;
  final String deviceName;
  final Dio _dio;

  String get _apiBase => server.apiBaseUrl;

  Map<String, String> get authHeaders => buildAuthHeaders(
        deviceId: deviceId,
        deviceName: deviceName,
        token: token,
      );

  static Map<String, String> buildAuthHeaders({
    required String deviceId,
    required String deviceName,
    String? token,
  }) {
    final safeDevice = deviceName.replaceAll('"', '').trim();
    final deviceLabel = safeDevice.isEmpty ? 'Android' : safeDevice;
    final tokenPart =
        (token != null && token.isNotEmpty) ? ', Token="$token"' : '';
    final mediaBrowserHeader =
        'MediaBrowser Client="Velox", Device="$deviceLabel", DeviceId="$deviceId", Version="1.3.0"$tokenPart';
    return {
      'Authorization': mediaBrowserHeader,
      'X-Emby-Authorization': mediaBrowserHeader,
      if (token != null && token.isNotEmpty) 'X-Emby-Token': token,
    };
  }

  static Future<ServerProbeResult> probeServer(
    String rawUrl, {
    bool allowInsecureSsl = false,
    Dio? dio,
  }) async {
    final normalized = normalizeServerUrl(rawUrl);
    if (normalized.isEmpty) {
      throw ArgumentError('Server URL cannot be empty');
    }
    final client = dio ?? createServerDio(allowInsecureSsl: allowInsecureSsl);

    final candidates = <String>['/emby', ''];
    Object? lastError;

    for (final prefix in candidates) {
      final url = '$normalized$prefix/System/Info/Public';
      try {
        final response = await client.get<dynamic>(url);
        if (response.statusCode == 200 && response.data is Map<String, dynamic>) {
          final data = response.data as Map<String, dynamic>;
          final productName = (data['ProductName'] as String?) ?? '';
          final serverName =
              (data['ServerName'] as String?) ?? Uri.parse(normalized).host;
          final version = (data['Version'] as String?) ?? '';
          final isJellyfin = productName.toLowerCase().contains('jellyfin');
          final isEmby = !isJellyfin &&
              (prefix == '/emby' ||
                  productName.toLowerCase().contains('emby') ||
                  productName.isEmpty);
          return ServerProbeResult(
            baseUrl: normalized,
            apiPrefix: prefix,
            serverType: isEmby ? ServerType.emby : ServerType.jellyfin,
            serverName: serverName,
            version: version,
          );
        }
      } catch (e) {
        lastError = e;
      }
    }
    throw Exception('Cannot reach Emby/Jellyfin server at $normalized: $lastError');
  }

  static Future<AuthResult> authenticate({
    required String baseUrl,
    required String apiPrefix,
    required String username,
    required String password,
    required String deviceId,
    required String deviceName,
    bool allowInsecureSsl = false,
    Dio? dio,
  }) async {
    final client = dio ?? createServerDio(allowInsecureSsl: allowInsecureSsl);
    final apiBase = apiPrefix.isEmpty ? baseUrl : '$baseUrl$apiPrefix';
    final response = await client.post<Map<String, dynamic>>(
      '$apiBase/Users/AuthenticateByName',
      data: {'Username': username, 'Pw': password},
      options: Options(
        headers: buildAuthHeaders(deviceId: deviceId, deviceName: deviceName),
      ),
    );
    final body = response.data;
    if (body == null || body['AccessToken'] == null) {
      throw Exception('Authentication failed: missing access token');
    }
    final user = (body['User'] as Map<String, dynamic>?) ?? const {};
    return AuthResult(
      accessToken: body['AccessToken'] as String,
      userId: (user['Id'] as String?) ?? '',
      username: (user['Name'] as String?) ?? username,
    );
  }

  Options get _opts => Options(headers: authHeaders);

  /// Lean fields for list/home/library calls (NO MediaSources or Chapters -> 5-10x faster!).
  static const _listFields =
      'PrimaryImageAspectRatio,ProductionYear,PremiereDate,CommunityRating,OfficialRating,Genres,ProviderIds,RecursiveItemCount,ChildCount,ParentId';

  Future<List<MediaItem>> getViews() async {
    final res = await _dio.get<Map<String, dynamic>>(
      '$_apiBase/Users/${server.userId}/Views',
      options: _opts,
    );
    return _parseItemsList(res.data);
  }

  Future<List<MediaItem>> getResumeItems({int limit = 20}) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '$_apiBase/Users/${server.userId}/Items/Resume',
      queryParameters: {
        'Limit': limit,
        'Recursive': true,
        'MediaTypes': 'Video',
        'Fields': _listFields,
        'ImageTypeLimit': 1,
        'EnableImageTypes': 'Primary,Backdrop,Thumb',
      },
      options: _opts,
    );
    return _parseItemsList(res.data);
  }

  Future<List<MediaItem>> getNextUp({int limit = 20}) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '$_apiBase/Shows/NextUp',
      queryParameters: {
        'UserId': server.userId,
        'Limit': limit,
        'Fields': _listFields,
        'ImageTypeLimit': 1,
        'EnableImageTypes': 'Primary,Backdrop,Thumb',
      },
      options: _opts,
    );
    return _parseItemsList(res.data);
  }

  Future<List<MediaItem>> getLatestItems(String parentId, {int limit = 20}) async {
    final res = await _dio.get<dynamic>(
      '$_apiBase/Users/${server.userId}/Items/Latest',
      queryParameters: {
        'ParentId': parentId,
        'Limit': limit,
        'Fields': _listFields,
        'ImageTypeLimit': 1,
        'EnableImageTypes': 'Primary,Backdrop',
      },
      options: _opts,
    );
    if (res.data is List) {
      final parsed = (res.data as List)
          .whereType<Map<String, dynamic>>()
          .map(MediaItem.fromJson)
          .toList();
      return deduplicateMediaItems(parsed);
    }
    return deduplicateMediaItems(_parseItemsList(res.data as Map<String, dynamic>?));
  }

  Future<List<MediaItem>> getTopRankedItems({
    String includeItemTypes = 'Movie',
    String sortBy = 'PlayCount,CommunityRating',
    int limit = 10,
  }) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '$_apiBase/Users/${server.userId}/Items',
      queryParameters: {
        'Recursive': true,
        'IncludeItemTypes': includeItemTypes,
        'SortBy': sortBy,
        'SortOrder': 'Descending',
        'Limit': limit * 2,
        'ImageTypeLimit': 1,
        'EnableImageTypes': 'Primary,Backdrop',
        'Fields': _listFields,
      },
      options: _opts,
    );
    return deduplicateMediaItems(_parseItemsList(res.data)).take(limit).toList();
  }

  static bool _streamMatchesLang(MediaStream st, Set<String> targets) {
    final l = (st.language ?? '').toLowerCase();
    final t = '${st.title ?? ''} ${st.displayTitle ?? ''}'.toLowerCase();
    return targets.any((target) =>
        l == target ||
        l.startsWith(target) ||
        (target == 'tha' && (l == 'th' || t.contains('thai') || t.contains('ไทย'))) ||
        (target == 'eng' && (l == 'en' || t.contains('english'))) ||
        (target == 'zho' &&
            (l == 'zh' ||
                l == 'chi' ||
                l == 'cmn' ||
                t.contains('chinese') ||
                t.contains('mandarin') ||
                t.contains('จีน'))) ||
        (target == 'jpn' && (l == 'ja' || t.contains('japanese') || t.contains('ญี่ปุ่น'))) ||
        (target == 'kor' && (l == 'ko' || t.contains('korean') || t.contains('เกาหลี'))));
  }

  Future<PagedMediaResult> getLibraryItemsPaged({
    required String parentId,
    String? includeItemTypes,
    String? filters,
    String? genreIds,
    String? audioLanguages,
    String? audioCodecs,
    String? subtitleLanguages,
    bool only4k = false,
    bool onlyHdr = false,
    bool onlyUnplayed = false,
    String sortBy = 'DateCreated',
    String sortOrder = 'Descending',
    int startIndex = 0,
    int limit = 60,
  }) async {
    final hasStreamFilter =
        (audioLanguages != null && audioLanguages.isNotEmpty) ||
            (audioCodecs != null && audioCodecs.isNotEmpty) ||
            (subtitleLanguages != null && subtitleLanguages.isNotEmpty) ||
            only4k ||
            onlyHdr;
    final filterParts = <String>[
      if (filters != null && filters.isNotEmpty) filters,
      if (onlyUnplayed) 'IsUnplayed',
    ];
    final res = await _dio.get<Map<String, dynamic>>(
      '$_apiBase/Users/${server.userId}/Items',
      queryParameters: {
        'ParentId': parentId,
        'Recursive': true,
        if (includeItemTypes != null && includeItemTypes.isNotEmpty)
          'IncludeItemTypes': includeItemTypes,
        if (filterParts.isNotEmpty) 'Filters': filterParts.join(','),
        if (genreIds != null && genreIds.isNotEmpty) 'GenreIds': genreIds,
        if (audioLanguages != null && audioLanguages.isNotEmpty)
          'AudioLanguages': audioLanguages,
        if (audioCodecs != null && audioCodecs.isNotEmpty)
          'AudioCodecs': audioCodecs,
        if (subtitleLanguages != null && subtitleLanguages.isNotEmpty)
          'SubtitleLanguages': subtitleLanguages,
        if (only4k) 'Is4K': true,
        if (onlyHdr) 'VideoTypes': 'Hdr10,Dovi,Hdr10Plus,Hlg',
        'SortBy': sortBy,
        'SortOrder': sortOrder,
        'StartIndex': startIndex,
        'Limit': limit,
        'Fields': hasStreamFilter ? '$_listFields,MediaStreams' : _listFields,
      },
      options: _opts,
    );
    final total = (res.data?['TotalRecordCount'] as num?)?.toInt() ?? 0;
    var items = deduplicateMediaItems(_parseItemsList(res.data));

    if (hasStreamFilter) {
      final audioLangTargets = (audioLanguages ?? '')
          .toLowerCase()
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toSet();
      final subLangTargets = (subtitleLanguages ?? '')
          .toLowerCase()
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toSet();
      final codecTargets = (audioCodecs ?? '')
          .toLowerCase()
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toSet();
      items = items.where((item) {
        final allStreams = item.mediaSources.expand((s) => s.streams).toList();
        if (allStreams.isEmpty) return true;
        final audioStreams = allStreams.where((s) => s.type == 'Audio').toList();
        final subStreams = allStreams.where((s) => s.type == 'Subtitle').toList();
        final videoStreams = allStreams.where((s) => s.type == 'Video').toList();

        final audioOk = audioLangTargets.isEmpty ||
            audioStreams.any((st) => _streamMatchesLang(st, audioLangTargets));
        final subOk = subLangTargets.isEmpty ||
            subStreams.any((st) => _streamMatchesLang(st, subLangTargets));
        final codecOk = codecTargets.isEmpty ||
            audioStreams.any((st) {
              final c = (st.codec ?? '').toLowerCase();
              return codecTargets.any((t) => c == t || c.contains(t));
            });
        final ok4k = !only4k ||
            videoStreams.any((st) => (st.width ?? 0) >= 3400 || (st.height ?? 0) >= 2000);
        final okHdr = !onlyHdr ||
            videoStreams.any((st) {
              final vr = (st.videoRange ?? '').toLowerCase();
              final dt = (st.displayTitle ?? '').toLowerCase();
              return (vr.isNotEmpty && vr != 'sdr') ||
                  dt.contains('hdr') ||
                  dt.contains('dolby vision') ||
                  dt.contains('dv');
            });
        return audioOk && subOk && codecOk && ok4k && okHdr;
      }).toList();
    }

    return PagedMediaResult(items: items, totalRecordCount: total);
  }

  Future<({List<String> languages, List<String> codecs})>
      getLibraryAudioFilters({required String parentId}) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '$_apiBase/Items/Filters2',
        queryParameters: {
          'UserId': server.userId,
          'ParentId': parentId,
          'Recursive': true,
        },
        options: _opts,
      );
      final data = res.data ?? const {};
      final rawLangs = (data['AudioLanguages'] as List?) ?? const [];
      final rawCodecs = (data['AudioCodecs'] as List?) ?? const [];
      final langs = rawLangs
          .map((e) => e is Map ? (e['Name'] ?? e['Id'] ?? '').toString() : e.toString())
          .map((s) => s.trim().toLowerCase())
          .where((s) => s.isNotEmpty)
          .toSet()
          .toList()
        ..sort();
      final codecs = rawCodecs
          .map((e) => e is Map ? (e['Name'] ?? e['Id'] ?? '').toString() : e.toString())
          .map((s) => s.trim().toLowerCase())
          .where((s) => s.isNotEmpty)
          .toSet()
          .toList()
        ..sort();
      return (languages: langs, codecs: codecs);
    } catch (_) {
      return (languages: const <String>[], codecs: const <String>[]);
    }
  }

  Future<List<MediaItem>> getGenres({required String parentId}) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '$_apiBase/Genres',
      queryParameters: {
        'UserId': server.userId,
        'ParentId': parentId,
        'Recursive': true,
        'SortBy': 'SortName',
        'SortOrder': 'Ascending',
      },
      options: _opts,
    );
    return _parseItemsList(res.data);
  }

  Future<MediaItem?> getRandomItem({
    required String parentId,
    String? includeItemTypes,
  }) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '$_apiBase/Users/${server.userId}/Items',
      queryParameters: {
        'ParentId': parentId,
        'Recursive': true,
        if (includeItemTypes != null && includeItemTypes.isNotEmpty)
          'IncludeItemTypes': includeItemTypes,
        'SortBy': 'Random',
        'Limit': 1,
        'Fields': _listFields,
      },
      options: _opts,
    );
    return _parseItemsList(res.data).firstOrNull;
  }

  Future<List<MediaItem>> getFavoriteItems({
    String? includeItemTypes,
    int limit = 100,
  }) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '$_apiBase/Users/${server.userId}/Items',
      queryParameters: {
        'Recursive': true,
        'Filters': 'IsFavorite',
        'IncludeItemTypes': includeItemTypes ?? 'Movie,Series,Episode',
        'SortBy': 'DateCreated,SortName',
        'SortOrder': 'Descending',
        'Limit': limit,
        'Fields': _listFields,
      },
      options: _opts,
    );
    return deduplicateMediaItems(_parseItemsList(res.data));
  }

  Future<List<MediaItem>> getLibraryItems({
    required String parentId,
    String? includeItemTypes,
    String sortBy = 'DateCreated',
    String sortOrder = 'Descending',
    int startIndex = 0,
    int limit = 120,
  }) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '$_apiBase/Users/${server.userId}/Items',
      queryParameters: {
        'ParentId': parentId,
        'Recursive': true,
        if (includeItemTypes != null && includeItemTypes.isNotEmpty)
          'IncludeItemTypes': includeItemTypes,
        'SortBy': sortBy,
        'SortOrder': sortOrder,
        'StartIndex': startIndex,
        'Limit': limit,
        'Fields': _listFields,
      },
      options: _opts,
    );
    return deduplicateMediaItems(_parseItemsList(res.data));
  }

  Future<List<MediaItem>> searchItems(String query, {int limit = 60}) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];
    final res = await _dio.get<Map<String, dynamic>>(
      '$_apiBase/Users/${server.userId}/Items',
      queryParameters: {
        'SearchTerm': trimmed,
        'Recursive': true,
        'IncludeItemTypes': 'Movie,Series,Episode',
        'Limit': limit,
        'Fields': _listFields,
      },
      options: _opts,
    );
    return deduplicateMediaItems(_parseItemsList(res.data));
  }

  Future<MediaItem> getPersonDetail(String personId) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '$_apiBase/Users/${server.userId}/Items/$personId',
      queryParameters: const {'Fields': 'Overview,PremiereDate,ProductionYear'},
      options: _opts,
    );
    return MediaItem.fromJson(res.data ?? const {});
  }

  Future<List<MediaItem>> _fetchPersonItemsByType(
    String personId, {
    required String itemType,
    required int limit,
    String sortBy = 'ProductionYear,CommunityRating,SortName',
  }) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '$_apiBase/Users/${server.userId}/Items',
        queryParameters: {
          'PersonIds': personId,
          'Recursive': true,
          'IncludeItemTypes': itemType,
          'SortBy': sortBy,
          'SortOrder': 'Descending',
          'Limit': limit,
          'Fields': _listFields,
        },
        options: _opts,
      );
      return deduplicateMediaItems(_parseItemsList(res.data));
    } catch (_) {
      return const [];
    }
  }

  /// Fetches Movies, Series, and Episodes in 3 parallel queries so episodes
  /// never consume the shared Limit and crowd out older Series/Movies.
  Future<
      ({
        List<MediaItem> movies,
        List<MediaItem> series,
        List<MediaItem> episodes,
      })> getPersonWorks(
    String personId, {
    int limitPerType = 100,
  }) async {
    final results = await Future.wait<List<MediaItem>>([
      _fetchPersonItemsByType(
        personId,
        itemType: 'Movie',
        limit: limitPerType,
      ),
      _fetchPersonItemsByType(
        personId,
        itemType: 'Series',
        limit: limitPerType,
      ),
      _fetchPersonItemsByType(
        personId,
        itemType: 'Episode',
        limit: 60,
        sortBy: 'PremiereDate,ProductionYear,SortName',
      ),
    ]);
    return (
      movies: results[0],
      series: results[1],
      episodes: results[2],
    );
  }

  Future<List<MediaItem>> getPersonItems(String personId, {int limit = 100}) async {
    final works = await getPersonWorks(personId, limitPerType: limit);
    return [...works.movies, ...works.series, ...works.episodes];
  }


  Future<List<MediaItem>> getSimilarItems(String itemId, {int limit = 16}) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '$_apiBase/Items/$itemId/Similar',
        queryParameters: {
          'UserId': server.userId,
          'Limit': limit,
          'Fields': _listFields,
        },
        options: _opts,
      );
      return deduplicateMediaItems(_parseItemsList(res.data));
    } catch (_) {
      return const [];
    }
  }

  /// Auto-discovers every duplicate/alternate version of the same movie on the
  /// server using TMDB/IMDb ProviderIds so version switching works from ANY screen.
  Future<List<String>> findAlternateVersions(MediaItem item) async {
    if (!item.isPlayable || item.isEpisode) return [item.id];
    String? providerQuery;
    for (final e in item.providerIds.entries) {
      final k = e.key.toLowerCase();
      final v = e.value.trim();
      if (v.isEmpty) continue;
      if (k == 'tmdb') {
        providerQuery = 'tmdb.$v';
        break;
      } else if (k == 'imdb' && providerQuery == null) {
        providerQuery = 'imdb.$v';
      }
    }
    if (providerQuery == null) return [item.id];
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '$_apiBase/Users/${server.userId}/Items',
        queryParameters: {
          'Recursive': true,
          'IncludeItemTypes': item.type,
          'AnyProviderIdEquals': providerQuery,
          'Limit': 12,
        },
        options: _opts,
      );
      final found = _parseItemsList(res.data)
          .map((e) => e.id)
          .where((id) => id.isNotEmpty)
          .toList();
      if (!found.contains(item.id)) found.insert(0, item.id);
      return found;
    } catch (_) {
      return [item.id];
    }
  }

  Future<MediaItem> getItemDetail(String itemId) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '$_apiBase/Users/${server.userId}/Items/$itemId',
      queryParameters: const {
        'Fields':
            'Overview,Genres,People,MediaSources,MediaStreams,Studios,Chapters,ProductionYear,PremiereDate,DateCreated,ProviderIds,RecursiveItemCount,ChildCount',
      },
      options: _opts,
    );
    return MediaItem.fromJson(res.data ?? const {});
  }

  Future<List<MediaItem>> getSeasons(String seriesId) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '$_apiBase/Shows/$seriesId/Seasons',
      queryParameters: {
        'UserId': server.userId,
        'Fields': 'ItemCounts,PrimaryImageAspectRatio,Overview,ProductionYear,PremiereDate',
      },
      options: _opts,
    );
    return _parseItemsList(res.data);
  }

  Future<List<MediaItem>> getEpisodes(String seriesId, {String? seasonId}) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '$_apiBase/Shows/$seriesId/Episodes',
      queryParameters: {
        'UserId': server.userId,
        if (seasonId != null && seasonId.isNotEmpty) 'SeasonId': seasonId,
        'Fields': 'Overview,MediaSources,MediaStreams,PrimaryImageAspectRatio,Chapters,ProductionYear,PremiereDate,DateCreated',
      },
      options: _opts,
    );
    return _parseItemsList(res.data);
  }

  Future<void> setPlayed(String itemId, bool played) async {
    final url = '$_apiBase/Users/${server.userId}/PlayedItems/$itemId';
    if (played) {
      await _dio.post<void>(url, options: _opts);
    } else {
      await _dio.delete<void>(url, options: _opts);
    }
  }

  Future<void> setFavorite(String itemId, bool favorite) async {
    final url = '$_apiBase/Users/${server.userId}/FavoriteItems/$itemId';
    if (favorite) {
      await _dio.post<void>(url, options: _opts);
    } else {
      await _dio.delete<void>(url, options: _opts);
    }
  }

  Future<PlaybackInfoResult> getPlaybackInfo(
    String itemId, {
    String? mediaSourceId,
    int? maxStreamingBitrate,
    int? audioStreamIndex,
    int? subtitleStreamIndex,
  }) async {
    final isTranscodeForced = maxStreamingBitrate != null;
    final payload = <String, dynamic>{
      'UserId': server.userId,
      if (mediaSourceId != null && mediaSourceId.isNotEmpty)
        'MediaSourceId': mediaSourceId,
      'MaxStreamingBitrate': ?maxStreamingBitrate,
      'AudioStreamIndex': ?audioStreamIndex,
      'SubtitleStreamIndex': ?subtitleStreamIndex,
      'EnableDirectPlay': !isTranscodeForced,
      'EnableDirectStream': !isTranscodeForced,
      'EnableTranscoding': true,
      'AutoOpenLiveStream': true,
      'DeviceProfile': buildDeviceProfile(
        maxStreamingBitrate: maxStreamingBitrate ?? 140000000,
      ),
    };

    final res = await _dio.post<Map<String, dynamic>>(
      '$_apiBase/Items/$itemId/PlaybackInfo',
      queryParameters: {'UserId': server.userId},
      data: payload,
      options: _opts,
    );
    return PlaybackInfoResult.fromJson(res.data ?? const {});
  }

  static Map<String, dynamic> buildDeviceProfile({
    required int maxStreamingBitrate,
  }) {
    return {
      'Name': 'Velox libmpv',
      'MaxStreamingBitrate': maxStreamingBitrate,
      'MaxStaticBitrate': maxStreamingBitrate,
      'DirectPlayProfiles': [
        {
          'Container': 'mkv,mp4,m4v,mov,webm,ts,m2ts,avi,flv',
          'Type': 'Video',
          'VideoCodec': 'h264,hevc,h265,av1,vp9,vp8,mpeg4,mpeg2video',
          'AudioCodec': 'aac,mp3,ac3,eac3,dts,truehd,flac,opus,vorbis,pcm',
        },
      ],
      'TranscodingProfiles': [
        {
          'Container': 'ts',
          'Type': 'Video',
          'VideoCodec': 'h264,hevc',
          'AudioCodec': 'aac,mp3,ac3',
          'Protocol': 'hls',
          'Context': 'Streaming',
          'MaxAudioChannels': '6',
          'BreakOnNonKeyFrames': true,
        },
      ],
      'SubtitleProfiles': [
        {'Format': 'ass', 'Method': 'External'},
        {'Format': 'ssa', 'Method': 'External'},
        {'Format': 'srt', 'Method': 'External'},
        {'Format': 'subrip', 'Method': 'External'},
        {'Format': 'vtt', 'Method': 'External'},
        {'Format': 'pgssub', 'Method': 'Embed'},
        {'Format': 'dvdsub', 'Method': 'Embed'},
      ],
    };
  }

  String buildDirectStreamUrl(
    String itemId,
    String mediaSourceId, {
    MediaSource? source,
    String? playSessionId,
  }) {
    final serverDirectUrl = source?.directStreamUrl;
    if (serverDirectUrl != null && serverDirectUrl.isNotEmpty) {
      return buildTranscodingUrl(serverDirectUrl);
    }
    final ext = source?.container?.split(',').first.trim();
    final streamSegment =
        (ext != null && ext.isNotEmpty) ? 'stream.$ext' : 'stream';
    final params = <String, String>{
      'Static': 'true',
      'MediaSourceId': mediaSourceId,
      'DeviceId': deviceId,
      if (playSessionId != null && playSessionId.isNotEmpty)
        'PlaySessionId': playSessionId,
      'api_key': token,
    };
    final qs = params.entries
        .map((e) => '${e.key}=${Uri.encodeQueryComponent(e.value)}')
        .join('&');
    return '$_apiBase/Videos/$itemId/$streamSegment?$qs';
  }

  String buildTranscodingUrl(String transcodingUrl) {
    String resolved;
    if (transcodingUrl.startsWith('http://') ||
        transcodingUrl.startsWith('https://')) {
      resolved = transcodingUrl;
    } else if (transcodingUrl.startsWith('/emby/') &&
        server.apiPrefix == '/emby') {
      resolved = '${server.baseUrl}$transcodingUrl';
    } else if (transcodingUrl.startsWith('/')) {
      resolved = '$_apiBase$transcodingUrl';
    } else {
      resolved = '$_apiBase/$transcodingUrl';
    }

    final uri = Uri.parse(resolved);
    if (uri.queryParameters.containsKey('api_key') ||
        uri.queryParameters.containsKey('ApiKey')) {
      return resolved;
    }
    final sep = resolved.contains('?') ? '&' : '?';
    return '$resolved${sep}api_key=${Uri.encodeQueryComponent(token)}';
  }

  String buildExternalSubtitleUrl(
    String itemId,
    String mediaSourceId,
    MediaStream stream,
  ) {
    if (stream.deliveryUrl != null && stream.deliveryUrl!.isNotEmpty) {
      return buildTranscodingUrl(stream.deliveryUrl!);
    }
    final codec = (stream.codec ?? 'srt').toLowerCase();
    final ext = codec == 'subrip' ? 'srt' : codec;
    final encodedToken = Uri.encodeQueryComponent(token);
    return '$_apiBase/Videos/$itemId/$mediaSourceId/Subtitles/${stream.index}/0/Stream.$ext?api_key=$encodedToken';
  }

  String buildImageUrl(
    String itemId, {
    String type = 'Primary',
    String? tag,
    int maxWidth = 480,
  }) {
    final query = <String, String>{
      'maxWidth': '$maxWidth',
      'quality': '90',
      if (tag != null && tag.isNotEmpty) 'tag': tag,
    };
    final qs = query.entries
        .map((e) => '${e.key}=${Uri.encodeQueryComponent(e.value)}')
        .join('&');
    return '$_apiBase/Items/$itemId/Images/$type?$qs';
  }

  Future<void> reportPlaybackStart({
    required String itemId,
    required String mediaSourceId,
    required String playSessionId,
    required int positionTicks,
    required bool isTranscoding,
  }) async {
    try {
      await _dio.post<void>(
        '$_apiBase/Sessions/Playing',
        data: {
          'ItemId': itemId,
          'MediaSourceId': mediaSourceId,
          'PlaySessionId': playSessionId,
          'PositionTicks': positionTicks,
          'PlayMethod': isTranscoding ? 'Transcode' : 'DirectStream',
          'CanSeek': true,
          'IsPaused': false,
        },
        options: _opts,
      );
    } catch (_) {}
  }

  Future<void> reportPlaybackProgress({
    required String itemId,
    required String mediaSourceId,
    required String playSessionId,
    required int positionTicks,
    required bool isPaused,
    required bool isTranscoding,
  }) async {
    try {
      await _dio.post<void>(
        '$_apiBase/Sessions/Playing/Progress',
        data: {
          'ItemId': itemId,
          'MediaSourceId': mediaSourceId,
          'PlaySessionId': playSessionId,
          'PositionTicks': positionTicks,
          'PlayMethod': isTranscoding ? 'Transcode' : 'DirectStream',
          'CanSeek': true,
          'IsPaused': isPaused,
        },
        options: _opts,
      );
    } catch (_) {}
  }

  Future<void> reportPlaybackStopped({
    required String itemId,
    required String mediaSourceId,
    required String playSessionId,
    required int positionTicks,
  }) async {
    await _dio.post<void>(
      '$_apiBase/Sessions/Playing/Stopped',
      data: {
        'ItemId': itemId,
        'MediaSourceId': mediaSourceId,
        'PlaySessionId': playSessionId,
        'PositionTicks': positionTicks,
      },
      options: _opts,
    );
  }

  Future<void> stopActiveEncodings(String playSessionId) async {
    if (playSessionId.isEmpty) return;
    try {
      await _dio.delete<void>(
        '$_apiBase/Videos/ActiveEncodings',
        queryParameters: {
          'deviceId': deviceId,
          'playSessionId': playSessionId,
        },
        options: _opts,
      );
    } catch (_) {}
  }

  List<MediaItem> _parseItemsList(Map<String, dynamic>? body) {
    if (body == null) return const [];
    final items = (body['Items'] as List?) ?? const [];
    return items
        .whereType<Map<String, dynamic>>()
        .map(MediaItem.fromJson)
        .toList();
  }

  Future<List<Map<String, dynamic>>> getActiveSessions() async {
    try {
      final res = await _dio.get<dynamic>(
        '$_apiBase/Sessions',
        options: _opts,
      );
      final data = res.data;
      if (data is List) {
        return data
            .whereType<Map>()
            .map((m) => Map<String, dynamic>.from(m))
            .where((m) => m['NowPlayingItem'] != null)
            .toList();
      }
      return const [];
    } catch (_) {
      return const [];
    }
  }

  Future<bool> triggerLibraryRefresh() async {
    try {
      await _dio.post<void>('$_apiBase/Library/Refresh', options: _opts);
      return true;
    } catch (_) {
      return false;
    }
  }

}
