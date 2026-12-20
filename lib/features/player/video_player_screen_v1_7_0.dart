import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:path_provider/path_provider.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../app/theme_v1_6_6.dart';
import '../../core/api/media_server_api_v1_7_0.dart';
import '../../core/i18n/app_strings_v1_4_4.dart';
import '../../core/models/download_task_v4.dart';
import '../../core/models/media_item_v1_4_6.dart';
import '../../core/providers.dart';
import '../../core/services/app_settings_v1_7_0.dart';
import '../../core/services/player_prefs_v1_4_8.dart';
import '../../shared/widgets/velox_loader_v1_6_0.dart';
import '../../shared/widgets/glass_components_v3.dart';
import '../downloads/download_controller_v4.dart';
import 'player_args.dart';
import 'shader_manager_v1_7_0.dart';
import 'yamby_subtitle_overlay_v1_7_0.dart';
import 'yamby_track_drawer_v1_6_6.dart';

enum SubtitleSizePreset {
  small(32.0, 1.15),
  medium(44.0, 1.45),
  large(56.0, 1.80);

  const SubtitleSizePreset(this.fontSize, this.mpvScale);
  final double fontSize;
  final double mpvScale;

  String label(AppStrings s) {
    switch (this) {
      case SubtitleSizePreset.small:
        return s.subSmall;
      case SubtitleSizePreset.medium:
        return s.subMedium;
      case SubtitleSizePreset.large:
        return s.subLarge;
    }
  }
}

enum AspectFitMode {
  fit(BoxFit.contain),
  fill(BoxFit.cover),
  stretch(BoxFit.fill);

  const AspectFitMode(this.boxFit);

  final BoxFit boxFit;

  AspectFitMode get next =>
      AspectFitMode.values[(index + 1) % AspectFitMode.values.length];

  String label(AppStrings s) {
    switch (this) {
      case AspectFitMode.fit:
        return s.aspectFit;
      case AspectFitMode.fill:
        return s.aspectFill;
      case AspectFitMode.stretch:
        return s.aspectStretch;
    }
  }
}

class VideoPlayerScreenV170 extends ConsumerStatefulWidget {
  const VideoPlayerScreenV170({super.key, required this.args});

  final PlayerArgs args;

  @override
  ConsumerState<VideoPlayerScreenV170> createState() =>
      _VideoPlayerScreenV170State();
}

class _VideoPlayerScreenV170State extends ConsumerState<VideoPlayerScreenV170>
    with SingleTickerProviderStateMixin {
  static const _speedSteps = [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0];

  late final Player _player;
  late final VideoController _videoController;

  late PlayerArgs _currentArgs;
  MediaServerApi? _api;
  MediaSource? _activeSource;
  String _playSessionId = '';
  QualityPreset _quality = QualityPreset.autoDirect;
  SubtitleSizePreset _subSize = SubtitleSizePreset.medium;
  AspectFitMode _aspectMode = AspectFitMode.fit;
  bool _inPipMode = false;
  bool _isTranscoding = false;
  bool _triedHlsFallback = false;

  bool _loading = true;
  String? _error;
  bool _osdVisible = true;
  bool _locked = false;
  Timer? _osdTimer;
  Timer? _progressTimer;
  Timer? _clockTimer;
  Timer? _sleepTimer;
  int _sleepMinutesLeft = 0;

  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  bool _playing = false;
  bool _buffering = false;
  double _playbackRate = 1.0;
  bool _holding2x = false;
  late final AnimationController _playPauseCtrl;
  String? _cacheSpeedLabel;
  Timer? _speedPollTimer;
  double _preHoldRate = 1.0;
  bool _stickyTracksApplied = false;
  double _subDelaySec = 0.0;
  final ValueNotifier<String> _secondarySubText = ValueNotifier<String>('');
  String _secondarySubId = 'no';
  String _nerdStatsLine = '';
  bool _initialSeekDone = false;
  Duration? _pendingSeek;

  // Synchronous brightness/volume swipe state (no async drag jitter!)
  double _brightness = 0.5;
  double _volume = 0.5;
  bool _draggingLeft = true;
  bool _draggingHud = false;
  double _hudValue = 0.5;
  Timer? _hudHideTimer;

  int? _batteryLevel;

  // Horizontal swipe-to-seek + Yamby top-center Seek Preview HUD
  bool _seekHudVisible = false;
  bool _isHorizontalDragging = false;
  Duration _seekDragStartPos = Duration.zero;
  Duration _seekHudTarget = Duration.zero;
  int _seekHudDeltaSec = 0;
  Timer? _seekHudTimer;

  String? _gestureFeedback;
  Timer? _gestureTimer;

  bool _showNextCountdown = false;
  int _countdownSeconds = 10;
  Timer? _countdownTimer;

  final List<StreamSubscription<dynamic>> _subs = [];
  final FocusNode _keyboardFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _currentArgs = widget.args;
    _player = Player(
      configuration: PlayerConfiguration(
        bufferSize: ref.read(appSettingsProviderV170).cacheSizeMb * 1024 * 1024,
      ),
    );
    _videoController = VideoController(_player);

    _enterFullscreen();
    _preloadBrightnessAndVolume();
    _bindPlayerStreams();
    _initPlayback();
    _playPauseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _clockTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      _refreshBattery();
      if (mounted) setState(() {});
    });
  }

  Future<void> _refreshBattery() async {
    final lvl = await ref.read(platformBridgeProvider).getBatteryLevel();
    if (mounted && lvl != null && lvl != _batteryLevel) {
      setState(() => _batteryLevel = lvl);
    }
  }

  Future<void> _preloadBrightnessAndVolume() async {
    final bridge = ref.read(platformBridgeProvider);
    final b = await bridge.getBrightness();
    final v = await bridge.getVolume();
    final bat = await bridge.getBatteryLevel();
    if (mounted) {
      _brightness = b.clamp(0.01, 1.0);
      _volume = v.clamp(0.0, 1.0);
      if (bat != null) setState(() => _batteryLevel = bat);
    }
  }

  Future<void> _enterFullscreen() async {
    await WakelockPlus.enable();
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    final orient = ref.read(appSettingsProviderV170).orientationMode;
    if (orient == 'sensor') {
      await SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.portraitUp,
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    } else {
      await SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    }
  }

  Future<void> _exitFullscreen() async {
    await WakelockPlus.disable();
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    await SystemChrome.setPreferredOrientations(DeviceOrientation.values);
  }

  void _bindPlayerStreams() {
    _subs.add(
      ref.read(platformBridgeProvider).pipModeStream.listen((inPip) {
        if (mounted) {
          setState(() {
            _inPipMode = inPip;
            if (inPip) _osdVisible = false;
          });
        }
      }),
    );
    _subs.add(_player.stream.position.listen((pos) {
      if (mounted) setState(() => _position = pos);
    }));
    _subs.add(_player.stream.duration.listen((dur) {
      if (!mounted) return;
      setState(() => _duration = dur);
      if (!_initialSeekDone && dur > Duration.zero && _pendingSeek != null) {
        _initialSeekDone = true;
        final target = _pendingSeek!;
        _pendingSeek = null;
        if (target > const Duration(seconds: 3) &&
            target.inMilliseconds < (dur.inMilliseconds * 0.95)) {
          _player.seek(target);
        }
      }
    }));
    _subs.add(_player.stream.playing.listen((p) {
      if (mounted) {
        setState(() => _playing = p);
        if (p) {
          _playPauseCtrl.forward();
        } else {
          _playPauseCtrl.reverse();
        }
      }
      _reportOnlineProgress();
    }));
    _subs.add(_player.stream.buffering.listen((b) {
      if (mounted) setState(() => _buffering = b);
      if (b) {
        _startSpeedPolling();
      } else {
        _stopSpeedPolling();
      }
    }));
    _subs.add(_player.stream.tracks.listen((tracks) {
      if (!_stickyTracksApplied &&
          (tracks.audio.length > 2 || tracks.subtitle.length > 2)) {
        _stickyTracksApplied = true;
        _applyStickyTracks(tracks);
      }
      if (mounted) setState(() {});
    }));
    _subs.add(_player.stream.completed.listen((done) {
      if (done) {
        if (_currentArgs.isOffline) _saveOfflineProgress(completed: true);
        if (_hasNextEpisode) _startNextEpisodeCountdown();
      }
    }));
    _subs.add(_player.stream.error.listen((err) {
      if (err.isEmpty) return;
      if (!_currentArgs.isOffline && !_isTranscoding && !_triedHlsFallback) {
        _triedHlsFallback = true;
        _fallbackToHls();
      } else if (mounted) {
        setState(() => _error = 'Playback error: ${redactSecretsInText(err)}');
      }
    }));
  }

  Future<void> _configureMpvProperties() async {
    final platform = _player.platform;
    if (platform is NativePlayer) {
      final cfg = ref.read(appSettingsProviderV170);
      if (cfg.mpvTurboStartup) {
        await platform.setProperty('profile', 'fast');
        await platform.setProperty('demuxer-lavf-probescore', '15');
        await platform.setProperty('demuxer-mkv-probe-start-time', 'no');
        await platform.setProperty('demuxer-mkv-probe-video-duration', 'no');
        final maxBytes = cfg.cacheSizeMb * 1048576;
        await platform.setProperty('cache', 'yes');
        await platform.setProperty('cache-pause', 'yes');
        await platform.setProperty('demuxer-max-bytes', '$maxBytes');
        await platform.setProperty('demuxer-max-back-bytes', '${maxBytes ~/ 4}');
      }
      if (cfg.mpvGpuNext) {
        await platform.setProperty('vo', 'gpu-next');
      }
      if (cfg.mpvInterpolation) {
        await platform.setProperty('video-sync', 'display-resample');
        await platform.setProperty('interpolation', 'yes');
      }
      if (cfg.mpvFastDecode) {
        await platform.setProperty('vd-lavc-fast', 'yes');
        await platform.setProperty('vd-lavc-skiploopfilter', 'nonkey');
      }
      await platform.setProperty('hwdec', cfg.mpvHwdec);
      await platform.setProperty(
        'hwdec-codecs',
        'h264,hevc,mpeg4,mpeg2video,vp8,vp9,av1',
      );
      if (cfg.mpvForceStereo) {
        await platform.setProperty('audio-channels', 'stereo');
      }
      if (cfg.mpvDeband) {
        await platform.setProperty('deband', 'yes');
      }
      if (cfg.volumeBoost > 0) {
        await platform.setProperty('volume-max', '${100 + cfg.volumeBoost}');
        await platform.setProperty('volume', '${100 + cfg.volumeBoost}');
      }
      await platform.setProperty('sub-ass', 'yes');
      await platform.setProperty('sub-scale-with-window', 'no');
      await platform.setProperty('sub-scale-by-window', 'yes');
      await platform.setProperty(
        'stretch-image-subs-to-screen',
        cfg.mpvStretchImageSubs ? 'yes' : 'no',
      );
      await platform.setProperty(
        'sub-ass-force-margins',
        cfg.mpvAssForceMargins ? 'yes' : 'no',
      );
      await platform.setProperty(
        'sub-border-size',
        cfg.mpvSubBorderSize.toStringAsFixed(1),
      );
      await platform.setProperty(
        'sub-shadow-offset',
        cfg.mpvSubShadowOffset.toStringAsFixed(1),
      );
      await platform.setProperty('sub-shadow-color', '#000000');
      await _applyMpvSubtitleProps();
      await VeloxShaderManagerV170.applyPreset(platform, cfg.shaderPreset);
      try {
        await platform.observeProperty('secondary-sub-text', (val) async {
          if (mounted) _secondarySubText.value = val;
        });
      } catch (_) {}
      await platform.setProperty('tls-verify', 'no');
      await platform.setProperty('ytdl', 'no');
      await platform.setProperty('network-timeout', '30');
      await platform.setProperty('user-agent', 'Velox/1.7');
    }
  }

  Future<void> _applyMpvSubtitleProps() async {
    final platform = _player.platform;
    if (platform is! NativePlayer) return;
    final prefs = ref.read(playerPrefsProviderV148);
    try {
      final cfg = ref.read(appSettingsProviderV170);
      final dynamicScale = (cfg.subFontSize / 30.0).clamp(0.85, 2.4);
      await platform.setProperty('sub-ass-override', 'scale');
      await platform.setProperty('sub-bold', 'yes');
      await platform.setProperty('sub-scale', dynamicScale.toStringAsFixed(2));
      await platform.setProperty(
        'sub-margin-y',
        (prefs.subBottomPadding + 10).round().toString(),
      );
      await platform.setProperty(
        'sub-back-color',
        prefs.subBackground ? '0/0/0/0.65' : '0/0/0/0',
      );
    } catch (_) {}
  }

  Future<void> _applySubDelay(double sec) async {
    _subDelaySec = double.parse(sec.toStringAsFixed(1));
    final platform = _player.platform;
    if (platform is NativePlayer) {
      await platform.setProperty('sub-delay', _subDelaySec.toStringAsFixed(1));
    }
    _flashGesture(
      'Sub Delay ${_subDelaySec >= 0 ? '+' : ''}${_subDelaySec.toStringAsFixed(1)}s',
    );
  }

  void _setSleepTimer(int minutes, AppStrings s) {
    _sleepTimer?.cancel();
    setState(() => _sleepMinutesLeft = minutes);
    if (minutes <= 0) {
      _flashGesture('${s.sleepTimer}: ${s.sleepOff}');
      return;
    }
    _flashGesture('${s.sleepTimer}: ${s.sleepMinutes(minutes)}');
    _sleepTimer = Timer(Duration(minutes: minutes), () {
      if (mounted) {
        _player.pause();
        setState(() => _sleepMinutesLeft = 0);
      }
    });
  }

  Future<void> _initPlayback({Duration? resumeOverride}) async {
    _stickyTracksApplied = false;
    _cancelCountdown();
    setState(() {
      _loading = true;
      _error = null;
      _initialSeekDone = false;
    });

    try {
      await _configureMpvProperties();
      if (_currentArgs.isOffline) {
        final task = _currentArgs.offlineTask!;
        _pendingSeek = resumeOverride ??
            (_currentArgs.startFromBeginning
                ? null
                : Duration(
                    microseconds: (task.resumePositionTicks / 10).round(),
                  ));
        await _player.open(Media(task.localVideoPath));
        _startProgressTimer();
      } else {
        final api = await ref.read(activeApiProvider.future);
        if (api == null) throw Exception('No active server connected.');
        _api = api;
        await _openOnlineStream(
          quality: _quality,
          resumeOverride: resumeOverride,
        );
        _startProgressTimer();
      }

      if (mounted) {
        setState(() => _loading = false);
        _showOsd();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = redactSecretsInText(
            e.toString().replaceFirst('Exception: ', ''),
          );
        });
      }
    }
  }

  Future<void> _openOnlineStream({
    required QualityPreset quality,
    Duration? resumeOverride,
  }) async {
    final api = _api!;
    final item = _currentArgs.item!;

    if (_playSessionId.isNotEmpty && _isTranscoding) {
      await api.stopActiveEncodings(_playSessionId);
    }

    final info = await api.getPlaybackInfo(
      item.id,
      mediaSourceId: _currentArgs.mediaSourceId,
      maxStreamingBitrate: quality.maxBitrate,
    );

    final source = info.mediaSources
            .where((s) => s.id == _currentArgs.mediaSourceId)
            .firstOrNull ??
        info.mediaSources.firstOrNull ??
        MediaSource(id: item.id, name: item.name);

    _activeSource = source;
    _playSessionId = info.playSessionId;
    _quality = quality;

    final canDirect = quality.isDirect &&
        (source.supportsDirectStream ||
            source.supportsDirectPlay ||
            (source.directStreamUrl?.isNotEmpty ?? false));
    String streamUrl;
    if (canDirect) {
      _isTranscoding = false;
      streamUrl = api.buildDirectStreamUrl(
        item.id,
        source.id,
        source: source,
        playSessionId: _playSessionId,
      );
    } else if (source.transcodingUrl != null &&
        source.transcodingUrl!.isNotEmpty) {
      _isTranscoding = true;
      streamUrl = api.buildTranscodingUrl(source.transcodingUrl!);
    } else {
      _isTranscoding = false;
      streamUrl = api.buildDirectStreamUrl(
        item.id,
        source.id,
        source: source,
        playSessionId: _playSessionId,
      );
    }

    _pendingSeek = resumeOverride ??
        (_currentArgs.startFromBeginning ? null : item.resumePosition);

    await _player.open(
      Media(streamUrl, httpHeaders: const {'User-Agent': 'Velox/1.4'}),
    );

    await api.reportPlaybackStart(
      itemId: item.id,
      mediaSourceId: source.id,
      playSessionId: _playSessionId,
      positionTicks: (_pendingSeek?.inMicroseconds ?? 0) * 10,
      isTranscoding: _isTranscoding,
    );
  }

  Future<void> _fallbackToHls() async {
    if (_api == null || _currentArgs.item == null) return;
    final pos = _position;
    try {
      await _openOnlineStream(
        quality: QualityPreset.p1080High,
        resumeOverride: pos,
      );
      _flashGesture('HLS Transcoding');
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = 'Direct Play & HLS failed: ${redactSecretsInText('$e')}',
        );
      }
    }
  }

  Future<void> _switchQuality(QualityPreset preset) async {
    if (_currentArgs.isOffline || _api == null) return;
    final pos = _position;
    setState(() => _loading = true);
    try {
      _initialSeekDone = false;
      await _openOnlineStream(quality: preset, resumeOverride: pos);
      if (mounted) {
        setState(() => _loading = false);
        _flashGesture(preset.label);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Failed to switch quality: ${redactSecretsInText('$e')}';
        });
      }
    }
  }

  void _startProgressTimer() {
    _progressTimer?.cancel();
    final interval = _currentArgs.isOffline
        ? const Duration(seconds: 10)
        : const Duration(seconds: 15);
    _progressTimer = Timer.periodic(interval, (_) {
      if (_currentArgs.isOffline) {
        _saveOfflineProgress();
      } else {
        _reportOnlineProgress();
      }
    });
  }

  void _reportOnlineProgress() {
    if (_currentArgs.isOffline || _api == null || _activeSource == null) return;
    final item = _currentArgs.item!;
    _api!.reportPlaybackProgress(
      itemId: item.id,
      mediaSourceId: _activeSource!.id,
      playSessionId: _playSessionId,
      positionTicks: _position.inMicroseconds * 10,
      isPaused: !_playing,
      isTranscoding: _isTranscoding,
    );
  }

  void _saveOfflineProgress({bool completed = false}) {
    final task = _currentArgs.offlineTask;
    if (task == null) return;
    final isNearEnd = completed ||
        (_duration > Duration.zero &&
            _position.inMilliseconds >= (_duration.inMilliseconds * 0.90));
    ref.read(downloadControllerProviderV4.notifier).updateOfflineResume(
          task.id,
          _position.inMicroseconds * 10,
          completed: isNearEnd,
        );
  }

  List<MediaChapter> get _chapters =>
      _currentArgs.isOffline ? const [] : (_currentArgs.item?.chapters ?? const []);

  ({Duration start, Duration end})? get _activeIntroWindow {
    if (_currentArgs.isOffline) return null;
    final win = _currentArgs.item?.introSkipWindow;
    if (win == null) return null;
    if (_position >= win.start && _position < win.end) return win;
    return null;
  }

  bool get _inCreditsWindow {
    if (_currentArgs.isOffline) return false;
    final creditsStart = _currentArgs.item?.creditsSkipStart;
    if (creditsStart == null) return false;
    if (_duration <= Duration.zero) return false;
    return _position >= creditsStart &&
        _position < _duration - const Duration(seconds: 3);
  }

  void _skipCredits(AppStrings s) {
    if (_hasNextEpisode) {
      _flashGesture(s.skippedCredits);
      _playNextEpisode();
    } else if (_duration > const Duration(seconds: 2)) {
      _player.seek(_duration - const Duration(seconds: 1));
      _flashGesture(s.skippedCredits);
    }
  }

  MediaItem? get _prevOnlineEpisode {
    final cur = _currentArgs.item;
    if (cur == null || _currentArgs.episodeQueue.isEmpty) return null;
    final idx = _currentArgs.episodeQueue.indexWhere((e) => e.id == cur.id);
    if (idx <= 0) return null;
    return _currentArgs.episodeQueue[idx - 1];
  }

  MediaItem? get _nextOnlineEpisode {
    final cur = _currentArgs.item;
    if (cur == null || _currentArgs.episodeQueue.isEmpty) return null;
    final idx = _currentArgs.episodeQueue.indexWhere((e) => e.id == cur.id);
    if (idx < 0 || idx + 1 >= _currentArgs.episodeQueue.length) return null;
    return _currentArgs.episodeQueue[idx + 1];
  }

  DownloadTask? get _prevOfflineEpisode {
    final cur = _currentArgs.offlineTask;
    if (cur == null || _currentArgs.offlineQueue.isEmpty) return null;
    final idx = _currentArgs.offlineQueue.indexWhere((t) => t.id == cur.id);
    if (idx <= 0) return null;
    return _currentArgs.offlineQueue[idx - 1];
  }

  DownloadTask? get _nextOfflineEpisode {
    final cur = _currentArgs.offlineTask;
    if (cur == null || _currentArgs.offlineQueue.isEmpty) return null;
    final idx = _currentArgs.offlineQueue.indexWhere((t) => t.id == cur.id);
    if (idx < 0 || idx + 1 >= _currentArgs.offlineQueue.length) return null;
    return _currentArgs.offlineQueue[idx + 1];
  }

  bool get _hasPrevEpisode =>
      _prevOnlineEpisode != null || _prevOfflineEpisode != null;

  bool get _hasNextEpisode =>
      _nextOnlineEpisode != null || _nextOfflineEpisode != null;

  Future<void> _playPrevEpisode() async {
    _cancelCountdown();
    if (_currentArgs.isOffline) {
      final prev = _prevOfflineEpisode;
      if (prev == null) return;
      _saveOfflineProgress();
      _currentArgs = PlayerArgs.offline(
        task: prev,
        offlineQueue: _currentArgs.offlineQueue,
        startFromBeginning: true,
      );
      await _initPlayback();
    } else {
      final prev = _prevOnlineEpisode;
      if (prev == null) return;
      await _stopOnlineSession();
      _currentArgs = PlayerArgs.online(
        item: prev,
        episodeQueue: _currentArgs.episodeQueue,
        startFromBeginning: true,
      );
      _triedHlsFallback = false;
      await _initPlayback();
    }
  }

  void _startNextEpisodeCountdown() {
    if (!mounted) return;
    _countdownTimer?.cancel();
    setState(() {
      _showNextCountdown = true;
      _countdownSeconds = 10;
    });
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_countdownSeconds <= 1) {
        t.cancel();
        _playNextEpisode();
      } else {
        setState(() => _countdownSeconds--);
      }
    });
  }

  void _cancelCountdown() {
    _countdownTimer?.cancel();
    if (_showNextCountdown && mounted) {
      setState(() => _showNextCountdown = false);
    }
  }

  Future<void> _playNextEpisode() async {
    _cancelCountdown();
    if (_currentArgs.isOffline) {
      final next = _nextOfflineEpisode;
      if (next == null) return;
      _saveOfflineProgress(completed: true);
      _currentArgs = PlayerArgs.offline(
        task: next,
        offlineQueue: _currentArgs.offlineQueue,
        startFromBeginning: true,
      );
      await _initPlayback();
    } else {
      final next = _nextOnlineEpisode;
      if (next == null) return;
      await _stopOnlineSession();
      _currentArgs = PlayerArgs.online(
        item: next,
        episodeQueue: _currentArgs.episodeQueue,
        startFromBeginning: true,
      );
      _triedHlsFallback = false;
      await _initPlayback();
    }
  }

  Future<void> _stopOnlineSession() async {
    if (_currentArgs.isOffline || _api == null || _activeSource == null) return;
    final item = _currentArgs.item!;
    try {
      await _api!.reportPlaybackStopped(
        itemId: item.id,
        mediaSourceId: _activeSource!.id,
        playSessionId: _playSessionId,
        positionTicks: _position.inMicroseconds * 10,
      );
    } catch (_) {}
    if (_isTranscoding && _playSessionId.isNotEmpty) {
      await _api!.stopActiveEncodings(_playSessionId);
    }
  }

  void _showOsd() {
    if (_inPipMode) return;
    _osdTimer?.cancel();
    if (!_osdVisible && mounted) setState(() => _osdVisible = true);
    _osdTimer = Timer(const Duration(seconds: 4), () {
      if (mounted && _playing && !_locked) {
        setState(() => _osdVisible = false);
      }
    });
  }

  void _toggleOsd() {
    if (_inPipMode) return;
    if (_osdVisible) {
      _osdTimer?.cancel();
      setState(() => _osdVisible = false);
    } else {
      _showOsd();
    }
  }

  void _stepSpeed(int delta) {
    final curIdx = _speedSteps.indexOf(_playbackRate);
    final nextIdx =
        ((curIdx < 0 ? 2 : curIdx) + delta).clamp(0, _speedSteps.length - 1);
    final nextRate = _speedSteps[nextIdx];
    _player.setRate(nextRate);
    setState(() => _playbackRate = nextRate);
    _flashGesture('${nextRate}x');
    _showOsd();
  }

  void _flashGesture(String text) {
    _gestureTimer?.cancel();
    _hudHideTimer?.cancel();
    _seekHudTimer?.cancel();
    _speedPollTimer?.cancel();
    _playPauseCtrl.dispose();
    if (mounted) setState(() => _gestureFeedback = text);
    _gestureTimer = Timer(const Duration(milliseconds: 900), () {
      if (mounted) setState(() => _gestureFeedback = null);
    });
  }

  void _seekRelative(int seconds) {
    final maxMs =
        _duration.inMilliseconds > 0 ? _duration.inMilliseconds : 1 << 30;
    final targetMs = (_position.inMilliseconds + seconds * 1000).clamp(0, maxMs);
    final target = Duration(milliseconds: targetMs);
    _player.seek(target);
    _seekHudTimer?.cancel();
    setState(() {
      _seekHudVisible = true;
      _seekHudTarget = target;
      _seekHudDeltaSec = seconds;
    });
    _seekHudTimer = Timer(const Duration(milliseconds: 950), () {
      if (mounted && !_isHorizontalDragging) {
        setState(() => _seekHudVisible = false);
      }
    });
  }

  void _onHorizontalDragStart(DragStartDetails _) {
    if (_locked || _inPipMode || _duration.inMilliseconds <= 0 || !ref.read(appSettingsProviderV170).swipeSeek) return;
    _seekHudTimer?.cancel();
    _isHorizontalDragging = true;
    _seekDragStartPos = _position;
    setState(() {
      _seekHudVisible = true;
      _seekHudTarget = _position;
      _seekHudDeltaSec = 0;
    });
  }

  void _onHorizontalDragUpdate(DragUpdateDetails details) {
    if (!_isHorizontalDragging || _locked || _inPipMode) return;
    final width = MediaQuery.sizeOf(context).width.clamp(320.0, 2000.0);
    // Full screen width drag = 120 seconds (capped nicely for short clips)
    final spanSec = (_duration.inSeconds * 0.25).clamp(45.0, 180.0);
    final deltaSec = (details.delta.dx / width) * spanSec;
    final nextSec =
        (_seekHudTarget.inMilliseconds / 1000.0 + deltaSec).clamp(
      0.0,
      _duration.inMilliseconds / 1000.0,
    );
    final target = Duration(milliseconds: (nextSec * 1000).round());
    setState(() {
      _seekHudTarget = target;
      _seekHudDeltaSec = (target - _seekDragStartPos).inSeconds;
    });
  }

  void _onHorizontalDragEnd(DragEndDetails _) {
    if (!_isHorizontalDragging) return;
    _isHorizontalDragging = false;
    _player.seek(_seekHudTarget);
    _seekHudTimer?.cancel();
    _seekHudTimer = Timer(const Duration(milliseconds: 550), () {
      if (mounted && !_isHorizontalDragging) {
        setState(() => _seekHudVisible = false);
      }
    });
  }

  void _applyStickyTracks(Tracks tracks) {
    final prefs = ref.read(playerPrefsProviderV148);
    final audios = tracks.audio
        .where((t) => t.id != 'auto' && t.id != 'no')
        .toList();
    for (final a in audios) {
      final norm = PlayerPrefsNotifierV148.normalizeTrackLang(
        a.language,
        fallbackTitle: a.title,
      );
      if (norm == prefs.preferredAudioLang) {
        _player.setAudioTrack(a);
        break;
      }
    }
    if (prefs.preferredSubLang == 'off') {
      _player.setSubtitleTrack(SubtitleTrack.no());
    } else {
      final subs = tracks.subtitle
          .where((t) => t.id != 'auto' && t.id != 'no')
          .toList();
      for (final st in subs) {
        final norm = PlayerPrefsNotifierV148.normalizeTrackLang(
          st.language,
          fallbackTitle: st.title,
        );
        if (norm == prefs.preferredSubLang) {
          _player.setSubtitleTrack(st);
          break;
        }
      }
    }
  }

  void _startSpeedPolling() {
    _speedPollTimer?.cancel();
    _pollCacheSpeed();
    _speedPollTimer = Timer.periodic(
      const Duration(milliseconds: 550),
      (_) => _pollCacheSpeed(),
    );
  }

  void _stopSpeedPolling() {
    _speedPollTimer?.cancel();
    _speedPollTimer = null;
    if (_cacheSpeedLabel != null && mounted) {
      setState(() => _cacheSpeedLabel = null);
    }
  }

  Future<void> _pollCacheSpeed() async {
    final platform = _player.platform;
    if (platform is! NativePlayer) return;
    try {
      final raw = await platform.getProperty('cache-speed');
      final bytesPerSec = double.tryParse(raw) ?? 0;
      if (!mounted) return;
      if (bytesPerSec > 1024) {
        final label = bytesPerSec >= 1024 * 1024
            ? '${(bytesPerSec / (1024 * 1024)).toStringAsFixed(2)} MB/s'
            : '${(bytesPerSec / 1024).round()} KB/s';
        if (label != _cacheSpeedLabel) {
          setState(() => _cacheSpeedLabel = label);
        }
      }
      if (ref.read(appSettingsProviderV170).showNerdStats) {
        final fps = await platform.getProperty('estimated-vf-fps');
        final hw = await platform.getProperty('hwdec-current');
        final vo = await platform.getProperty('current-vo');
        final cacheSecs = await platform.getProperty('demuxer-cache-duration');
        final shader = ref.read(appSettingsProviderV170).shaderPreset.name.toUpperCase();
        final fpsNum = double.tryParse(fps)?.toStringAsFixed(1) ?? fps;
        final secNum = double.tryParse(cacheSecs)?.toStringAsFixed(0) ?? '0';
        final stats =
            'FPS: $fpsNum | HW: ${hw.isEmpty ? 'SW' : hw} | VO: $vo | Buf: ${secNum}s | Shader: $shader';
        if (mounted && stats != _nerdStatsLine) {
          setState(() => _nerdStatsLine = stats);
        }
      }
    } catch (_) {}
  }

  Future<void> _takeScreenshot(AppStrings s) async {
    HapticFeedback.mediumImpact();
    if (ref.read(appSettingsProviderV170).pauseOnScreenshot && _playing) {
      await _player.pause();
    }
    try {
      final bytes = await _player.screenshot(format: 'image/png');
      if (bytes == null || bytes.isEmpty) {
        _flashGesture(s.isThai ? 'ไม่สามารถบันทึกภาพได้' : 'Screenshot failed');
        return;
      }
      Directory shotDir = Directory('/storage/emulated/0/Pictures/Velox');
      try {
        if (!shotDir.existsSync()) shotDir.createSync(recursive: true);
      } catch (_) {
        final baseDir = (await getExternalStorageDirectory()) ??
            await getApplicationDocumentsDirectory();
        shotDir = Directory('${baseDir.path}/screenshots');
      }
      if (!shotDir.existsSync()) shotDir.createSync(recursive: true);
      final ts = DateTime.now().millisecondsSinceEpoch;
      final file = File('${shotDir.path}/velox_$ts.png');
      await file.writeAsBytes(bytes);
      _flashGesture(s.isThai ? 'บันทึกภาพหน้าจอแล้ว' : 'Screenshot saved');
    } catch (_) {
      _flashGesture(s.isThai ? 'ไม่สามารถบันทึกภาพได้' : 'Screenshot failed');
    }
  }

  void _onLongPressStart(LongPressStartDetails _) {
    final cfg = ref.read(appSettingsProviderV170);
    if (_locked || _inPipMode || !_playing || !cfg.longPress2x) return;
    HapticFeedback.lightImpact();
    _preHoldRate = _playbackRate;
    _holding2x = true;
    _player.setRate(cfg.holdSpeedRate);
    setState(() {});
  }

  void _onLongPressEnd(LongPressEndDetails _) {
    if (!_holding2x) return;
    _holding2x = false;
    _player.setRate(_preHoldRate);
    setState(() {});
  }

  void _onVerticalDragStart(DragStartDetails details) {
    if (_locked || _inPipMode) return;
    _hudHideTimer?.cancel();
    final width = MediaQuery.sizeOf(context).width;
    _draggingLeft = details.localPosition.dx < width / 2;
    setState(() {
      _draggingHud = true;
      _hudValue = _draggingLeft ? _brightness : _volume;
    });
  }

  void _onVerticalDragUpdate(DragUpdateDetails details) {
    if (_locked || _inPipMode) return;
    _hudHideTimer?.cancel();
    final bridge = ref.read(platformBridgeProvider);
    final delta = -details.delta.dy / 220.0;
    final cfg = ref.read(appSettingsProviderV170);
    if (_draggingLeft) {
      if (!cfg.swipeBrightness) return;
      _brightness = (_brightness + delta).clamp(0.01, 1.0);
      unawaited(bridge.setBrightness(_brightness));
      setState(() {
        _draggingHud = true;
        _hudValue = _brightness;
      });
    } else {
      if (!cfg.swipeVolume) return;
      _volume = (_volume + delta).clamp(0.0, 1.0);
      unawaited(bridge.setVolume(_volume));
      setState(() {
        _draggingHud = true;
        _hudValue = _volume;
      });
    }
  }

  void _onVerticalDragEnd(DragEndDetails _) {
    _hudHideTimer?.cancel();
    _hudHideTimer = Timer(const Duration(milliseconds: 350), () {
      if (_draggingHud && mounted) {
        setState(() => _draggingHud = false);
      }
    });
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;

    if (key == LogicalKeyboardKey.escape ||
        key == LogicalKeyboardKey.goBack) {
      if (_showNextCountdown) {
        _cancelCountdown();
        return KeyEventResult.handled;
      }
      if (_osdVisible) {
        setState(() => _osdVisible = false);
        return KeyEventResult.handled;
      }
      Navigator.of(context).maybePop();
      return KeyEventResult.handled;
    }

    if (_locked) return KeyEventResult.handled;

    if (key == LogicalKeyboardKey.select ||
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.space ||
        key == LogicalKeyboardKey.mediaPlayPause) {
      _player.playOrPause();
      _showOsd();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.mediaRewind) {
      _seekRelative(-ref.read(appSettingsProviderV170).rewindSeconds);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.mediaFastForward) {
      _seekRelative(ref.read(appSettingsProviderV170).forwardSeconds);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp ||
        key == LogicalKeyboardKey.arrowDown) {
      _showOsd();
      return KeyEventResult.ignored;
    }
    return KeyEventResult.ignored;
  }

  void _showMediaInfoDialog(AppStrings s) {
    final src = _activeSource;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.mediaInfo),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_episodeSubtitle.isNotEmpty ? _episodeSubtitle : _titleText),
            const SizedBox(height: 8),
            Text(
              _currentArgs.isOffline
                  ? s.offlineDirectPlay
                  : (_isTranscoding
                      ? 'HLS • ${_quality.label}'
                      : 'Direct Play • libmpv'),
              style: const TextStyle(color: VeloxColors.indigoGlow),
            ),
            if (src != null) ...[
              const SizedBox(height: 6),
              Text(
                '${src.resolutionLabel}${src.sizeLabel.isNotEmpty ? ' • ${src.sizeLabel}' : ''}',
                style: const TextStyle(color: VeloxColors.mutedForeground),
              ),
              Text(
                '${src.audioStreams.length} ${s.audio} • ${src.subtitleStreams.length} ${s.subtitles}',
                style: const TextStyle(color: VeloxColors.mutedForeground),
              ),
            ],
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(s.close),
          ),
        ],
      ),
    );
  }

  void _showSubtitleStyleSheet(AppStrings s) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: VeloxColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Consumer(
        builder: (ctx, cRef, _) {
          final prefs = cRef.watch(playerPrefsProviderV148);
          final notifier = cRef.read(playerPrefsProviderV148.notifier);
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.isThai ? 'ตำแหน่ง & พื้นหลังซับไตเติล' : 'Subtitle Position & Background',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Text(
                      s.isThai ? 'ขนาดตัวอักษรคำบรรยาย' : 'Subtitle Size',
                      style: const TextStyle(color: VeloxColors.mutedForeground),
                    ),
                    const Spacer(),
                    Text(
                      '${cRef.watch(appSettingsProviderV170).subFontSize.round()}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
                Slider(
                  value: cRef.watch(appSettingsProviderV170).subFontSize,
                  min: 24,
                  max: 72,
                  divisions: 24,
                  activeColor: VeloxColors.accent,
                  onChanged: (v) {
                    cRef
                        .read(appSettingsProviderV170.notifier)
                        .update((c) => c.copyWith(subFontSize: v));
                    unawaited(_applyMpvSubtitleProps());
                  },
                ),
                Row(
                  children: [
                    Text(
                      s.isThai ? 'ระยะห่างจากขอบล่าง' : 'Bottom Margin',
                      style: const TextStyle(color: VeloxColors.mutedForeground),
                    ),
                    const Spacer(),
                    Text(
                      '${prefs.subBottomPadding.round()} px',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
                Slider(
                  value: prefs.subBottomPadding,
                  min: 12,
                  max: 120,
                  divisions: 27,
                  activeColor: VeloxColors.accent,
                  onChanged: (v) {
                    notifier.setSubBottomPadding(v);
                    unawaited(_applyMpvSubtitleProps());
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    s.isThai ? 'กล่องพื้นหลังซับโปร่งแสง' : 'Subtitle Background Box',
                  ),
                  value: prefs.subBackground,
                  activeThumbColor: VeloxColors.accent,
                  onChanged: (v) {
                    notifier.setSubBackground(v);
                    unawaited(_applyMpvSubtitleProps());
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _showSubDelayDialog(AppStrings s) {
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(s.subtitleDelay),
          content: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.remove_circle_outline_rounded),
                onPressed: () {
                  _applySubDelay(_subDelaySec - 0.5);
                  setDlg(() {});
                },
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  '${_subDelaySec >= 0 ? '+' : ''}${_subDelaySec.toStringAsFixed(1)}s',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.add_circle_outline_rounded),
                onPressed: () {
                  _applySubDelay(_subDelaySec + 0.5);
                  setDlg(() {});
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                _applySubDelay(0.0);
                setDlg(() {});
              },
              child: const Text('Reset'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(s.close),
            ),
          ],
        ),
      ),
    );
  }

  void _openChaptersSheet(AppStrings s) {
    final chapters = _chapters;
    if (chapters.isEmpty) return;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: VeloxColors.surface,
      builder: (ctx) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.symmetric(vertical: 12),
        children: [
          ListTile(
            title: Text(
              s.chapters,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          for (final ch in chapters)
            ListTile(
              leading: const Icon(
                Icons.bookmark_outline_rounded,
                color: VeloxColors.accent,
              ),
              title: Text(ch.name),
              trailing: Text(
                _fmt(ch.startPosition),
                style: const TextStyle(color: VeloxColors.mutedForeground),
              ),
              onTap: () {
                _player.seek(ch.startPosition);
                Navigator.pop(ctx);
                _flashGesture(ch.name);
              },
            ),
        ],
      ),
    );
  }

  void _openQualitySheet(AppStrings s) {
    if (_currentArgs.isOffline) return;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: VeloxColors.surface,
      builder: (ctx) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.symmetric(vertical: 12),
        children: [
          ListTile(
            title: Text(
              s.quality,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          for (final preset in QualityPreset.values)
            ListTile(
              leading: Icon(
                preset == _quality
                    ? Icons.check_circle_rounded
                    : Icons.high_quality_outlined,
                color: preset == _quality
                    ? VeloxColors.accent
                    : VeloxColors.mutedForeground,
              ),
              title: Text(preset.label),
              onTap: () {
                Navigator.pop(ctx);
                if (preset != _quality) _switchQuality(preset);
              },
            ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _osdTimer?.cancel();
    _progressTimer?.cancel();
    _clockTimer?.cancel();
    _sleepTimer?.cancel();
    _gestureTimer?.cancel();
    _countdownTimer?.cancel();
    for (final sub in _subs) {
      sub.cancel();
    }
    if (_currentArgs.isOffline) {
      _saveOfflineProgress();
    } else {
      unawaited(_stopOnlineSession());
    }
    _keyboardFocus.dispose();
    _secondarySubText.dispose();
    _player.dispose();
    unawaited(_exitFullscreen());
    super.dispose();
  }

  String get _titleText {
    if (_currentArgs.isOffline) {
      return _currentArgs.offlineTask!.displayLabel;
    }
    final item = _currentArgs.item!;
    return item.isEpisode && item.seriesName != null
        ? item.seriesName!
        : item.name;
  }

  String get _episodeSubtitle {
    if (_currentArgs.isOffline) return '';
    final item = _currentArgs.item!;
    if (item.isEpisode) {
      final code = item.episodeCode;
      return code.isNotEmpty ? '$code : ${item.name}' : item.name;
    }
    return '';
  }

  String get _clockText {
    final now = DateTime.now();
    return '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
  }

  String _fmt(Duration d) {
    final totalSec = d.inSeconds.clamp(0, 1 << 30);
    final h = totalSec ~/ 3600;
    final m = (totalSec % 3600) ~/ 60;
    final s = totalSec % 60;
    final mm = m.toString().padLeft(2, '0');
    final ss = s.toString().padLeft(2, '0');
    return h > 0 ? '$h:$mm:$ss' : '$mm:$ss';
  }

  Widget _buildAudioPopup(AppStrings s) {
    return GestureDetector(
      onTap: () {
        _osdTimer?.cancel();
        final tracks = _player.state.tracks.audio
            .where((t) => t.id != 'auto' && t.id != 'no')
            .toList();
        final current = _player.state.track.audio;
        final options = <YambyTrackOption<AudioTrack>>[
          YambyTrackOption<AudioTrack>(
            value: AudioTrack.no(),
            primaryLabel: s.sleepOff,
            selected: current.id == 'no',
          ),
          for (final t in tracks)
            () {
              final labels = formatYambyTrackLabels(
                language: t.language,
                title: t.title,
                codec: t.codec,
                isThai: s.isThai,
                fallbackLabel: 'Audio #${t.id}',
              );
              return YambyTrackOption<AudioTrack>(
                value: t,
                primaryLabel: labels.primary,
                secondaryLabel: labels.secondary,
                selected: t.id == current.id,
              );
            }(),
        ];
        showYambyTrackDrawer<AudioTrack>(
          context: context,
          options: options,
          onSelected: (track) {
            _player.setAudioTrack(track);
            if (track.id != 'no') {
              ref.read(playerPrefsProviderV148.notifier).setAudioLang(
                    track.language,
                    fallbackTitle: track.title,
                  );
            }
            _showOsd();
          },
        );
      },
      child: const _PlayerCircleBtn(icon: Icons.music_note_rounded),
    );
  }

  Widget _buildSubtitlePopup(AppStrings s) {
    return GestureDetector(
      onTap: () {
        _osdTimer?.cancel();
        final embedded = _player.state.tracks.subtitle
            .where((t) => t.id != 'auto' && t.id != 'no')
            .toList();
        final current = _player.state.track.subtitle;
        final externalOnline = _currentArgs.isOffline
            ? const <MediaStream>[]
            : (_activeSource?.externalSubtitles ?? const <MediaStream>[]);
        final externalOffline = _currentArgs.isOffline
            ? (_currentArgs.offlineTask?.subtitles ??
                const <DownloadedSubtitle>[])
            : const <DownloadedSubtitle>[];

        final options = <YambyTrackOption<Object>>[
          YambyTrackOption<Object>(
            value: SubtitleTrack.no(),
            primaryLabel: s.subOff,
            selected: current.id == 'no',
          ),
          for (final t in embedded)
            () {
              final labels = formatYambyTrackLabels(
                language: t.language,
                title: t.title,
                codec: t.codec,
                isThai: s.isThai,
                fallbackLabel: 'Subtitle #${t.id}',
              );
              return YambyTrackOption<Object>(
                value: t,
                primaryLabel: labels.primary,
                secondaryLabel: labels.secondary,
                selected: t.id == current.id,
              );
            }(),
          for (final ext in externalOnline)
            () {
              final labels = formatYambyTrackLabels(
                language: ext.language,
                title: ext.title ?? ext.displayTitle,
                codec: ext.codec ?? 'ext',
                isThai: s.isThai,
                fallbackLabel: ext.label,
              );
              return YambyTrackOption<Object>(
                value: ext,
                primaryLabel: labels.primary,
                secondaryLabel: labels.secondary ?? ext.label,
                selected: current.title == ext.label,
              );
            }(),
          for (final ext in externalOffline)
            () {
              final labels = formatYambyTrackLabels(
                language: ext.language,
                title: ext.title,
                codec: 'offline',
                isThai: s.isThai,
              );
              return YambyTrackOption<Object>(
                value: ext,
                primaryLabel: labels.primary,
                secondaryLabel: labels.secondary,
                selected: current.title == ext.title,
              );
            }(),
        ];

        showYambyTrackDrawer<Object>(
          context: context,
          options: options,
          onSelected: (choice) {
            final prefsNotifier = ref.read(playerPrefsProviderV148.notifier);
            if (choice is SubtitleTrack) {
              _player.setSubtitleTrack(choice);
              if (choice.id == 'no') {
                prefsNotifier.setSubLang('off');
              } else {
                prefsNotifier.setSubLang(
                  choice.language,
                  fallbackTitle: choice.title,
                );
              }
            } else if (choice is MediaStream && _api != null) {
              final url = _api!.buildExternalSubtitleUrl(
                _currentArgs.item!.id,
                _activeSource!.id,
                choice,
              );
              _player.setSubtitleTrack(
                SubtitleTrack.uri(
                  url,
                  title: choice.label,
                  language: choice.language,
                ),
              );
              prefsNotifier.setSubLang(
                choice.language,
                fallbackTitle:
                    '${choice.title ?? ''} ${choice.displayTitle ?? ''}',
              );
            } else if (choice is DownloadedSubtitle) {
              _player.setSubtitleTrack(
                SubtitleTrack.uri(
                  choice.localPath,
                  title: choice.title,
                  language: choice.language,
                ),
              );
              prefsNotifier.setSubLang(
                choice.language,
                fallbackTitle: choice.title,
              );
            }
            _showOsd();
          },
        );
      },
      child: const _PlayerCircleBtn(icon: Icons.subtitles_outlined),
    );
  }

  Widget _buildMorePopup(AppStrings s) {
    return PopupMenuButton<String>(
      tooltip: s.moreLabel,
      offset: const Offset(0, 44),
      color: VeloxColors.surface.withValues(alpha: 0.96),
      onSelected: (action) {
        if (action == 'sleep') {
          showDialog<void>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: Text(s.sleepTimer),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final m in [0, 15, 30, 45, 60])
                    ListTile(
                      title: Text(m == 0 ? s.sleepOff : s.sleepMinutes(m)),
                      trailing: _sleepMinutesLeft == m
                          ? const Icon(Icons.check_rounded,
                              color: VeloxColors.accent)
                          : null,
                      onTap: () {
                        Navigator.pop(ctx);
                        _setSleepTimer(m, s);
                      },
                    ),
                ],
              ),
            ),
          );
        } else if (action == 'info') {
          _showMediaInfoDialog(s);
        } else if (action == 'aspect') {
          setState(() => _aspectMode = _aspectMode.next);
          _flashGesture(_aspectMode.label(s));
        } else if (action == 'sub_size') {
          final next = SubtitleSizePreset
              .values[(_subSize.index + 1) % SubtitleSizePreset.values.length];
          setState(() => _subSize = next);
          unawaited(
            ref
                .read(appSettingsProviderV170.notifier)
                .update((c) => c.copyWith(subFontSize: next.fontSize)),
          );
          unawaited(_applyMpvSubtitleProps());
          _flashGesture('${next.label(s)} (${next.fontSize.round()})');
        } else if (action == 'sub_delay') {
          _showSubDelayDialog(s);
        } else if (action == 'sub_pos') {
          _showSubtitleStyleSheet(s);
        } else if (action == 'quality') {
          _openQualitySheet(s);
        } else if (action == 'chapters') {
          _openChaptersSheet(s);
        } else if (action == 'shader') {
          final cur = ref.read(appSettingsProviderV170).shaderPreset;
          final next = VeloxShaderPreset
              .values[(cur.index + 1) % VeloxShaderPreset.values.length];
          unawaited(
            ref
                .read(appSettingsProviderV170.notifier)
                .update((c) => c.copyWith(shaderPreset: next)),
          );
          final plat = _player.platform;
          if (plat is NativePlayer) {
            unawaited(VeloxShaderManagerV170.applyPreset(plat, next));
          }
          _flashGesture('Upscaler: ${next.label(isThai: s.isThai)}');
        } else if (action == 'dual_sub') {
          final tracks = _player.state.tracks.subtitle
              .where((t) => t.id != 'auto' && t.id != 'no')
              .toList();
          final options = <YambyTrackOption<String>>[
            YambyTrackOption<String>(
              value: 'no',
              primaryLabel: s.isThai ? 'ปิดซับรอง (ซับ 2 ภาษา)' : 'Off (Dual Sub)',
              selected: _secondarySubId == 'no',
            ),
            for (final t in tracks)
              () {
                final labels = formatYambyTrackLabels(
                  language: t.language,
                  title: t.title,
                  codec: t.codec,
                  isThai: s.isThai,
                  fallbackLabel: 'Subtitle #${t.id}',
                );
                return YambyTrackOption<String>(
                  value: t.id,
                  primaryLabel: labels.primary,
                  secondaryLabel: labels.secondary,
                  selected: _secondarySubId == t.id,
                );
              }(),
          ];
          showYambyTrackDrawer<String>(
            context: context,
            options: options,
            onSelected: (sid) {
              setState(() => _secondarySubId = sid);
              if (sid == 'no') _secondarySubText.value = '';
              final plat = _player.platform;
              if (plat is NativePlayer) {
                unawaited(plat.setProperty('secondary-sid', sid));
              }
              _showOsd();
            },
          );
        } else if (action == 'nerd_stats') {
          final cur = ref.read(appSettingsProviderV170).showNerdStats;
          unawaited(
            ref
                .read(appSettingsProviderV170.notifier)
                .update((c) => c.copyWith(showNerdStats: !cur)),
          );
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem(
          value: 'sleep',
          child: Row(
            children: [
              const Icon(Icons.bedtime_outlined, size: 18),
              const SizedBox(width: 10),
              Text(_sleepMinutesLeft > 0
                  ? '${s.sleepTimer} (${_sleepMinutesLeft}m)'
                  : s.sleepTimer),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'info',
          child: Row(
            children: [
              const Icon(Icons.info_outline_rounded, size: 18),
              const SizedBox(width: 10),
              Text(s.mediaInfo),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'aspect',
          child: Row(
            children: [
              const Icon(Icons.aspect_ratio_rounded, size: 18),
              const SizedBox(width: 10),
              Text('${s.videoAspect}: ${_aspectMode.label(s)}'),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'sub_pos',
          child: Row(
            children: [
              const Icon(Icons.format_align_center_rounded, size: 18),
              const SizedBox(width: 10),
              Text(s.isThai ? 'ตำแหน่ง & พื้นหลังซับ' : 'Subtitle Position & BG'),
            ],
          ),
        ),
        if (!_currentArgs.isOffline)
          PopupMenuItem(
            value: 'quality',
            child: Row(
              children: [
                const Icon(Icons.high_quality_outlined, size: 18),
                const SizedBox(width: 10),
                Text('${s.quality}: ${_quality.isDirect ? 'Direct' : _quality.label.split(' ').first}'),
              ],
            ),
          ),
        if (_chapters.isNotEmpty)
          PopupMenuItem(
            value: 'chapters',
            child: Row(
              children: [
                const Icon(Icons.bookmarks_outlined, size: 18),
                const SizedBox(width: 10),
                Text(s.chapters),
              ],
            ),
          ),
        PopupMenuItem(
          value: 'sub_size',
          child: Row(
            children: [
              const Icon(Icons.format_size_rounded, size: 18),
              const SizedBox(width: 10),
              Text('${s.subtitleScale}: ${_subSize.label(s)}'),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'shader',
          child: Row(
            children: [
              const Icon(Icons.auto_awesome_rounded, size: 18),
              const SizedBox(width: 10),
              Text(
                '${s.isThai ? 'AI อัปสเกลภาพ' : 'AI Upscaler'}: ${ref.read(appSettingsProviderV170).shaderPreset.name.toUpperCase()}',
              ),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'dual_sub',
          child: Row(
            children: [
              const Icon(Icons.closed_caption_rounded, size: 18),
              const SizedBox(width: 10),
              Text(s.isThai ? 'ซับ 2 ภาษา (ซับรอง)' : 'Dual Subtitle (Top)'),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'nerd_stats',
          child: Row(
            children: [
              const Icon(Icons.speed_rounded, size: 18),
              const SizedBox(width: 10),
              Text(s.isThai ? 'ข้อมูลสตรีม (FPS/HW)' : 'Playback Stats'),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'sub_delay',
          child: Row(
            children: [
              const Icon(Icons.timer_outlined, size: 18),
              const SizedBox(width: 10),
              Text('${s.subtitleDelay} (${_subDelaySec.toStringAsFixed(1)}s)'),
            ],
          ),
        ),
      ],
      child: const _PlayerCircleBtn(icon: Icons.more_horiz_rounded),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProviderV144);
    final bridge = ref.read(platformBridgeProvider);
    final durationMs =
        _duration.inMilliseconds > 0 ? _duration.inMilliseconds.toDouble() : 1.0;
    final posMs = _position.inMilliseconds.toDouble().clamp(0.0, durationMs);
    final introWin = _activeIntroWindow;
    final inCredits = _inCreditsWindow;

    final item = _currentArgs.item;
    final logoUrl = (item != null &&
            !_currentArgs.isOffline &&
            _api != null &&
            item.logoImageTag != null)
        ? _api!.buildImageUrl(
            item.id,
            type: 'Logo',
            tag: item.logoImageTag,
            maxWidth: 420,
          )
        : null;

    final playerPrefs = ref.watch(playerPrefsProviderV148);
    final appCfg = ref.watch(appSettingsProviderV170);
    const subtitleConfig = SubtitleViewConfiguration(visible: false);

    return Focus(
      focusNode: _keyboardFocus,
      autofocus: true,
      onKeyEvent: _handleKeyEvent,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            // Video surface
            Center(
              child: Video(
                controller: _videoController,
                fit: _aspectMode.boxFit,
                controls: NoVideoControls,
                subtitleViewConfiguration: subtitleConfig,
              ),
            ),

            // Yamby-grade True Vector-Stroke Subtitle + Dual Subtitle Overlay
            Positioned.fill(
              child: YambySubtitleOverlayV170(
                player: _player,
                fontSize: appCfg.subFontSize,
                color: Color(appCfg.subColorHex),
                borderSize: appCfg.mpvSubBorderSize,
                shadowOffset: appCfg.mpvSubShadowOffset,
                bottomPadding: playerPrefs.subBottomPadding,
                showBackground: playerPrefs.subBackground,
                secondaryText: _secondarySubText,
                inPipMode: _inPipMode,
              ),
            ),

            // Optional Playback Nerd Stats Overlay
            if (appCfg.showNerdStats && _nerdStatsLine.isNotEmpty && !_inPipMode)
              Positioned(
                top: 12,
                left: 16,
                child: IgnorePointer(
                  child: SafeArea(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xB8000000),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.white24, width: 0.6),
                      ),
                      child: Text(
                        _nerdStatsLine,
                        style: const TextStyle(
                          color: Color(0xFF93C5FD),
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ),

            // Full-screen gesture layer (ALWAYS active for tap-to-toggle, double-tap seek, left brightness, right volume)
            if (!_inPipMode)
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: _toggleOsd,
                  onDoubleTapDown: (details) {
                    if (_locked) return;
                    final width = MediaQuery.sizeOf(context).width;
                    if (details.localPosition.dx < width / 2) {
                      _seekRelative(-ref.read(appSettingsProviderV170).rewindSeconds);
                    } else {
                      _seekRelative(ref.read(appSettingsProviderV170).forwardSeconds);
                    }
                  },
                  onVerticalDragStart: _onVerticalDragStart,
                  onVerticalDragUpdate: _onVerticalDragUpdate,
                  onVerticalDragEnd: _onVerticalDragEnd,
                  onLongPressStart: _onLongPressStart,
                  onLongPressEnd: _onLongPressEnd,
                  onHorizontalDragStart: _onHorizontalDragStart,
                  onHorizontalDragUpdate: _onHorizontalDragUpdate,
                  onHorizontalDragEnd: _onHorizontalDragEnd,
                ),
              ),

            if ((_loading || _buffering) && (!_osdVisible || _locked))
              const IgnorePointer(
                child: Center(
                  child: VeloxLoaderV160(size: 48),
                ),
              ),

            // Yamby-style OSD overlay (IgnorePointer on background gradient so taps pass cleanly to gesture layer!)
            if (!_inPipMode && _error == null)
              IgnorePointer(
                ignoring: !_osdVisible,
                child: AnimatedOpacity(
                  opacity: _osdVisible ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 190),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // Non-blocking dark gradient scrim (lets taps/drags hit GestureDetector underneath!)
                      const IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              stops: [0.0, 0.28, 0.72, 1.0],
                              colors: [
                                Color(0xB8000000),
                                Colors.transparent,
                                Colors.transparent,
                                Color(0xCC000000),
                              ],
                            ),
                          ),
                        ),
                      ),
                      SafeArea(
                        child: _locked
                            ? Align(
                                alignment: Alignment.centerLeft,
                                child: Padding(
                                  padding: const EdgeInsets.all(20),
                                  child: GestureDetector(
                                    onTap: () {
                                      setState(() => _locked = false);
                                      _showOsd();
                                    },
                                    child: const _PlayerCircleBtn(
                                      icon: Icons.lock_rounded,
                                    ),
                                  ),
                                ),
                              )
                            : Stack(
                                children: [
                                  // TOP BAR: Back + Logo/Title (left) | PiP, Aspect, More + Clock (right)
                                  Positioned(
                                    top: 8,
                                    left: 16,
                                    right: 16,
                                    child: AnimatedSlide(
                                      offset: _osdVisible
                                          ? Offset.zero
                                          : const Offset(0, -0.35),
                                      duration: const Duration(milliseconds: 220),
                                      curve: Curves.easeOutCubic,
                                      child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        GestureDetector(
                                          onTap: () =>
                                              Navigator.of(context).maybePop(),
                                          child: const _PlayerCircleBtn(
                                            icon: Icons.arrow_back_rounded,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: logoUrl != null
                                              ? Align(
                                                  alignment: Alignment.topLeft,
                                                  child: ConstrainedBox(
                                                    constraints:
                                                        const BoxConstraints(
                                                      maxHeight: 42,
                                                      maxWidth: 200,
                                                    ),
                                                    child: CachedNetworkImage(
                                                      imageUrl: logoUrl,
                                                      httpHeaders:
                                                          _api!.authHeaders,
                                                      fit: BoxFit.contain,
                                                      alignment:
                                                          Alignment.centerLeft,
                                                      errorWidget: (_, _, _) =>
                                                          _OsdTitleText(
                                                              _titleText),
                                                    ),
                                                  ),
                                                )
                                              : Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                    top: 8,
                                                  ),
                                                  child:
                                                      _OsdTitleText(_titleText),
                                                ),
                                        ),
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.end,
                                          children: [
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                GestureDetector(
                                                  onTap: () async {
                                                    final ok =
                                                        await bridge.enterPip();
                                                    if (!ok &&
                                                        context.mounted) {
                                                      _flashGesture(
                                                          s.pipUnsupported);
                                                    }
                                                  },
                                                  child: const _PlayerCircleBtn(
                                                    icon: Icons
                                                        .picture_in_picture_alt_rounded,
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                GestureDetector(
                                                  onTap: () {
                                                    setState(() => _aspectMode =
                                                        _aspectMode.next);
                                                    _flashGesture(
                                                        _aspectMode.label(s));
                                                    _showOsd();
                                                  },
                                                  child: const _PlayerCircleBtn(
                                                    icon: Icons
                                                        .fit_screen_rounded,
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                _buildMorePopup(s),
                                              ],
                                            ),
                                            const SizedBox(height: 5),
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                if (_batteryLevel != null && ref.watch(appSettingsProviderV170.select((c) => c.showPlayerBattery))) ...[
                                                  _YambyBatteryBadgeV146(
                                                    level: _batteryLevel!,
                                                  ),
                                                  const SizedBox(width: 6),
                                                ],
                                                if (ref.watch(appSettingsProviderV170.select((c) => c.showPlayerClock)))
                                                  Text(
                                                    _clockText,
                                                  style: TextStyle(
                                                    color: Colors.white
                                                        .withValues(alpha: 0.88),
                                                    fontSize: 11.5,
                                                    fontWeight: FontWeight.w600,
                                                    fontFeatures: const [
                                                      FontFeature.tabularFigures(),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                    ),
                                  ),

                                  // LEFT EDGE: Screenshot + Lock (slides from left)
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: AnimatedSlide(
                                      offset: _osdVisible
                                          ? Offset.zero
                                          : const Offset(-0.45, 0),
                                      duration: const Duration(milliseconds: 220),
                                      curve: Curves.easeOutCubic,
                                      child: Padding(
                                        padding: const EdgeInsets.only(left: 16),
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            GestureDetector(
                                              onTap: () => _takeScreenshot(s),
                                              child: const _PlayerCircleBtn(
                                                icon: Icons.camera_alt_outlined,
                                              ),
                                            ),
                                            const SizedBox(height: 12),
                                            GestureDetector(
                                              onTap: () =>
                                                  setState(() => _locked = true),
                                              child: const _PlayerCircleBtn(
                                                icon: Icons.lock_open_rounded,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),

                                  // RIGHT EDGE: Speed control (- 1.0x +, slides from right)
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: AnimatedSlide(
                                      offset: _osdVisible
                                          ? Offset.zero
                                          : const Offset(0.45, 0),
                                      duration: const Duration(milliseconds: 220),
                                      curve: Curves.easeOutCubic,
                                      child: Padding(
                                        padding: const EdgeInsets.only(right: 16),
                                        child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          GestureDetector(
                                            onTap: () => _stepSpeed(-1),
                                            child: const _PlayerCircleBtn(
                                              icon: Icons.remove_rounded,
                                              size: 34,
                                            ),
                                          ),
                                          GestureDetector(
                                            onTap: () {
                                              if (_playbackRate != 1.0) {
                                                setState(() => _playbackRate = 1.0);
                                                _player.setRate(1.0);
                                                _flashGesture('1.0x');
                                              }
                                            },
                                            child: Padding(
                                              padding: const EdgeInsets.symmetric(
                                                vertical: 6,
                                              ),
                                              child: Text(
                                                '${_playbackRate}x',
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                          ),
                                          GestureDetector(
                                            onTap: () => _stepSpeed(1),
                                            child: const _PlayerCircleBtn(
                                              icon: Icons.add_rounded,
                                              size: 34,
                                            ),
                                          ),
                                        ],
                                        ),
                                      ),
                                    ),
                                  ),

                                  // BOTTOM BAR: Prev/Next + Episode + Wavy Seekbar + Audio/Sub Floating Popups
                                  Positioned(
                                    left: 16,
                                    right: 16,
                                    bottom: 10,
                                    child: AnimatedSlide(
                                      offset: _osdVisible
                                          ? Offset.zero
                                          : const Offset(0, 0.35),
                                      duration: const Duration(milliseconds: 220),
                                      curve: Curves.easeOutCubic,
                                      child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        if (_hasPrevEpisode ||
                                            _hasNextEpisode ||
                                            _episodeSubtitle.isNotEmpty)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              bottom: 4,
                                            ),
                                            child: Row(
                                              children: [
                                                if (_hasPrevEpisode)
                                                  GestureDetector(
                                                    onTap: _playPrevEpisode,
                                                    child: const Padding(
                                                      padding: EdgeInsets.only(
                                                        right: 8,
                                                      ),
                                                      child: _PlayerCircleBtn(
                                                        icon: Icons
                                                            .skip_previous_rounded,
                                                        size: 32,
                                                        iconSize: 18,
                                                      ),
                                                    ),
                                                  ),
                                                if (_hasNextEpisode)
                                                  GestureDetector(
                                                    onTap: _playNextEpisode,
                                                    child: const Padding(
                                                      padding: EdgeInsets.only(
                                                        right: 10,
                                                      ),
                                                      child: _PlayerCircleBtn(
                                                        icon: Icons
                                                            .skip_next_rounded,
                                                        size: 32,
                                                        iconSize: 18,
                                                      ),
                                                    ),
                                                  ),
                                                if (_episodeSubtitle.isNotEmpty)
                                                  Expanded(
                                                    child: Text(
                                                      _episodeSubtitle,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: const TextStyle(
                                                        color: Colors.white,
                                                        fontSize: 13.5,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ),
                                        Row(
                                          children: [
                                            Text(
                                              '${_fmt(_position)} / ${_fmt(_duration)}',
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: Colors.white,
                                              ),
                                            ),
                                            Expanded(
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 12,
                                                ),
                                                child: _WavySeekbarV149(
                                                  value: durationMs > 0
                                                      ? (posMs / durationMs)
                                                          .clamp(0.0, 1.0)
                                                      : 0.0,
                                                  playing: _playing &&
                                                      !_buffering &&
                                                      !_loading,
                                                  onChanged: (ratio) {
                                                    final ms =
                                                        (ratio * durationMs)
                                                            .round();
                                                    _player.seek(
                                                      Duration(
                                                        milliseconds: ms,
                                                      ),
                                                    );
                                                    _showOsd();
                                                  },
                                                ),
                                              ),
                                            ),
                                            _buildAudioPopup(s),
                                            const SizedBox(width: 8),
                                            _buildSubtitlePopup(s),
                                          ],
                                        ),
                                      ],
                                    ),
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ],
                  ),
                ),
              ),

            // True screen-centered Play/Pause/Seek row (aligned on exact same vertical axis as Seek HUD, unaffected by notch SafeArea!)
            if (!_inPipMode && _error == null && !_locked)
              IgnorePointer(
                ignoring: !_osdVisible,
                child: AnimatedOpacity(
                  opacity: _osdVisible ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 190),
                  child: Align(
                    alignment: Alignment.center,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        GestureDetector(
                          onTap: () => _seekRelative(-ref.read(appSettingsProviderV170).rewindSeconds),
                          child: const _PlayerCircleBtn(
                            icon: Icons.fast_rewind_rounded,
                            size: 48,
                            iconSize: 26,
                          ),
                        ),
                        const SizedBox(width: 24),
                        GestureDetector(
                          onTap: () {
                            _player.playOrPause();
                            _showOsd();
                          },
                          child: Container(
                            width: 62,
                            height: 62,
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.45),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.22),
                              ),
                            ),
                            child: (_loading || _buffering)
                                ? const Center(
                                    child: SizedBox(
                                      width: 28,
                                      height: 28,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.6,
                                        color: Colors.white,
                                      ),
                                    ),
                                  )
                                : Center(
                                    child: AnimatedIcon(
                                      icon: AnimatedIcons.play_pause,
                                      progress: _playPauseCtrl,
                                      color: Colors.white,
                                      size: 34,
                                    ),
                                  ),
                          ),
                        ),
                        const SizedBox(width: 24),
                        GestureDetector(
                          onTap: () => _seekRelative(ref.read(appSettingsProviderV170).forwardSeconds),
                          child: const _PlayerCircleBtn(
                            icon: Icons.fast_forward_rounded,
                            size: 48,
                            iconSize: 26,
                          ),
                        ),
                      ],
                    ),
                        if ((_loading || _buffering) &&
                            _cacheSpeedLabel != null &&
                            ref.watch(appSettingsProviderV170.select((c) => c.showBufferSpeed))) ...[
                          const SizedBox(height: 10),
                          Text(
                            _cacheSpeedLabel!,
                            style: const TextStyle(
                              color: Color(0xFF93C5FD),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              fontFeatures: [FontFeature.tabularFigures()],
                              shadows: [
                                Shadow(color: Colors.black87, blurRadius: 6),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),

            // Long-Press 2.0x Speed Pill at top-center
            if (_holding2x && !_inPipMode)
              Positioned(
                top: 22,
                left: 0,
                right: 0,
                child: IgnorePointer(
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xD911131C),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: VeloxColors.accent.withValues(alpha: 0.6),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.fast_forward_rounded,
                            size: 16,
                            color: Color(0xFF93C5FD),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            '${ref.watch(appSettingsProviderV170.select((c) => c.holdSpeedRate)).toStringAsFixed(1)}x',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

            // Yamby-style top-center Seek Preview HUD (horizontal swipe & +-10s)
            if (_seekHudVisible && !_inPipMode)
              Positioned(
                top: 22,
                left: 0,
                right: 0,
                child: IgnorePointer(
                  child: Center(
                    child: _YambySeekHudV146(
                      target: _seekHudTarget,
                      duration: _duration,
                      deltaSeconds: _seekHudDeltaSec,
                    ),
                  ),
                ),
              ),

            // Yamby-style vertical pill HUD on the opposite side of the swiping thumb
            if (_draggingHud && !_inPipMode)
              Positioned(
                left: _draggingLeft ? null : 36,
                right: _draggingLeft ? 36 : null,
                top: 0,
                bottom: 0,
                child: IgnorePointer(
                  child: Center(
                    child: _YambyVerticalHudV145(
                      value: _hudValue.clamp(0.0, 1.0),
                      isBrightness: _draggingLeft,
                    ),
                  ),
                ),
              ),

            if (_gestureFeedback != null && !_draggingHud && !_inPipMode)
              IgnorePointer(
                child: Center(
                  child: GlassBox(
                    borderRadius: 16,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                    child: Text(
                      _gestureFeedback!,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),

            // Floating Skip Intro button
            if (introWin != null && !_inPipMode && !_locked && _error == null)
              Positioned(
                right: 24,
                bottom: _osdVisible ? 92 : 28,
                child: FilledButton.icon(
                  onPressed: () {
                    _player.seek(introWin.end);
                    _flashGesture(s.skippedIntro);
                  },
                  icon: const Icon(Icons.skip_next_rounded),
                  label: Text(s.skipIntro),
                ),
              ),

            // Floating Skip Credits button
            if (inCredits &&
                introWin == null &&
                !_showNextCountdown &&
                !_inPipMode &&
                !_locked &&
                _error == null)
              Positioned(
                right: 24,
                bottom: _osdVisible ? 92 : 28,
                child: FilledButton.icon(
                  onPressed: () => _skipCredits(s),
                  icon: const Icon(Icons.fast_forward_rounded),
                  label: Text(s.skipCredits),
                ),
              ),

            if (_error != null)
              Center(
                child: Container(
                  margin: const EdgeInsets.all(24),
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: VeloxColors.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: VeloxColors.destructive),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.error_outline_rounded,
                        color: VeloxColors.destructive,
                        size: 40,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white),
                      ),
                      const SizedBox(height: 14),
                      FilledButton(
                        onPressed: () => Navigator.of(context).maybePop(),
                        child: Text(s.back),
                      ),
                    ],
                  ),
                ),
              ),

            if (_showNextCountdown && !_inPipMode)
              Positioned(
                right: 24,
                bottom: 92,
                child: GlassBox(
                  borderRadius: 18,
                  padding: const EdgeInsets.all(16),
                  borderColor: VeloxColors.accent.withValues(alpha: 0.65),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        s.nextEpIn(_countdownSeconds),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          FilledButton(
                            autofocus: true,
                            onPressed: _playNextEpisode,
                            child: Text(s.playNext),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton(
                            onPressed: _cancelCountdown,
                            child: Text(s.cancel),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _OsdTitleText extends StatelessWidget {
  const _OsdTitleText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 16,
        fontWeight: FontWeight.w800,
        shadows: [Shadow(color: Colors.black87, blurRadius: 8)],
      ),
    );
  }
}

class _PlayerCircleBtn extends StatelessWidget {
  const _PlayerCircleBtn({
    required this.icon,
    this.size = 38,
    this.iconSize = 20,
  });

  final IconData icon;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.42),
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: Icon(icon, color: Colors.white, size: iconSize),
    );
  }
}

class _YambyVerticalHudV145 extends StatelessWidget {
  const _YambyVerticalHudV145({
    required this.value,
    required this.isBrightness,
  });

  final double value;
  final bool isBrightness;

  static const double _barWidth = 30;
  static const double _barHeight = 216;
  static const double _capWidth = 36;
  static const double _capHeight = 4;
  static const Color _barColor = Color(0xFF93C5FD);

  @override
  Widget build(BuildContext context) {
    final pct = (value * 100).round().clamp(0, 100);
    final fillHeight = (value * _barHeight).clamp(0.0, _barHeight);
    final capTop = (_barHeight - fillHeight - _capHeight - 4)
        .clamp(0.0, _barHeight - _capHeight);
    final badgeTop = (_barHeight - fillHeight - 6)
        .clamp(4.0, _barHeight - 32.0);
    final iconColor = fillHeight > 28 ? const Color(0xFF0F172A) : Colors.white;
    final iconData = isBrightness
        ? Icons.wb_sunny_outlined
        : (pct <= 0 ? Icons.music_off_rounded : Icons.music_note_rounded);

    final barColumn = SizedBox(
      width: _capWidth,
      height: _barHeight + 12,
      child: Stack(
        alignment: Alignment.bottomCenter,
        clipBehavior: Clip.none,
        children: [
          // Background track
          Positioned(
            bottom: 0,
            child: Container(
              width: _barWidth,
              height: _barHeight,
              decoration: BoxDecoration(
                color: const Color(0x88141A26),
                borderRadius: BorderRadius.circular(_barWidth / 2),
              ),
            ),
          ),
          // Filled bar
          if (fillHeight > 0)
            Positioned(
              bottom: 0,
              child: Container(
                width: _barWidth,
                height: fillHeight,
                decoration: BoxDecoration(
                  color: _barColor,
                  borderRadius: BorderRadius.vertical(
                    bottom: const Radius.circular(_barWidth / 2),
                    top: Radius.circular(fillHeight < _barWidth ? _barWidth / 2 : 4),
                  ),
                ),
              ),
            ),
          // Top horizontal cap bar
          Positioned(
            top: capTop + 10,
            child: Container(
              width: _capWidth,
              height: _capHeight,
              decoration: BoxDecoration(
                color: _barColor,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
          // Bottom icon inside bar
          Positioned(
            bottom: 8,
            child: Icon(iconData, size: 17, color: iconColor),
          ),
        ],
      ),
    );

    final valueBadge = SizedBox(
      height: _barHeight + 12,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            top: badgeTop + 6,
            left: isBrightness ? null : 0,
            right: isBrightness ? 0 : null,
            child: Container(
              constraints: const BoxConstraints(minWidth: 44),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFFE5E7EB),
                borderRadius: BorderRadius.circular(10),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x44000000),
                    blurRadius: 8,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Text(
                '$pct',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF111827),
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
        ],
      ),
    );

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: isBrightness
          ? [
              SizedBox(width: 48, child: valueBadge),
              const SizedBox(width: 8),
              barColumn,
            ]
          : [
              barColumn,
              const SizedBox(width: 8),
              SizedBox(width: 48, child: valueBadge),
            ],
    );
  }
}


class _YambyBatteryBadgeV146 extends StatelessWidget {
  const _YambyBatteryBadgeV146({required this.level});

  final int level;

  @override
  Widget build(BuildContext context) {
    final color = level <= 20
        ? const Color(0xFFEF4444)
        : (level <= 40 ? const Color(0xFFF59E0B) : const Color(0xFF22C55E));
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            '$level',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              height: 1.1,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
        Container(
          width: 2,
          height: 6,
          margin: const EdgeInsets.only(left: 1),
          decoration: BoxDecoration(
            color: color,
            borderRadius: const BorderRadius.horizontal(
              right: Radius.circular(1.5),
            ),
          ),
        ),
      ],
    );
  }
}

class _YambySeekHudV146 extends StatelessWidget {
  const _YambySeekHudV146({
    required this.target,
    required this.duration,
    required this.deltaSeconds,
  });

  final Duration target;
  final Duration duration;
  final int deltaSeconds;

  String _fmt(Duration d) {
    final s = d.inSeconds.clamp(0, 86400 * 10);
    final h = s ~/ 3600;
    final m = (s % 3600) ~/ 60;
    final sec = s % 60;
    String two(int n) => n.toString().padLeft(2, '0');
    return h > 0 ? '${two(h)}:${two(m)}:${two(sec)}' : '${two(m)}:${two(sec)}';
  }

  String _fmtDelta(int sec) {
    final sign = sec >= 0 ? '+' : '-';
    final abs = sec.abs();
    if (abs < 60) return '$sign${abs}s';
    final m = abs ~/ 60;
    final rem = abs % 60;
    return '$sign${m.toString().padLeft(2, '0')}:${rem.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final ratio = duration.inMilliseconds > 0
        ? (target.inMilliseconds / duration.inMilliseconds).clamp(0.0, 1.0)
        : 0.0;
    const barWidth = 128.0;
    final dotLeft = (ratio * (barWidth - 8)).clamp(0.0, barWidth - 8);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xCC11131C),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.09)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x66000000),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${_fmt(target)} / ${_fmt(duration)}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 5),
          Text(
            _fmtDelta(deltaSeconds),
            style: const TextStyle(
              color: Color(0xFF93C5FD),
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 9),
          SizedBox(
            width: barWidth,
            height: 10,
            child: Stack(
              alignment: Alignment.centerLeft,
              children: [
                Container(
                  width: barWidth,
                  height: 3.5,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                Container(
                  width: (ratio * barWidth).clamp(0.0, barWidth),
                  height: 3.5,
                  decoration: BoxDecoration(
                    color: const Color(0xFF93C5FD),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                Positioned(
                  left: dotLeft,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: Color(0xFF93C5FD),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}


/// Material 3 Expressive / Yamby-style Wavy Animated Seekbar:
/// - Continuously flowing sine wave on the played portion while playing
/// - Smoothly flattens into a straight horizontal line when paused
/// - Crisp vertical pill thumb + full tap/drag scrub support
class _WavySeekbarV149 extends StatefulWidget {
  const _WavySeekbarV149({
    required this.value,
    required this.playing,
    required this.onChanged,
  });

  final double value;
  final bool playing;
  final ValueChanged<double> onChanged;

  @override
  State<_WavySeekbarV149> createState() => _WavySeekbarV149State();
}

class _WavySeekbarV149State extends State<_WavySeekbarV149>
    with TickerProviderStateMixin {
  late final AnimationController _phaseCtrl;
  late final AnimationController _ampCtrl;

  @override
  void initState() {
    super.initState();
    _phaseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    _ampCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
      value: widget.playing ? 1.0 : 0.0,
    );
    if (widget.playing) _phaseCtrl.repeat();
  }

  @override
  void didUpdateWidget(covariant _WavySeekbarV149 oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.playing != oldWidget.playing) {
      if (widget.playing) {
        _phaseCtrl.repeat();
        _ampCtrl.forward();
      } else {
        _ampCtrl.reverse().whenComplete(() {
          if (!widget.playing && mounted) _phaseCtrl.stop();
        });
      }
    }
  }

  @override
  void dispose() {
    _phaseCtrl.dispose();
    _ampCtrl.dispose();
    super.dispose();
  }

  void _scrub(double localX, double width) {
    if (width <= 0) return;
    widget.onChanged((localX / width).clamp(0.0, 1.0));
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => _scrub(d.localPosition.dx, width),
          onHorizontalDragStart: (d) => _scrub(d.localPosition.dx, width),
          onHorizontalDragUpdate: (d) => _scrub(d.localPosition.dx, width),
          child: SizedBox(
            height: 32,
            width: double.infinity,
            child: AnimatedBuilder(
              animation: Listenable.merge([_phaseCtrl, _ampCtrl]),
              builder: (_, _) => CustomPaint(
                painter: _WavySeekbarPainterV149(
                  progress: widget.value.clamp(0.0, 1.0),
                  phase: _phaseCtrl.value * 2 * math.pi,
                  amplitude: 2.8 * _ampCtrl.value,
                  activeColor: const Color(0xFF93C5FD),
                  inactiveColor: Colors.white.withValues(alpha: 0.28),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _WavySeekbarPainterV149 extends CustomPainter {
  const _WavySeekbarPainterV149({
    required this.progress,
    required this.phase,
    required this.amplitude,
    required this.activeColor,
    required this.inactiveColor,
  });

  final double progress;
  final double phase;
  final double amplitude;
  final Color activeColor;
  final Color inactiveColor;

  @override
  void paint(Canvas canvas, Size size) {
    final cy = size.height / 2;
    final thumbX = (progress * size.width).clamp(4.0, size.width - 4.0);

    // Inactive straight track (right of thumb)
    final inactivePaint = Paint()
      ..color = inactiveColor
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    if (thumbX + 6 < size.width) {
      canvas.drawLine(
        Offset(thumbX + 6, cy),
        Offset(size.width, cy),
        inactivePaint,
      );
    }

    // Active wavy (or flattened when paused) track (left of thumb)
    final activeEnd = (thumbX - 6).clamp(0.0, size.width);
    if (activeEnd > 1.0) {
      final activePaint = Paint()
        ..color = activeColor
        ..strokeWidth = 3.4
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;

      if (amplitude < 0.08) {
        canvas.drawLine(Offset(0, cy), Offset(activeEnd, cy), activePaint);
      } else {
        const wavelength = 22.0;
        final path = Path();
        for (double x = 0; x <= activeEnd; x += 2.0) {
          final fadeEdge = ((activeEnd - x) / 10.0).clamp(0.0, 1.0);
          final y = cy +
              math.sin((x / wavelength) * 2 * math.pi - phase) *
                  amplitude *
                  fadeEdge;
          if (x == 0) {
            path.moveTo(x, y);
          } else {
            path.lineTo(x, y);
          }
        }
        canvas.drawPath(path, activePaint);
      }
    }

    // Crisp vertical pill thumb (Yamby/M3 Expressive style)
    final thumbPaint = Paint()
      ..color = activeColor
      ..style = PaintingStyle.fill;
    final rrect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(thumbX, cy), width: 4.5, height: 17.0),
      const Radius.circular(3.0),
    );
    canvas.drawRRect(rrect, thumbPaint);
  }

  @override
  bool shouldRepaint(covariant _WavySeekbarPainterV149 old) {
    return old.progress != progress ||
        old.phase != phase ||
        old.amplitude != amplitude;
  }
}
