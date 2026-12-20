import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class AppUpdateInfoV1411 {
  const AppUpdateInfoV1411({
    required this.versionCode,
    required this.versionName,
    required this.apkUrl,
    this.notes = '',
  });

  final int versionCode;
  final String versionName;
  final String apkUrl;
  final String notes;
}

class UpdateCheckerV1411 {
  UpdateCheckerV1411({Future<String?> Function(String url)? fetcher})
      : _fetcher = fetcher ?? _defaultHttpGet;

  static const int currentVersionCode = 151;
  static const String currentVersionName = '1.4.11';
  static const String defaultManifestUrl =
      'https://raw.githubusercontent.com/FGHIJKZ/Velox/main/update.json';

  final Future<String?> Function(String url) _fetcher;

  Future<AppUpdateInfoV1411?> checkForUpdate({
    String url = defaultManifestUrl,
  }) async {
    try {
      final sep = url.contains('?') ? '&' : '?';
      final cacheBustedUrl =
          '$url${sep}t=${DateTime.now().millisecondsSinceEpoch}';
      final body = await _fetcher(cacheBustedUrl);
      if (body == null || body.trim().isEmpty) return null;
      return parseIfNewer(body, currentVersionCode: currentVersionCode);
    } catch (_) {
      return null;
    }
  }

  static AppUpdateInfoV1411? parseIfNewer(
    String rawJson, {
    int currentVersionCode = UpdateCheckerV1411.currentVersionCode,
  }) {
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! Map<String, dynamic>) return null;
      final remoteCode = (decoded['versionCode'] as num?)?.toInt();
      final remoteName = decoded['versionName'] as String?;
      final apkUrl = decoded['apkUrl'] as String?;
      final notes = (decoded['notes'] as String?) ?? '';
      if (remoteCode == null ||
          remoteName == null ||
          apkUrl == null ||
          apkUrl.isEmpty) {
        return null;
      }
      if (remoteCode <= currentVersionCode) return null;
      return AppUpdateInfoV1411(
        versionCode: remoteCode,
        versionName: remoteName,
        apkUrl: apkUrl,
        notes: notes,
      );
    } catch (_) {
      return null;
    }
  }

  static Future<String?> _defaultHttpGet(String url) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 12);
    try {
      final req = await client.getUrl(Uri.parse(url));
      req.headers.set(HttpHeaders.cacheControlHeader, 'no-cache');
      req.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final res = await req.close().timeout(const Duration(seconds: 12));
      if (res.statusCode != 200) return null;
      return await res.transform(utf8.decoder).join();
    } finally {
      client.close(force: true);
    }
  }
}

class AppUpdateStateV1411 {
  const AppUpdateStateV1411({
    this.availableUpdate,
    this.checking = false,
    this.downloading = false,
    this.progress = 0.0,
    this.error,
    this.statusMessage,
  });

  final AppUpdateInfoV1411? availableUpdate;
  final bool checking;
  final bool downloading;
  final double progress;
  final String? error;
  final String? statusMessage;

  AppUpdateStateV1411 copyWith({
    AppUpdateInfoV1411? availableUpdate,
    bool clearUpdate = false,
    bool? checking,
    bool? downloading,
    double? progress,
    String? error,
    bool clearError = false,
    String? statusMessage,
  }) {
    return AppUpdateStateV1411(
      availableUpdate:
          clearUpdate ? null : (availableUpdate ?? this.availableUpdate),
      checking: checking ?? this.checking,
      downloading: downloading ?? this.downloading,
      progress: progress ?? this.progress,
      error: clearError ? null : (error ?? this.error),
      statusMessage: statusMessage ?? this.statusMessage,
    );
  }
}

class AppUpdateControllerV1411 extends Notifier<AppUpdateStateV1411> {
  static const _methodChannel = MethodChannel('velox/updater');
  static const _progressChannel = EventChannel('velox/updater_progress');

  StreamSubscription<dynamic>? _progressSub;
  DateTime? _lastCheckedAt;

  @override
  AppUpdateStateV1411 build() {
    ref.onDispose(() => _progressSub?.cancel());
    return const AppUpdateStateV1411();
  }

  Future<AppUpdateInfoV1411?> checkForUpdateIfStale({
    Duration minInterval = const Duration(minutes: 30),
  }) async {
    final last = _lastCheckedAt;
    if (last != null && DateTime.now().difference(last) < minInterval) {
      return state.availableUpdate;
    }
    return checkForUpdate();
  }

  Future<AppUpdateInfoV1411?> checkForUpdate() async {
    if (state.checking) return state.availableUpdate;
    state = state.copyWith(checking: true, clearError: true);
    _lastCheckedAt = DateTime.now();
    final info = await UpdateCheckerV1411().checkForUpdate();
    state = state.copyWith(
      checking: false,
      availableUpdate: info,
      clearUpdate: info == null,
    );
    return info;
  }

  Future<void> downloadAndInstall() async {
    final update = state.availableUpdate;
    if (update == null || state.downloading) return;

    state = state.copyWith(
      downloading: true,
      progress: 0.0,
      clearError: true,
      statusMessage: 'กำลังดาวน์โหลดอัปเดต...',
    );

    await _progressSub?.cancel();
    _progressSub = _progressChannel.receiveBroadcastStream().listen((event) {
      if (event is Map) {
        final p = (event['progress'] as num?)?.toDouble() ?? 0.0;
        final status = (event['status'] as String?) ?? '';
        state = state.copyWith(
          progress: p.clamp(0.0, 1.0),
          statusMessage: status == 'installing'
              ? 'ดาวน์โหลดเสร็จแล้ว กำลังเปิดหน้าติดตั้ง...'
              : 'กำลังดาวน์โหลดอัปเดต...',
        );
      }
    });

    try {
      final result = await _methodChannel.invokeMethod<String>(
        'downloadAndInstall',
        {'url': update.apkUrl},
      );
      if (result == 'NEED_PERMISSION') {
        state = state.copyWith(
          downloading: false,
          error:
              'กรุณาเปิดสิทธิ์ "ติดตั้งแอปที่ไม่รู้จัก" แล้วกดดาวน์โหลดอีกครั้ง',
        );
      } else {
        state = state.copyWith(downloading: false, progress: 1.0);
      }
    } on PlatformException catch (e) {
      state = state.copyWith(
        downloading: false,
        error: e.message ?? 'ดาวน์โหลดไม่สำเร็จ',
      );
    } catch (e) {
      state = state.copyWith(
        downloading: false,
        error: e.toString(),
      );
    } finally {
      await _progressSub?.cancel();
      _progressSub = null;
    }
  }
}

final appUpdateProviderV1411 =
    NotifierProvider<AppUpdateControllerV1411, AppUpdateStateV1411>(
  AppUpdateControllerV1411.new,
);
