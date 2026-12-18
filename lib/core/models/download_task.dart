import 'dart:convert';

enum DownloadStatus {
  queued,
  downloading,
  paused,
  completed,
  failed;

  static DownloadStatus fromString(String value) {
    return DownloadStatus.values.firstWhere(
      (e) => e.name == value,
      orElse: () => DownloadStatus.queued,
    );
  }
}

class DownloadedSubtitle {
  const DownloadedSubtitle({
    required this.title,
    required this.language,
    required this.codec,
    required this.localPath,
  });

  final String title;
  final String language;
  final String codec;
  final String localPath;

  Map<String, dynamic> toJson() => {
        'title': title,
        'language': language,
        'codec': codec,
        'localPath': localPath,
      };

  factory DownloadedSubtitle.fromJson(Map<String, dynamic> json) {
    return DownloadedSubtitle(
      title: (json['title'] as String?) ?? 'Subtitle',
      language: (json['language'] as String?) ?? '',
      codec: (json['codec'] as String?) ?? 'srt',
      localPath: (json['localPath'] as String?) ?? '',
    );
  }
}

class DownloadTask {
  const DownloadTask({
    required this.id,
    required this.serverId,
    required this.serverName,
    required this.itemId,
    required this.mediaSourceId,
    required this.title,
    this.seriesName,
    this.seasonNumber,
    this.episodeNumber,
    required this.mediaType,
    required this.remoteUrl,
    required this.localVideoPath,
    this.localPosterPath,
    this.subtitles = const [],
    required this.status,
    this.bytesDownloaded = 0,
    this.totalBytes = 0,
    this.runtimeTicks = 0,
    this.resumePositionTicks = 0,
    this.errorMessage,
    required this.createdAt,
  });

  final String id;
  final String serverId;
  final String serverName;
  final String itemId;
  final String mediaSourceId;
  final String title;
  final String? seriesName;
  final int? seasonNumber;
  final int? episodeNumber;
  final String mediaType;
  final String remoteUrl;
  final String localVideoPath;
  final String? localPosterPath;
  final List<DownloadedSubtitle> subtitles;
  final DownloadStatus status;
  final int bytesDownloaded;
  final int totalBytes;
  final int runtimeTicks;
  final int resumePositionTicks;
  final String? errorMessage;
  final int createdAt;

  double get progress {
    if (status == DownloadStatus.completed) return 1.0;
    if (totalBytes <= 0) return 0.0;
    return (bytesDownloaded / totalBytes).clamp(0.0, 1.0);
  }

  String get displayLabel {
    if (seriesName != null && seriesName!.isNotEmpty) {
      final s = seasonNumber != null
          ? 'S${seasonNumber!.toString().padLeft(2, '0')}'
          : '';
      final e = episodeNumber != null
          ? 'E${episodeNumber!.toString().padLeft(2, '0')}'
          : '';
      final code = '$s$e';
      return code.isEmpty ? '$seriesName • $title' : '$seriesName $code • $title';
    }
    return title;
  }

  DownloadTask copyWith({
    DownloadStatus? status,
    int? bytesDownloaded,
    int? totalBytes,
    int? resumePositionTicks,
    String? errorMessage,
    List<DownloadedSubtitle>? subtitles,
    String? localPosterPath,
  }) {
    return DownloadTask(
      id: id,
      serverId: serverId,
      serverName: serverName,
      itemId: itemId,
      mediaSourceId: mediaSourceId,
      title: title,
      seriesName: seriesName,
      seasonNumber: seasonNumber,
      episodeNumber: episodeNumber,
      mediaType: mediaType,
      remoteUrl: remoteUrl,
      localVideoPath: localVideoPath,
      localPosterPath: localPosterPath ?? this.localPosterPath,
      subtitles: subtitles ?? this.subtitles,
      status: status ?? this.status,
      bytesDownloaded: bytesDownloaded ?? this.bytesDownloaded,
      totalBytes: totalBytes ?? this.totalBytes,
      runtimeTicks: runtimeTicks,
      resumePositionTicks: resumePositionTicks ?? this.resumePositionTicks,
      errorMessage: errorMessage,
      createdAt: createdAt,
    );
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'server_id': serverId,
        'server_name': serverName,
        'item_id': itemId,
        'media_source_id': mediaSourceId,
        'title': title,
        'series_name': seriesName,
        'season_number': seasonNumber,
        'episode_number': episodeNumber,
        'media_type': mediaType,
        'remote_url': remoteUrl,
        'local_video_path': localVideoPath,
        'local_poster_path': localPosterPath,
        'subtitles_json': jsonEncode(subtitles.map((s) => s.toJson()).toList()),
        'status': status.name,
        'bytes_downloaded': bytesDownloaded,
        'total_bytes': totalBytes,
        'runtime_ticks': runtimeTicks,
        'resume_position_ticks': resumePositionTicks,
        'error_message': errorMessage,
        'created_at': createdAt,
      };

  factory DownloadTask.fromMap(Map<String, Object?> map) {
    final rawSubs = map['subtitles_json'] as String?;
    var parsedSubs = <DownloadedSubtitle>[];
    if (rawSubs != null && rawSubs.isNotEmpty) {
      final list = jsonDecode(rawSubs) as List<dynamic>;
      parsedSubs = list
          .whereType<Map<String, dynamic>>()
          .map(DownloadedSubtitle.fromJson)
          .toList();
    }
    return DownloadTask(
      id: map['id'] as String,
      serverId: map['server_id'] as String,
      serverName: (map['server_name'] as String?) ?? '',
      itemId: map['item_id'] as String,
      mediaSourceId: (map['media_source_id'] as String?) ?? '',
      title: map['title'] as String,
      seriesName: map['series_name'] as String?,
      seasonNumber: map['season_number'] as int?,
      episodeNumber: map['episode_number'] as int?,
      mediaType: (map['media_type'] as String?) ?? 'Movie',
      remoteUrl: map['remote_url'] as String,
      localVideoPath: map['local_video_path'] as String,
      localPosterPath: map['local_poster_path'] as String?,
      subtitles: parsedSubs,
      status: DownloadStatus.fromString((map['status'] as String?) ?? 'queued'),
      bytesDownloaded: (map['bytes_downloaded'] as int?) ?? 0,
      totalBytes: (map['total_bytes'] as int?) ?? 0,
      runtimeTicks: (map['runtime_ticks'] as int?) ?? 0,
      resumePositionTicks: (map['resume_position_ticks'] as int?) ?? 0,
      errorMessage: map['error_message'] as String?,
      createdAt: (map['created_at'] as int?) ?? 0,
    );
  }
}
