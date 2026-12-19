import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/api/dio_factory.dart';
import '../../core/api/media_server_api_v1_4_1.dart';
import '../../core/models/download_task_v4.dart';
import '../../core/models/media_item_v1_4_1.dart';
import '../../core/providers.dart';

class DownloadControllerV4 extends AsyncNotifier<List<DownloadTask>> {
  final Map<String, CancelToken> _cancelTokens = {};
  bool _processingQueue = false;
  bool _syncing = false;

  @override
  Future<List<DownloadTask>> build() async {
    final db = ref.read(appDatabaseProvider);
    final tasks = await db.getDownloads();
    for (final t in tasks) {
      if (t.status == DownloadStatus.downloading) {
        await db.updateDownloadProgress(
          id: t.id,
          status: DownloadStatus.paused,
          bytesDownloaded: t.bytesDownloaded,
          totalBytes: t.totalBytes,
        );
      }
    }
    return db.getDownloads();
  }

  Future<void> enqueueDownload({
    required MediaServerApi api,
    required MediaItem item,
    MediaSource? selectedSource,
  }) async {
    final db = ref.read(appDatabaseProvider);
    final source = selectedSource ??
        (item.mediaSources.isNotEmpty
            ? item.mediaSources.first
            : MediaSource(id: item.id, name: item.name));

    final existing = await db.findDownload(
      serverId: api.server.id,
      itemId: item.id,
      mediaSourceId: source.id,
    );
    if (existing != null) {
      if (existing.status == DownloadStatus.paused ||
          existing.status == DownloadStatus.failed) {
        await resumeDownload(existing.id);
      }
      return;
    }

    final baseDir = await getExternalStorageDirectory() ??
        await getApplicationDocumentsDirectory();
    final safeFolder = '${api.server.id}_${item.id}_${source.id}'
        .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final taskDir = Directory(p.join(baseDir.path, 'downloads', safeFolder));
    await taskDir.create(recursive: true);

    final ext = (source.container ?? 'mkv').split(',').first.trim();
    final videoPath = p.join(taskDir.path, 'video.$ext');
    final posterPath = p.join(taskDir.path, 'poster.jpg');

    final dio = createServerDio(
      allowInsecureSsl: api.server.allowInsecureSsl,
      receiveTimeout: const Duration(minutes: 30),
    );

    String? savedPoster;
    try {
      final posterUrl = api.buildImageUrl(
        item.id,
        type: 'Primary',
        tag: item.primaryImageTag,
        maxWidth: 480,
      );
      await dio.download(
        posterUrl,
        posterPath,
        options: Options(headers: api.authHeaders),
      );
      savedPoster = posterPath;
    } catch (_) {}

    final downloadedSubs = <DownloadedSubtitle>[];
    for (final sub in source.externalSubtitles) {
      try {
        final subExt = (sub.codec ?? 'srt').toLowerCase() == 'subrip'
            ? 'srt'
            : (sub.codec ?? 'srt').toLowerCase();
        final subPath = p.join(taskDir.path, 'sub_${sub.index}.$subExt');
        final subUrl = api.buildExternalSubtitleUrl(item.id, source.id, sub);
        await dio.download(
          subUrl,
          subPath,
          options: Options(headers: api.authHeaders),
        );
        downloadedSubs.add(
          DownloadedSubtitle(
            title: sub.label,
            language: sub.language ?? '',
            codec: subExt,
            localPath: subPath,
          ),
        );
      } catch (_) {}
    }

    final task = DownloadTask(
      id: const Uuid().v4(),
      serverId: api.server.id,
      serverName: api.server.name,
      itemId: item.id,
      mediaSourceId: source.id,
      title: item.name,
      seriesName: item.seriesName,
      seasonNumber: item.parentIndexNumber,
      episodeNumber: item.indexNumber,
      mediaType: item.type,
      remoteUrl: api.buildDirectStreamUrl(item.id, source.id, source: source),
      localVideoPath: videoPath,
      localPosterPath: savedPoster,
      subtitles: downloadedSubs,
      status: DownloadStatus.queued,
      totalBytes: source.sizeBytes ?? 0,
      runtimeTicks: item.runtimeTicks ?? 0,
      resumePositionTicks: item.playbackPositionTicks,
      createdAt: DateTime.now().millisecondsSinceEpoch,
    );

    await db.upsertDownload(task);
    await _reload();
    unawaited(_pumpQueue());
  }

  Future<void> pauseDownload(String id) async {
    _cancelTokens[id]?.cancel('paused');
    _cancelTokens.remove(id);
    final db = ref.read(appDatabaseProvider);
    final current = (state.valueOrNull ?? const [])
        .where((t) => t.id == id)
        .firstOrNull;
    if (current != null) {
      await db.updateDownloadProgress(
        id: id,
        status: DownloadStatus.paused,
        bytesDownloaded: current.bytesDownloaded,
        totalBytes: current.totalBytes,
      );
      await _reload();
    }
  }

  Future<void> resumeDownload(String id) async {
    final db = ref.read(appDatabaseProvider);
    final current = (state.valueOrNull ?? const [])
        .where((t) => t.id == id)
        .firstOrNull;
    if (current == null) return;
    await db.updateDownloadProgress(
      id: id,
      status: DownloadStatus.queued,
      bytesDownloaded: current.bytesDownloaded,
      totalBytes: current.totalBytes,
    );
    await _reload();
    unawaited(_pumpQueue());
  }

  Future<void> deleteDownload(String id) async {
    _cancelTokens[id]?.cancel('deleted');
    _cancelTokens.remove(id);
    final db = ref.read(appDatabaseProvider);
    final current = (state.valueOrNull ?? const [])
        .where((t) => t.id == id)
        .firstOrNull;
    await db.deleteDownload(id);
    if (current != null) {
      try {
        final dir = Directory(p.dirname(current.localVideoPath));
        if (await dir.exists()) {
          await dir.delete(recursive: true);
        }
      } catch (_) {}
    }
    await _reload();
  }

  Future<void> updateOfflineResume(
    String id,
    int positionTicks, {
    bool completed = false,
  }) async {
    await ref.read(appDatabaseProvider).updateDownloadResumePosition(
          id: id,
          positionTicks: positionTicks,
          markPendingSync: true,
          offlinePlayed: completed,
        );
    await _reload();
  }

  /// Pushes all offline watch positions & watched flags back to their Emby/Jellyfin servers.
  Future<int> syncPendingProgress() async {
    if (_syncing) return 0;
    _syncing = true;
    var syncedCount = 0;
    try {
      final db = ref.read(appDatabaseProvider);
      final pending = await db.getPendingSyncDownloads();
      if (pending.isEmpty) return 0;

      final servers = await db.getServers();
      final tokenStore = ref.read(tokenStoreProvider);
      final deviceId = await tokenStore.getOrCreateDeviceId();
      final deviceName = await ref.read(platformBridgeProvider).getDeviceModel();

      for (final task in pending) {
        final server =
            servers.where((s) => s.id == task.serverId).firstOrNull;
        if (server == null) continue;
        final token = await tokenStore.readToken(server.id);
        if (token == null || token.isEmpty) continue;

        final api = MediaServerApi(
          server: server,
          token: token,
          deviceId: deviceId,
          deviceName: deviceName,
        );
        try {
          await api.reportPlaybackStopped(
            itemId: task.itemId,
            mediaSourceId: task.mediaSourceId,
            playSessionId: 'offline-${task.id}',
            positionTicks: task.resumePositionTicks,
          );
          if (task.offlinePlayed) {
            await api.setPlayed(task.itemId, true);
          }
          await db.markDownloadSynced(task.id);
          syncedCount++;
        } catch (_) {
          // Keep pending_sync = 1 so it retries next time server is reachable.
        }
      }
      if (syncedCount > 0) await _reload();
    } finally {
      _syncing = false;
    }
    return syncedCount;
  }

  Future<void> _reload() async {
    final tasks = await ref.read(appDatabaseProvider).getDownloads();
    state = AsyncData(tasks);
  }

  Future<void> _pumpQueue() async {
    if (_processingQueue) return;
    _processingQueue = true;
    try {
      while (true) {
        final tasks = await ref.read(appDatabaseProvider).getDownloads();
        final next =
            tasks.where((t) => t.status == DownloadStatus.queued).firstOrNull;
        if (next == null) break;
        await _runTask(next);
      }
    } finally {
      _processingQueue = false;
    }
  }

  Future<void> _runTask(DownloadTask task) async {
    final db = ref.read(appDatabaseProvider);
    final servers = await db.getServers();
    final server = servers.where((s) => s.id == task.serverId).firstOrNull;
    final allowInsecure = server?.allowInsecureSsl ?? false;
    final token = await ref.read(tokenStoreProvider).readToken(task.serverId);

    final dio = createServerDio(
      allowInsecureSsl: allowInsecure,
      receiveTimeout: const Duration(hours: 4),
    );

    final cancelToken = CancelToken();
    _cancelTokens[task.id] = cancelToken;

    final partFile = File('${task.localVideoPath}.part');
    final existingBytes =
        await partFile.exists() ? await partFile.length() : 0;

    await db.updateDownloadProgress(
      id: task.id,
      status: DownloadStatus.downloading,
      bytesDownloaded: existingBytes,
      totalBytes: task.totalBytes,
    );
    await _reload();

    IOSink? sink;
    try {
      final headers = <String, dynamic>{
        if (token != null && token.isNotEmpty) 'X-Emby-Token': token,
        if (existingBytes > 0) 'Range': 'bytes=$existingBytes-',
      };

      final response = await dio.get<ResponseBody>(
        task.remoteUrl,
        cancelToken: cancelToken,
        options: Options(
          responseType: ResponseType.stream,
          headers: headers,
          validateStatus: (code) => code != null && (code == 200 || code == 206),
        ),
      );

      final isPartial = response.statusCode == 206 && existingBytes > 0;
      var downloaded = isPartial ? existingBytes : 0;
      final contentLen =
          int.tryParse(response.headers.value('content-length') ?? '') ?? 0;
      final total = isPartial
          ? existingBytes + contentLen
          : (contentLen > 0 ? contentLen : task.totalBytes);

      sink = partFile.openWrite(
        mode: isPartial ? FileMode.append : FileMode.write,
      );

      var lastEmit = DateTime.now();
      await for (final chunk in response.data!.stream) {
        if (cancelToken.isCancelled) break;
        sink.add(chunk);
        downloaded += chunk.length;

        final now = DateTime.now();
        if (now.difference(lastEmit).inMilliseconds >= 500) {
          lastEmit = now;
          await db.updateDownloadProgress(
            id: task.id,
            status: DownloadStatus.downloading,
            bytesDownloaded: downloaded,
            totalBytes: total,
          );
          await _reload();
        }
      }

      await sink.flush();
      await sink.close();
      sink = null;

      if (cancelToken.isCancelled) return;

      final finalFile = File(task.localVideoPath);
      if (await finalFile.exists()) await finalFile.delete();
      await partFile.rename(task.localVideoPath);

      await db.updateDownloadProgress(
        id: task.id,
        status: DownloadStatus.completed,
        bytesDownloaded: downloaded,
        totalBytes: downloaded > 0 ? downloaded : total,
      );
      await _reload();
    } on DioException catch (e) {
      await sink?.close();
      if (CancelToken.isCancel(e)) return;
      await db.updateDownloadProgress(
        id: task.id,
        status: DownloadStatus.failed,
        bytesDownloaded: existingBytes,
        totalBytes: task.totalBytes,
        errorMessage: e.message ?? 'Download failed',
      );
      await _reload();
    } catch (e) {
      await sink?.close();
      await db.updateDownloadProgress(
        id: task.id,
        status: DownloadStatus.failed,
        bytesDownloaded: existingBytes,
        totalBytes: task.totalBytes,
        errorMessage: e.toString(),
      );
      await _reload();
    } finally {
      _cancelTokens.remove(task.id);
    }
  }
}

final downloadControllerProviderV4 =
    AsyncNotifierProvider<DownloadControllerV4, List<DownloadTask>>(
  DownloadControllerV4.new,
);
