import 'package:dio/dio.dart';

class SeerrEndpoint {
  const SeerrEndpoint({
    required this.id,
    required this.name,
    required this.baseUrl,
  });

  final String id;
  final String name;
  final String baseUrl;

  static const List<SeerrEndpoint> defaults = [
    SeerrEndpoint(
      id: 'seerr_5055',
      name: 'Seerr (5055)',
      baseUrl: 'http://poid0020.synology.me:5055',
    ),
    SeerrEndpoint(
      id: 'jellyseerr_5056',
      name: 'Jellyseerr (5056)',
      baseUrl: 'http://poid0020.synology.me:5056',
    ),
  ];
}

class SeerrMediaItem {
  const SeerrMediaItem({
    required this.id,
    required this.mediaType,
    required this.title,
    this.overview,
    this.releaseYear,
    this.posterPath,
    this.voteAverage,
    this.mediaStatus,
  });

  final int id;
  final String mediaType; // 'movie' or 'tv'
  final String title;
  final String? overview;
  final String? releaseYear;
  final String? posterPath;
  final double? voteAverage;
  final int? mediaStatus; // 1=Unknown, 2=Pending, 3=Processing, 4=Partial, 5=Available

  String? get posterUrl => (posterPath != null && posterPath!.isNotEmpty)
      ? 'https://image.tmdb.org/t/p/w342$posterPath'
      : null;

  bool get isAvailable => mediaStatus == 5;
  bool get isPending => mediaStatus == 2 || mediaStatus == 3;
  bool get isPartial => mediaStatus == 4;

  factory SeerrMediaItem.fromJson(Map<String, dynamic> json) {
    final mediaType = (json['mediaType'] as String?) ??
        (json['title'] != null ? 'movie' : 'tv');
    final title = (json['title'] as String?) ??
        (json['name'] as String?) ??
        (json['originalTitle'] as String?) ??
        (json['originalName'] as String?) ??
        'Untitled';
    final date = (json['releaseDate'] as String?) ??
        (json['firstAirDate'] as String?) ??
        '';
    final year = date.length >= 4 ? date.substring(0, 4) : null;
    final mediaInfo = json['mediaInfo'] as Map<String, dynamic>?;
    return SeerrMediaItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      mediaType: mediaType,
      title: title,
      overview: json['overview'] as String?,
      releaseYear: year,
      posterPath: json['posterPath'] as String?,
      voteAverage: (json['voteAverage'] as num?)?.toDouble(),
      mediaStatus: (mediaInfo?['status'] as num?)?.toInt(),
    );
  }
}

class SeerrRequestRecord {
  const SeerrRequestRecord({
    required this.id,
    required this.mediaType,
    required this.tmdbId,
    required this.status,
    required this.mediaStatus,
    this.requestedBy,
    this.createdAt,
  });

  final int id;
  final String mediaType;
  final int tmdbId;
  final int status; // 1=Pending, 2=Approved, 3=Declined
  final int mediaStatus; // 1..5
  final String? requestedBy;
  final String? createdAt;

  factory SeerrRequestRecord.fromJson(Map<String, dynamic> json) {
    final media = (json['media'] as Map<String, dynamic>?) ?? const {};
    final reqBy = (json['requestedBy'] as Map<String, dynamic>?) ?? const {};
    return SeerrRequestRecord(
      id: (json['id'] as num?)?.toInt() ?? 0,
      mediaType: (json['type'] as String?) ?? 'movie',
      tmdbId: (media['tmdbId'] as num?)?.toInt() ?? 0,
      status: (json['status'] as num?)?.toInt() ?? 1,
      mediaStatus: (media['status'] as num?)?.toInt() ?? 1,
      requestedBy: (reqBy['displayName'] as String?) ??
          (reqBy['jellyfinUsername'] as String?) ??
          (reqBy['email'] as String?),
      createdAt: json['createdAt'] as String?,
    );
  }
}

class SeerrApi {
  SeerrApi({
    required this.baseUrl,
    this.cookie,
    this.apiKey,
    Dio? dio,
  }) : _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 12),
                receiveTimeout: const Duration(seconds: 20),
                headers: const {'Accept': 'application/json'},
              ),
            );

  final String baseUrl;
  final String? cookie;
  final String? apiKey;
  final Dio _dio;

  String get _cleanBase =>
      baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl;

  Options get _opts => Options(
        headers: {
          if (cookie != null && cookie!.isNotEmpty) 'Cookie': cookie,
          if (apiKey != null && apiKey!.isNotEmpty) 'X-Api-Key': apiKey,
        },
      );

  static Future<String> signInWithMediaServer({
    required String baseUrl,
    required String username,
    required String password,
    Dio? dio,
  }) async {
    final cleanBase =
        baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl;
    final client = dio ??
        Dio(
          BaseOptions(
            connectTimeout: const Duration(seconds: 12),
            receiveTimeout: const Duration(seconds: 20),
          ),
        );
    final res = await client.post<dynamic>(
      '$cleanBase/api/v1/auth/jellyfin',
      data: {'username': username.trim(), 'password': password},
    );
    final setCookies = res.headers['set-cookie'] ?? const <String>[];
    final cookieHeader = setCookies
        .map((c) => c.split(';').first.trim())
        .where((c) => c.isNotEmpty)
        .join('; ');
    if (cookieHeader.isEmpty) {
      throw Exception('Login succeeded but no session cookie returned');
    }
    return cookieHeader;
  }

  Future<List<SeerrMediaItem>> getTrending({String language = 'th'}) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '$_cleanBase/api/v1/discover/trending',
      queryParameters: {'page': 1, 'language': language},
      options: _opts,
    );
    return _parseResults(res.data);
  }

  Future<List<SeerrMediaItem>> search(
    String query, {
    String language = 'th',
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];
    final res = await _dio.get<Map<String, dynamic>>(
      '$_cleanBase/api/v1/search',
      queryParameters: {'query': trimmed, 'page': 1, 'language': language},
      options: _opts,
    );
    return _parseResults(res.data);
  }

  Future<void> requestMedia({
    required String mediaType,
    required int mediaId,
    dynamic seasons,
  }) async {
    final data = <String, dynamic>{
      'mediaType': mediaType,
      'mediaId': mediaId,
      if (mediaType == 'tv') 'seasons': seasons ?? 'all',
    };
    await _dio.post<dynamic>(
      '$_cleanBase/api/v1/request',
      data: data,
      options: _opts,
    );
  }

  Future<List<SeerrRequestRecord>> getRequests({int take = 30}) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '$_cleanBase/api/v1/request',
      queryParameters: {'take': take, 'skip': 0, 'sort': 'added'},
      options: _opts,
    );
    final results = (res.data?['results'] as List?) ?? const [];
    return results
        .whereType<Map<String, dynamic>>()
        .map(SeerrRequestRecord.fromJson)
        .toList();
  }

  List<SeerrMediaItem> _parseResults(Map<String, dynamic>? body) {
    if (body == null) return const [];
    final list = (body['results'] as List?) ?? const [];
    return list
        .whereType<Map<String, dynamic>>()
        .where((m) {
          final mt = m['mediaType'] as String?;
          return mt == null || mt == 'movie' || mt == 'tv';
        })
        .map(SeerrMediaItem.fromJson)
        .toList();
  }
}
