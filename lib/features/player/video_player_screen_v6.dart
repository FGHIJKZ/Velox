import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../app/theme_v7.dart';
import '../../core/api/media_server_api_v1_4_3.dart';
import '../../core/i18n/app_strings_v1_4_3.dart';
import '../../core/models/download_task_v4.dart';
import '../../core/models/media_item_v1_4_1.dart';
import '../../core/providers.dart';
import '../../shared/widgets/glass_components_v3.dart';
import '../downloads/download_controller_v4.dart';
import 'player_args.dart';

enum SubtitleSizePreset {
  small(22.0),
  medium(28.0),
  large(34.0);

  const SubtitleSizePreset(this.fontSize);

  final double fontSize;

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

class VideoPlayerScreenV6 extends ConsumerStatefulWidget {
  const VideoPlayerScreenV6({super.key, required this.args});

  final PlayerArgs args;

  @override
  ConsumerState<VideoPlayerScreenV6> createState() =>
      _VideoPlayerScreenV6State();
}

class _VideoPlayerScreenV6State extends ConsumerState<VideoPlayerScreenV6> {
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

  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  bool _playing = false;
  bool _buffering = false;
  double _playbackRate = 1.0;
  bool _initialSeekDone = false;
  Duration? _pendingSeek;

  String? _gestureFeedback;
  Timer? _gestureTimer;
  double _dragStartValue = 0.5;
  bool _draggingLeft = true;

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
      configuration: const PlayerConfiguration(
        bufferSize: 32 * 1024 * 1024,
      ),
    );
    _videoController = VideoController(_player);

    _enterFullscreen();
    _bindPlayerStreams();
    _initPlayback();
  }

  Future<void> _enterFullscreen() async {
    await WakelockPlus.enable();
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    await SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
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
      if (mounted) setState(() => _playing = p);
      _reportOnlineProgress();
    }));
    _subs.add(_player.stream.buffering.listen((b) {
      if (mounted) setState(() => _buffering = b);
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
      await platform.setProperty('hwdec', 'auto-safe');
      await platform.setProperty('sub-ass', 'yes');
      await platform.setProperty('sub-back-color', '0/0/0/0');
      await platform.setProperty('sub-border-size', '2.2');
      await platform.setProperty('sub-shadow-offset', '1.2');
      await platform.setProperty('tls-verify', 'no');
      await platform.setProperty('ytdl', 'no');
      await platform.setProperty('network-timeout', '30');
      await platform.setProperty('user-agent', 'Velox/1.3');
    }
  }

  Future<void> _initPlayback({Duration? resumeOverride}) async {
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
      Media(streamUrl, httpHeaders: const {'User-Agent': 'Velox/1.3'}),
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

  MediaItem? get _nextOnlineEpisode {
    final cur = _currentArgs.item;
    if (cur == null || _currentArgs.episodeQueue.isEmpty) return null;
    final idx = _currentArgs.episodeQueue.indexWhere((e) => e.id == cur.id);
    if (idx < 0 || idx + 1 >= _currentArgs.episodeQueue.length) return null;
    return _currentArgs.episodeQueue[idx + 1];
  }

  DownloadTask? get _nextOfflineEpisode {
    final cur = _currentArgs.offlineTask;
    if (cur == null || _currentArgs.offlineQueue.isEmpty) return null;
    final idx = _currentArgs.offlineQueue.indexWhere((t) => t.id == cur.id);
    if (idx < 0 || idx + 1 >= _currentArgs.offlineQueue.length) return null;
    return _currentArgs.offlineQueue[idx + 1];
  }

  bool get _hasNextEpisode =>
      _nextOnlineEpisode != null || _nextOfflineEpisode != null;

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

  void _flashGesture(String text) {
    _gestureTimer?.cancel();
    if (mounted) setState(() => _gestureFeedback = text);
    _gestureTimer = Timer(const Duration(milliseconds: 900), () {
      if (mounted) setState(() => _gestureFeedback = null);
    });
  }

  void _seekRelative(int seconds) {
    final targetMs = (_position.inMilliseconds + seconds * 1000).clamp(
      0,
      _duration.inMilliseconds > 0 ? _duration.inMilliseconds : 1 << 30,
    );
    _player.seek(Duration(milliseconds: targetMs));
    _flashGesture(seconds > 0 ? '+${seconds}s' : '${seconds}s');
    _showOsd();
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
      _seekRelative(-10);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.mediaFastForward) {
      _seekRelative(10);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp ||
        key == LogicalKeyboardKey.arrowDown) {
      _showOsd();
      return KeyEventResult.ignored;
    }
    return KeyEventResult.ignored;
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

  void _openAudioSheet(AppStrings s) {
    final tracks = _player.state.tracks.audio
        .where((t) => t.id != 'auto' && t.id != 'no')
        .toList();
    final current = _player.state.track.audio;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: VeloxColors.surface,
      builder: (ctx) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.symmetric(vertical: 12),
        children: [
          ListTile(
            title: Text(
              s.audio,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          if (tracks.isEmpty) const ListTile(title: Text('Default')),
          for (final t in tracks)
            ListTile(
              leading: Icon(
                t.id == current.id
                    ? Icons.check_circle_rounded
                    : Icons.audiotrack_rounded,
                color: t.id == current.id
                    ? VeloxColors.accent
                    : VeloxColors.mutedForeground,
              ),
              title: Text(
                [
                  if (t.title != null && t.title!.isNotEmpty) t.title!,
                  if (t.language != null && t.language!.isNotEmpty)
                    t.language!.toUpperCase(),
                  if (t.codec != null && t.codec!.isNotEmpty)
                    t.codec!.toUpperCase(),
                ].join(' • ').ifEmpty('Audio #${t.id}'),
              ),
              onTap: () {
                _player.setAudioTrack(t);
                Navigator.pop(ctx);
              },
            ),
        ],
      ),
    );
  }

  void _openSubtitleSheet(AppStrings s) {
    final embedded = _player.state.tracks.subtitle
        .where((t) => t.id != 'auto' && t.id != 'no')
        .toList();
    final current = _player.state.track.subtitle;
    final externalOnline = _currentArgs.isOffline
        ? const <MediaStream>[]
        : (_activeSource?.externalSubtitles ?? const <MediaStream>[]);
    final externalOffline = _currentArgs.isOffline
        ? (_currentArgs.offlineTask?.subtitles ?? const <DownloadedSubtitle>[])
        : const <DownloadedSubtitle>[];

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: VeloxColors.surface,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: 12),
          children: [
            ListTile(
              title: Text(
                '${s.subtitles} (ASS / SRT / PGS)',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Wrap(
                spacing: 8,
                children: SubtitleSizePreset.values.map((preset) {
                  final selected = preset == _subSize;
                  return GestureDetector(
                    onTap: () {
                      setState(() => _subSize = preset);
                      setSheetState(() {});
                    },
                    child: PillTag(
                      label: preset.label(s),
                      color:
                          selected ? VeloxColors.accent : VeloxColors.elevated,
                    ),
                  );
                }).toList(),
              ),
            ),
            const Divider(height: 1),
            ListTile(
              leading: Icon(
                current.id == 'no'
                    ? Icons.check_circle_rounded
                    : Icons.subtitles_off_outlined,
                color: current.id == 'no'
                    ? VeloxColors.accent
                    : VeloxColors.mutedForeground,
              ),
              title: Text(s.subOff),
              onTap: () {
                _player.setSubtitleTrack(SubtitleTrack.no());
                Navigator.pop(ctx);
              },
            ),
            for (final t in embedded)
              ListTile(
                leading: Icon(
                  t.id == current.id
                      ? Icons.check_circle_rounded
                      : Icons.subtitles_rounded,
                  color: t.id == current.id
                      ? VeloxColors.accent
                      : VeloxColors.mutedForeground,
                ),
                title: Text(
                  [
                    if (t.title != null && t.title!.isNotEmpty) t.title!,
                    if (t.language != null && t.language!.isNotEmpty)
                      t.language!.toUpperCase(),
                    if (t.codec != null && t.codec!.isNotEmpty)
                      t.codec!.toUpperCase(),
                  ].join(' • ').ifEmpty('Subtitle #${t.id}'),
                ),
                onTap: () {
                  _player.setSubtitleTrack(t);
                  Navigator.pop(ctx);
                },
              ),
            for (final ext in externalOnline)
              ListTile(
                leading: const Icon(
                  Icons.cloud_download_outlined,
                  color: VeloxColors.mutedForeground,
                ),
                title: Text('${ext.label} (External)'),
                onTap: () {
                  final url = _api!.buildExternalSubtitleUrl(
                    _currentArgs.item!.id,
                    _activeSource!.id,
                    ext,
                  );
                  _player.setSubtitleTrack(
                    SubtitleTrack.uri(
                      url,
                      title: ext.label,
                      language: ext.language,
                    ),
                  );
                  Navigator.pop(ctx);
                },
              ),
            for (final ext in externalOffline)
              ListTile(
                leading: const Icon(
                  Icons.subtitles_outlined,
                  color: VeloxColors.mutedForeground,
                ),
                title: Text('${ext.title} (Offline)'),
                onTap: () {
                  _player.setSubtitleTrack(
                    SubtitleTrack.uri(
                      ext.localPath,
                      title: ext.title,
                      language: ext.language,
                    ),
                  );
                  Navigator.pop(ctx);
                },
              ),
          ],
        ),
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

  void _openSpeedSheet(AppStrings s) {
    const speeds = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: VeloxColors.surface,
      builder: (ctx) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.symmetric(vertical: 12),
        children: [
          ListTile(
            title: Text(
              s.speed,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          for (final sp in speeds)
            ListTile(
              leading: Icon(
                sp == _playbackRate
                    ? Icons.check_circle_rounded
                    : Icons.speed_rounded,
                color: sp == _playbackRate
                    ? VeloxColors.accent
                    : VeloxColors.mutedForeground,
              ),
              title: Text('${sp}x'),
              onTap: () {
                _player.setRate(sp);
                setState(() => _playbackRate = sp);
                Navigator.pop(ctx);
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
    _player.dispose();
    unawaited(_exitFullscreen());
    super.dispose();
  }

  String get _titleText {
    if (_currentArgs.isOffline) {
      return _currentArgs.offlineTask!.displayLabel;
    }
    final item = _currentArgs.item!;
    if (item.isEpisode && item.seriesName != null) {
      return '${item.seriesName} ${item.episodeCode} • ${item.name}';
    }
    return item.name;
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

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProviderV143);
    final bridge = ref.read(platformBridgeProvider);
    final durationMs =
        _duration.inMilliseconds > 0 ? _duration.inMilliseconds.toDouble() : 1.0;
    final posMs = _position.inMilliseconds.toDouble().clamp(0.0, durationMs);
    final introWin = _activeIntroWindow;
    final inCredits = _inCreditsWindow;

    final subtitleConfig = SubtitleViewConfiguration(
      style: TextStyle(
        height: 1.35,
        fontSize: _inPipMode ? 14.0 : _subSize.fontSize,
        letterSpacing: 0.15,
        color: Colors.white,
        fontWeight: FontWeight.w500,
        backgroundColor: Colors.transparent,
        shadows: const [
          Shadow(
            offset: Offset(0, 1.5),
            blurRadius: 4.0,
            color: Color(0xF0000000),
          ),
          Shadow(
            offset: Offset(0, 0),
            blurRadius: 8.0,
            color: Color(0xCC000000),
          ),
          Shadow(
            offset: Offset(1, 1),
            blurRadius: 2.0,
            color: Color(0xFF000000),
          ),
        ],
      ),
      textAlign: TextAlign.center,
      padding: EdgeInsets.fromLTRB(28, 0, 28, _inPipMode ? 8 : 22),
    );

    return Focus(
      focusNode: _keyboardFocus,
      autofocus: true,
      onKeyEvent: _handleKeyEvent,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            Center(
              child: Video(
                controller: _videoController,
                fit: _aspectMode.boxFit,
                controls: NoVideoControls,
                subtitleViewConfiguration: subtitleConfig,
              ),
            ),
            if (!_inPipMode)
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: _toggleOsd,
                  onDoubleTapDown: (details) {
                    if (_locked) return;
                    final width = MediaQuery.sizeOf(context).width;
                    if (details.localPosition.dx < width / 2) {
                      _seekRelative(-10);
                    } else {
                      _seekRelative(10);
                    }
                  },
                  onVerticalDragStart: (details) async {
                    if (_locked) return;
                    final width = MediaQuery.sizeOf(context).width;
                    _draggingLeft = details.localPosition.dx < width / 2;
                    _dragStartValue = _draggingLeft
                        ? await bridge.getBrightness()
                        : await bridge.getVolume();
                  },
                  onVerticalDragUpdate: (details) {
                    if (_locked) return;
                    final delta = -details.delta.dy / 220.0;
                    _dragStartValue = (_dragStartValue + delta).clamp(0.0, 1.0);
                    if (_draggingLeft) {
                      bridge.setBrightness(_dragStartValue);
                      _flashGesture(
                        '${s.brightness} ${(_dragStartValue * 100).round()}%',
                      );
                    } else {
                      bridge.setVolume(_dragStartValue);
                      _flashGesture(
                        '${s.volume} ${(_dragStartValue * 100).round()}%',
                      );
                    }
                  },
                ),
              ),
            if (_loading || _buffering)
              const Center(
                child: CircularProgressIndicator(color: VeloxColors.accent),
              ),
            if (_gestureFeedback != null && !_inPipMode)
              Center(
                child: GlassBox(
                  borderRadius: 16,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  child: Text(
                    _gestureFeedback!,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            // Floating Skip Intro button
            if (introWin != null && !_inPipMode && !_locked && _error == null)
              Positioned(
                right: 24,
                bottom: _osdVisible ? 132 : 36,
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
                bottom: _osdVisible ? 132 : 36,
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
                bottom: 98,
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
            if (_osdVisible && !_inPipMode && _error == null)
              AnimatedOpacity(
                opacity: _osdVisible ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 180),
                child: Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0xCC000000),
                        Colors.transparent,
                        Colors.transparent,
                        Color(0xDD000000),
                      ],
                    ),
                  ),
                  child: SafeArea(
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
                                child: const GlassBox(
                                  borderRadius: 999,
                                  padding: EdgeInsets.all(12),
                                  child: Icon(Icons.lock_rounded, size: 22),
                                ),
                              ),
                            ),
                          )
                        : Column(
                            children: [
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 10,
                                ),
                                child: Row(
                                  children: [
                                    GestureDetector(
                                      onTap: () =>
                                          Navigator.of(context).maybePop(),
                                      child: const GlassBox(
                                        borderRadius: 999,
                                        padding: EdgeInsets.all(9),
                                        child: Icon(Icons.arrow_back_rounded,
                                            size: 20),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            _titleText,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          Text(
                                            _currentArgs.isOffline
                                                ? s.offlineDirectPlay
                                                : (_isTranscoding
                                                    ? 'HLS • ${_quality.label}'
                                                    : 'Direct Play • libmpv'),
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color:
                                                  VeloxColors.mutedForeground,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    GestureDetector(
                                      onTap: () async {
                                        final ok = await bridge.enterPip();
                                        if (!ok && context.mounted) {
                                          _flashGesture(s.pipUnsupported);
                                        }
                                      },
                                      child: const GlassBox(
                                        borderRadius: 999,
                                        padding: EdgeInsets.all(9),
                                        child: Icon(
                                          Icons.picture_in_picture_alt_rounded,
                                          size: 20,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    GestureDetector(
                                      onTap: () =>
                                          setState(() => _locked = true),
                                      child: const GlassBox(
                                        borderRadius: 999,
                                        padding: EdgeInsets.all(9),
                                        child: Icon(Icons.lock_open_rounded,
                                            size: 20),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Spacer(),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  GestureDetector(
                                    onTap: () => _seekRelative(-10),
                                    child: const GlassBox(
                                      borderRadius: 999,
                                      padding: EdgeInsets.all(14),
                                      child: Icon(Icons.replay_10_rounded,
                                          size: 28),
                                    ),
                                  ),
                                  const SizedBox(width: 28),
                                  GestureDetector(
                                    onTap: () {
                                      _player.playOrPause();
                                      _showOsd();
                                    },
                                    child: Container(
                                      width: 68,
                                      height: 68,
                                      decoration: BoxDecoration(
                                        gradient: VeloxColors.accentGradient,
                                        shape: BoxShape.circle,
                                        boxShadow: [
                                          BoxShadow(
                                            color: VeloxColors.accent
                                                .withValues(alpha: 0.45),
                                            blurRadius: 24,
                                          ),
                                        ],
                                      ),
                                      child: Icon(
                                        _playing
                                            ? Icons.pause_rounded
                                            : Icons.play_arrow_rounded,
                                        color: Colors.white,
                                        size: 38,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 28),
                                  GestureDetector(
                                    onTap: () => _seekRelative(10),
                                    child: const GlassBox(
                                      borderRadius: 999,
                                      padding: EdgeInsets.all(14),
                                      child: Icon(Icons.forward_10_rounded,
                                          size: 28),
                                    ),
                                  ),
                                ],
                              ),
                              const Spacer(),
                              Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(18, 0, 18, 12),
                                child: GlassBox(
                                  borderRadius: 22,
                                  blur: 20,
                                  color: const Color(0xBA0D0F18),
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    8,
                                    16,
                                    10,
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Row(
                                        children: [
                                          Text(
                                            _fmt(_position),
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          Expanded(
                                            child: Slider(
                                              value: posMs,
                                              max: durationMs,
                                              activeColor: VeloxColors.accent,
                                              inactiveColor: Colors.white24,
                                              onChanged: (v) {
                                                _player.seek(
                                                  Duration(
                                                    milliseconds: v.round(),
                                                  ),
                                                );
                                                _showOsd();
                                              },
                                            ),
                                          ),
                                          Text(
                                            _fmt(_duration),
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color:
                                                  VeloxColors.mutedForeground,
                                            ),
                                          ),
                                        ],
                                      ),
                                      SingleChildScrollView(
                                        scrollDirection: Axis.horizontal,
                                        child: Row(
                                          children: [
                                            _CapsuleAction(
                                              icon: Icons.audiotrack_rounded,
                                              label: s.audio,
                                              onTap: () => _openAudioSheet(s),
                                            ),
                                            _CapsuleAction(
                                              icon: Icons.subtitles_rounded,
                                              label: s.subtitles,
                                              onTap: () =>
                                                  _openSubtitleSheet(s),
                                            ),
                                            _CapsuleAction(
                                              icon: Icons.aspect_ratio_rounded,
                                              label: _aspectMode.label(s),
                                              onTap: () {
                                                setState(() => _aspectMode =
                                                    _aspectMode.next);
                                                _flashGesture(
                                                  _aspectMode.label(s),
                                                );
                                                _showOsd();
                                              },
                                            ),
                                            if (_chapters.isNotEmpty)
                                              _CapsuleAction(
                                                icon: Icons
                                                    .bookmarks_outlined,
                                                label: s.chapters,
                                                onTap: () =>
                                                    _openChaptersSheet(s),
                                              ),
                                            if (!_currentArgs.isOffline)
                                              _CapsuleAction(
                                                icon:
                                                    Icons.high_quality_rounded,
                                                label: _quality.isDirect
                                                    ? 'Direct'
                                                    : _quality.label
                                                        .split(' ')
                                                        .first,
                                                onTap: () =>
                                                    _openQualitySheet(s),
                                              ),
                                            _CapsuleAction(
                                              icon: Icons.speed_rounded,
                                              label: '${_playbackRate}x',
                                              onTap: () => _openSpeedSheet(s),
                                            ),
                                            if (_hasNextEpisode)
                                              _CapsuleAction(
                                                icon: Icons.skip_next_rounded,
                                                label: s.nextEp,
                                                onTap: _playNextEpisode,
                                              ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CapsuleAction extends StatelessWidget {
  const _CapsuleAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: Colors.white),
              const SizedBox(width: 5),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

extension on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}
