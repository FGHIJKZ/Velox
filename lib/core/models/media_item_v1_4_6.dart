const int kTicksPerSecond = 10000000;

enum QualityPreset {
  autoDirect(label: 'Auto (Direct Play)', maxBitrate: null),
  p1080High(label: '1080p • 20 Mbps', maxBitrate: 20000000),
  p1080Mid(label: '1080p • 8 Mbps', maxBitrate: 8000000),
  p720(label: '720p • 4 Mbps', maxBitrate: 4000000),
  p480(label: '480p • 1.5 Mbps', maxBitrate: 1500000);

  const QualityPreset({required this.label, required this.maxBitrate});

  final String label;
  final int? maxBitrate;

  bool get isDirect => maxBitrate == null;
}

class MediaChapter {
  const MediaChapter({
    required this.name,
    required this.startPositionTicks,
    this.markerType,
  });

  final String name;
  final int startPositionTicks;
  final String? markerType;

  Duration get startPosition =>
      Duration(microseconds: (startPositionTicks / 10).round());

  bool get isIntroStart {
    final mt = (markerType ?? '').toLowerCase();
    final n = name.toLowerCase().trim();
    return mt == 'introstart' ||
        n == 'intro' ||
        n == 'opening' ||
        n == 'op' ||
        n == 'opening credits';
  }

  bool get isIntroEnd => (markerType ?? '').toLowerCase() == 'introend';

  bool get isCreditsStart {
    final mt = (markerType ?? '').toLowerCase();
    final n = name.toLowerCase().trim();
    return mt == 'creditsstart' ||
        n == 'credits' ||
        n == 'end credits' ||
        n == 'outro' ||
        n == 'ending' ||
        n == 'ed';
  }

  factory MediaChapter.fromJson(Map<String, dynamic> json) {
    return MediaChapter(
      name: (json['Name'] as String?) ?? 'Chapter',
      startPositionTicks: (json['StartPositionTicks'] as num?)?.toInt() ?? 0,
      markerType: json['MarkerType'] as String?,
    );
  }
}

class MediaStream {
  const MediaStream({
    required this.index,
    required this.type,
    this.codec,
    this.language,
    this.displayTitle,
    this.title,
    this.isDefault = false,
    this.isForced = false,
    this.isExternal = false,
    this.width,
    this.height,
    this.channels,
    this.deliveryUrl,
    this.bitRate,
    this.averageFrameRate,
    this.videoRange,
    this.profile,
    this.bitDepth,
    this.pixelFormat,
  });

  final int index;
  final String type;
  final String? codec;
  final String? language;
  final String? displayTitle;
  final String? title;
  final bool isDefault;
  final bool isForced;
  final bool isExternal;
  final int? width;
  final int? height;
  final int? channels;
  final String? deliveryUrl;
  final int? bitRate;
  final double? averageFrameRate;
  final String? videoRange;
  final String? profile;
  final int? bitDepth;
  final String? pixelFormat;

  String get label {
    if (displayTitle != null && displayTitle!.trim().isNotEmpty) {
      return displayTitle!.trim();
    }
    final parts = <String>[
      if (title != null && title!.isNotEmpty) title!,
      if (language != null && language!.isNotEmpty) language!.toUpperCase(),
      if (codec != null && codec!.isNotEmpty) codec!.toUpperCase(),
      if (isExternal) 'EXT',
    ];
    return parts.isEmpty ? 'Track #$index' : parts.join(' • ');
  }

  factory MediaStream.fromJson(Map<String, dynamic> json) {
    return MediaStream(
      index: (json['Index'] as num?)?.toInt() ?? 0,
      type: (json['Type'] as String?) ?? '',
      codec: json['Codec'] as String?,
      language: json['Language'] as String?,
      displayTitle: json['DisplayTitle'] as String?,
      title: json['Title'] as String?,
      isDefault: (json['IsDefault'] as bool?) ?? false,
      isForced: (json['IsForced'] as bool?) ?? false,
      isExternal: (json['IsExternal'] as bool?) ?? false,
      width: (json['Width'] as num?)?.toInt(),
      height: (json['Height'] as num?)?.toInt(),
      channels: (json['Channels'] as num?)?.toInt(),
      deliveryUrl: json['DeliveryUrl'] as String?,
      bitRate: (json['BitRate'] as num?)?.toInt(),
      averageFrameRate: (json['AverageFrameRate'] as num?)?.toDouble() ??
          (json['RealFrameRate'] as num?)?.toDouble(),
      videoRange: (json['VideoRange'] as String?) ??
          (json['VideoRangeType'] as String?),
      profile: json['Profile'] as String?,
      bitDepth: (json['BitDepth'] as num?)?.toInt(),
      pixelFormat: json['PixelFormat'] as String?,
    );
  }
}

class MediaSource {
  const MediaSource({
    required this.id,
    required this.name,
    this.container,
    this.sizeBytes,
    this.bitrate,
    this.supportsDirectStream = true,
    this.supportsDirectPlay = true,
    this.supportsTranscoding = true,
    this.directStreamUrl,
    this.transcodingUrl,
    this.streams = const [],
  });

  final String id;
  final String name;
  final String? container;
  final int? sizeBytes;
  final int? bitrate;
  final bool supportsDirectStream;
  final bool supportsDirectPlay;
  final bool supportsTranscoding;
  final String? directStreamUrl;
  final String? transcodingUrl;
  final List<MediaStream> streams;

  List<MediaStream> get videoStreams =>
      streams.where((s) => s.type == 'Video').toList();
  List<MediaStream> get audioStreams =>
      streams.where((s) => s.type == 'Audio').toList();
  List<MediaStream> get subtitleStreams =>
      streams.where((s) => s.type == 'Subtitle').toList();
  List<MediaStream> get externalSubtitles =>
      subtitleStreams.where((s) => s.isExternal).toList();

  String get resolutionLabel {
    final v = videoStreams.firstOrNull;
    if (v == null || v.height == null) return container?.toUpperCase() ?? 'Video';
    final h = v.height!;
    final res = h >= 2000
        ? '4K'
        : h >= 1000
            ? '1080p'
            : h >= 700
                ? '720p'
                : '${h}p';
    final codec = v.codec?.toUpperCase();
    return codec == null ? res : '$res • $codec';
  }

  String get sizeLabel {
    final bytes = sizeBytes;
    if (bytes == null || bytes <= 0) return '';
    final gb = bytes / (1024 * 1024 * 1024);
    if (gb >= 1) return '${gb.toStringAsFixed(2)} GB';
    final mb = bytes / (1024 * 1024);
    return '${mb.toStringAsFixed(0)} MB';
  }

  factory MediaSource.fromJson(Map<String, dynamic> json) {
    final rawStreams = (json['MediaStreams'] as List?) ?? const [];
    return MediaSource(
      id: (json['Id'] as String?) ?? '',
      name: (json['Name'] as String?) ?? 'Default',
      container: json['Container'] as String?,
      sizeBytes: (json['Size'] as num?)?.toInt(),
      bitrate: (json['Bitrate'] as num?)?.toInt(),
      supportsDirectStream: (json['SupportsDirectStream'] as bool?) ?? true,
      supportsDirectPlay: (json['SupportsDirectPlay'] as bool?) ?? true,
      supportsTranscoding: (json['SupportsTranscoding'] as bool?) ?? true,
      directStreamUrl: json['DirectStreamUrl'] as String?,
      transcodingUrl: json['TranscodingUrl'] as String?,
      streams: rawStreams
          .whereType<Map<String, dynamic>>()
          .map(MediaStream.fromJson)
          .toList(),
    );
  }
}

class PlaybackInfoResult {
  const PlaybackInfoResult({
    required this.playSessionId,
    required this.mediaSources,
  });

  final String playSessionId;
  final List<MediaSource> mediaSources;

  factory PlaybackInfoResult.fromJson(Map<String, dynamic> json) {
    final sources = (json['MediaSources'] as List?) ?? const [];
    return PlaybackInfoResult(
      playSessionId: (json['PlaySessionId'] as String?) ?? '',
      mediaSources: sources
          .whereType<Map<String, dynamic>>()
          .map(MediaSource.fromJson)
          .toList(),
    );
  }
}

class PersonCredit {
  const PersonCredit({
    required this.id,
    required this.name,
    this.role,
    this.type,
    this.primaryImageTag,
  });

  final String id;
  final String name;
  final String? role;
  final String? type;
  final String? primaryImageTag;

  factory PersonCredit.fromJson(Map<String, dynamic> json) {
    return PersonCredit(
      id: (json['Id'] as String?) ?? '',
      name: (json['Name'] as String?) ?? '',
      role: json['Role'] as String?,
      type: json['Type'] as String?,
      primaryImageTag: json['PrimaryImageTag'] as String?,
    );
  }
}

class MediaItem {
  const MediaItem({
    required this.id,
    required this.name,
    required this.type,
    this.overview,
    this.productionYear,
    this.premiereDate,
    this.dateCreated,
    this.communityRating,
    this.officialRating,
    this.runtimeTicks,
    this.playbackPositionTicks = 0,
    this.played = false,
    this.isFavorite = false,
    this.playedPercentage,
    this.seriesId,
    this.seriesName,
    this.seasonId,
    this.parentIndexNumber,
    this.indexNumber,
    this.primaryImageTag,
    this.logoImageTag,
    this.backdropImageTag,
    this.parentBackdropItemId,
    this.parentBackdropImageTag,
    this.collectionType,
    this.episodeCount,
    this.providerIds = const {},
    this.alternateItemIds = const [],
    this.genres = const [],
    this.people = const [],
    this.mediaSources = const [],
    this.chapters = const [],
  });

  final String id;
  final String name;
  final String type;
  final String? overview;
  final int? productionYear;
  final String? premiereDate;
  final String? dateCreated;
  final double? communityRating;
  final String? officialRating;
  final int? runtimeTicks;
  final int playbackPositionTicks;
  final bool played;
  final bool isFavorite;
  final double? playedPercentage;
  final String? seriesId;
  final String? seriesName;
  final String? seasonId;
  final int? parentIndexNumber;
  final int? indexNumber;
  final String? primaryImageTag;
  final String? logoImageTag;
  final String? backdropImageTag;
  final String? parentBackdropItemId;
  final String? parentBackdropImageTag;
  final String? collectionType;
  final int? episodeCount;
  final Map<String, String> providerIds;
  final List<String> alternateItemIds;
  final List<String> genres;
  final List<PersonCredit> people;
  final List<MediaSource> mediaSources;
  final List<MediaChapter> chapters;

  bool get isPlayable => type == 'Movie' || type == 'Episode' || type == 'Video';
  bool get isSeries => type == 'Series';
  bool get isEpisode => type == 'Episode';

  /// Canonical deduplication key across multi-version/multi-language duplicates
  /// (prefers TMDB/IMDB ProviderIds, falls back to normalized title + year).
  String get dedupKey {
    final tmdb = (providerIds['Tmdb'] ?? providerIds['tmdb'] ?? '').trim();
    if (tmdb.isNotEmpty) return '${type.toLowerCase()}:tmdb:$tmdb';
    final imdb = (providerIds['Imdb'] ?? providerIds['imdb'] ?? '').trim();
    if (imdb.isNotEmpty) return '${type.toLowerCase()}:imdb:$imdb';
    final norm = name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    return '${type.toLowerCase()}:title:$norm|${effectiveYear ?? ''}';
  }

  int get versionCount =>
      alternateItemIds.length > 1 ? alternateItemIds.length : 1;

  int? get effectiveYear {
    if (productionYear != null && productionYear! > 1800) return productionYear;
    final pd = premiereDate;
    if (pd != null && pd.length >= 4) {
      return int.tryParse(pd.substring(0, 4));
    }
    return null;
  }

  String get yearOrTypeLabel {
    final y = effectiveYear;
    return y != null ? '$y' : type;
  }

  Duration get runtime =>
      Duration(microseconds: ((runtimeTicks ?? 0) / 10).round());

  Duration get resumePosition =>
      Duration(microseconds: (playbackPositionTicks / 10).round());

  ({Duration start, Duration end})? get introSkipWindow {
    if (chapters.isEmpty) return null;
    for (var i = 0; i < chapters.length; i++) {
      if (chapters[i].isIntroStart) {
        final start = chapters[i].startPosition;
        Duration? end;
        for (var j = i + 1; j < chapters.length; j++) {
          if (chapters[j].isIntroEnd ||
              chapters[j].startPosition > start + const Duration(seconds: 15)) {
            end = chapters[j].startPosition;
            break;
          }
        }
        end ??= start + const Duration(seconds: 90);
        if (end > start) return (start: start, end: end);
      }
    }
    return null;
  }

  Duration? get creditsSkipStart {
    for (final ch in chapters) {
      if (ch.isCreditsStart && ch.startPosition > const Duration(seconds: 30)) {
        return ch.startPosition;
      }
    }
    return null;
  }

  double get progressFraction {
    if (playedPercentage != null) {
      return (playedPercentage! / 100.0).clamp(0.0, 1.0);
    }
    if (runtimeTicks == null || runtimeTicks! <= 0 || playbackPositionTicks <= 0) {
      return 0.0;
    }
    return (playbackPositionTicks / runtimeTicks!).clamp(0.0, 1.0);
  }

  String get episodeCode {
    if (!isEpisode) return '';
    final s = parentIndexNumber != null
        ? 'S${parentIndexNumber!.toString().padLeft(2, '0')}'
        : '';
    final e = indexNumber != null
        ? 'E${indexNumber!.toString().padLeft(2, '0')}'
        : '';
    return '$s$e';
  }

  String get displaySubtitle {
    final y = effectiveYear;
    if (isEpisode) {
      final code = episodeCode;
      final parts = <String>[
        if (seriesName != null && seriesName!.isNotEmpty) seriesName!,
        if (code.isNotEmpty) code,
        if (y != null) '$y',
      ];
      return parts.join(' • ');
    }
    final parts = <String>[
      if (y != null) '$y',
      if (runtimeTicks != null && runtimeTicks! > 0) _formatDuration(runtime),
      if (communityRating != null) '★ ${communityRating!.toStringAsFixed(1)}',
    ];
    return parts.join(' • ');
  }

  String get backdropItemId =>
      backdropImageTag != null ? id : (parentBackdropItemId ?? id);

  String? get effectiveBackdropTag =>
      backdropImageTag ?? parentBackdropImageTag;

  MediaItem copyWith({
    bool? played,
    bool? isFavorite,
    int? playbackPositionTicks,
    List<String>? alternateItemIds,
  }) {
    return MediaItem(
      id: id,
      name: name,
      type: type,
      overview: overview,
      productionYear: productionYear,
      premiereDate: premiereDate,
      communityRating: communityRating,
      officialRating: officialRating,
      runtimeTicks: runtimeTicks,
      playbackPositionTicks:
          playbackPositionTicks ?? this.playbackPositionTicks,
      played: played ?? this.played,
      isFavorite: isFavorite ?? this.isFavorite,
      playedPercentage: playedPercentage,
      seriesId: seriesId,
      seriesName: seriesName,
      seasonId: seasonId,
      parentIndexNumber: parentIndexNumber,
      indexNumber: indexNumber,
      primaryImageTag: primaryImageTag,
      logoImageTag: logoImageTag,
      backdropImageTag: backdropImageTag,
      parentBackdropItemId: parentBackdropItemId,
      parentBackdropImageTag: parentBackdropImageTag,
      collectionType: collectionType,
      episodeCount: episodeCount,
      providerIds: providerIds,
      alternateItemIds: alternateItemIds ?? this.alternateItemIds,
      genres: genres,
      people: people,
      mediaSources: mediaSources,
      chapters: chapters,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'Id': id,
      'Name': name,
      'Type': type,
      'Overview': overview,
      'ProductionYear': productionYear,
      'PremiereDate': premiereDate,
      'CommunityRating': communityRating,
      'OfficialRating': officialRating,
      'RunTimeTicks': runtimeTicks,
      'UserData': {
        'PlaybackPositionTicks': playbackPositionTicks,
        'Played': played,
        'IsFavorite': isFavorite,
        'PlayedPercentage': playedPercentage,
      },
      'SeriesId': seriesId,
      'SeriesName': seriesName,
      'SeasonId': seasonId,
      'ParentIndexNumber': parentIndexNumber,
      'IndexNumber': indexNumber,
      'ImageTags': {
        if (primaryImageTag != null) 'Primary': primaryImageTag,
        if (logoImageTag != null) 'Logo': logoImageTag,
      },
      if (backdropImageTag != null) 'BackdropImageTags': [backdropImageTag],
      'ParentBackdropItemId': parentBackdropItemId,
      if (parentBackdropImageTag != null)
        'ParentBackdropImageTags': [parentBackdropImageTag],
      'CollectionType': collectionType,
      'RecursiveItemCount': episodeCount,
      'ProviderIds': providerIds,
      'Genres': genres,
    };
  }

  factory MediaItem.fromJson(Map<String, dynamic> json) {
    final userData = (json['UserData'] as Map<String, dynamic>?) ?? const {};
    final imageTags = (json['ImageTags'] as Map<String, dynamic>?) ?? const {};
    final backdropTags = (json['BackdropImageTags'] as List?) ?? const [];
    final parentBackdropTags =
        (json['ParentBackdropImageTags'] as List?) ?? const [];
    final rawGenres = (json['Genres'] as List?) ?? const [];
    final rawPeople = (json['People'] as List?) ?? const [];
    final rawSources = (json['MediaSources'] as List?) ?? const [];
    final rawChapters = (json['Chapters'] as List?) ?? const [];
    final rawProviders = (json['ProviderIds'] as Map?) ?? const {};
    final providerMap = <String, String>{};
    for (final entry in rawProviders.entries) {
      final k = entry.key?.toString();
      final v = entry.value?.toString();
      if (k != null && v != null && v.isNotEmpty) {
        providerMap[k] = v;
      }
    }
    final recursiveCount = (json['RecursiveItemCount'] as num?)?.toInt();
    final unplayedCount = (userData['UnplayedItemCount'] as num?)?.toInt();
    final childCount = (json['ChildCount'] as num?)?.toInt();
    final epCount = (recursiveCount != null && recursiveCount > 0)
        ? recursiveCount
        : ((unplayedCount != null && unplayedCount > 0)
            ? unplayedCount
            : childCount);

    final itemId = (json['Id'] as String?) ?? '';
    return MediaItem(
      id: itemId,
      name: (json['Name'] as String?) ?? 'Untitled',
      type: (json['Type'] as String?) ?? '',
      overview: json['Overview'] as String?,
      productionYear: (json['ProductionYear'] as num?)?.toInt(),
      premiereDate: json['PremiereDate'] as String?,
      dateCreated: json['DateCreated'] as String?,
      communityRating: (json['CommunityRating'] as num?)?.toDouble(),
      officialRating: json['OfficialRating'] as String?,
      runtimeTicks: (json['RunTimeTicks'] as num?)?.toInt(),
      playbackPositionTicks:
          (userData['PlaybackPositionTicks'] as num?)?.toInt() ?? 0,
      played: (userData['Played'] as bool?) ?? false,
      isFavorite: (userData['IsFavorite'] as bool?) ?? false,
      playedPercentage: (userData['PlayedPercentage'] as num?)?.toDouble(),
      seriesId: json['SeriesId'] as String?,
      seriesName: json['SeriesName'] as String?,
      seasonId: json['SeasonId'] as String?,
      parentIndexNumber: (json['ParentIndexNumber'] as num?)?.toInt(),
      indexNumber: (json['IndexNumber'] as num?)?.toInt(),
      primaryImageTag: imageTags['Primary'] as String?,
      logoImageTag: imageTags['Logo'] as String?,
      backdropImageTag:
          backdropTags.isNotEmpty ? backdropTags.first as String? : null,
      parentBackdropItemId: json['ParentBackdropItemId'] as String?,
      parentBackdropImageTag: parentBackdropTags.isNotEmpty
          ? parentBackdropTags.first as String?
          : null,
      collectionType: json['CollectionType'] as String?,
      episodeCount: epCount,
      providerIds: providerMap,
      alternateItemIds: itemId.isNotEmpty ? [itemId] : const [],
      genres: rawGenres.whereType<String>().toList(),
      people: rawPeople
          .whereType<Map<String, dynamic>>()
          .map(PersonCredit.fromJson)
          .toList(),
      mediaSources: rawSources
          .whereType<Map<String, dynamic>>()
          .map(MediaSource.fromJson)
          .toList(),
      chapters: rawChapters
          .whereType<Map<String, dynamic>>()
          .map(MediaChapter.fromJson)
          .toList(),
    );
  }
}

/// Merges duplicate items (e.g., 1080p / 4K / 3D versions of the same Movie/Series)
/// into a single card while preserving all item IDs in [MediaItem.alternateItemIds]
/// so DetailScreen can offer a version selector before playback.
List<MediaItem> deduplicateMediaItems(List<MediaItem> items) {
  final byKey = <String, List<MediaItem>>{};
  final order = <String>[];
  for (final item in items) {
    final key = item.dedupKey;
    final bucket = byKey.putIfAbsent(key, () {
      order.add(key);
      return <MediaItem>[];
    });
    if (!bucket.any((b) => b.id == item.id)) {
      bucket.add(item);
    }
  }
  return order.map((key) {
    final group = byKey[key]!;
    final primary = group.first;
    final allIds = <String>[
      for (final g in group)
        if (g.id.isNotEmpty) g.id,
    ];
    return primary.copyWith(alternateItemIds: allIds);
  }).toList();
}

String _formatDuration(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60);
  if (h > 0) return '${h}h ${m}m';
  return '${m}m';
}
