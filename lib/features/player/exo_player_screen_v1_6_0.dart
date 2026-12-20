import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../app/theme_v7.dart';
import '../../core/api/media_server_api_v1_6_2.dart';
import '../../core/i18n/app_strings_v1_4_4.dart';
import '../../core/models/media_item_v1_4_6.dart';
import '../../core/providers.dart';
import '../../core/services/player_prefs_v1_4_8.dart';
import '../../shared/widgets/velox_loader_v1_6_0.dart';
import 'player_args.dart';

class _ExoTrackItem {
  const _ExoTrackItem({
    required this.type,
    required this.groupIndex,
    required this.trackIndex,
    required this.label,
    required this.language,
    required this.codec,
    required this.selected,
  });

  final String type;
  final int groupIndex;
  final int trackIndex;
  final String label;
  final String language;
  final String codec;
  final bool selected;

  String get displayName {
    final parts = <String>[
      if (language.isNotEmpty) language.toUpperCase(),
      if (label.isNotEmpty) label,
    ];
    return parts.isEmpty ? 'Track #$trackIndex' : parts.join(' • ');
  }
}

/// Embedded AndroidX Media3 ExoPlayer screen sharing Velox's Yamby OSD,
/// gestures (brightness/volume opposite-side swipe, horizontal swipe seek,
/// long-press 2x, tap-to-hide), sticky audio/subtitle prefs, and progress sync.
class ExoPlayerScreenV160 extends ConsumerStatefulWidget {
  const ExoPlayerScreenV160({super.key, required this.args});

  final PlayerArgs args;

  @override
  ConsumerState<ExoPlayerScreenV160> createState() =>
      _ExoPlayerScreenV160State();
}

class _ExoPlayerScreenV160State extends ConsumerState<ExoPlayerScreenV160>
    with SingleTickerProviderStateMixin {
  static const _control = MethodChannel('com.velox.player/exo_control');
  static const _events = EventChannel('com.velox.player/exo_events');
  static const _speedSteps = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];
  static const _aspectModes = ['fit', 'fill', 'stretch'];

  late PlayerArgs _currentArgs;
  MediaServerApi? _api;
  MediaSource? _activeSource;
  String _playSessionId = '';
  bool _viewReady = false;
  bool _loading = true;
  bool _buffering = false;
  bool _playing = false;
  String? _error;

  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  double _playbackRate = 1.0;
  bool _holding2x = false;
  double _preHoldRate = 1.0;
  int _aspectIdx = 0;

  bool _osdVisible = true;
  bool _locked = false;
  bool _inPipMode = false;
  Timer? _osdTimer;
  Timer? _progressTimer;
  Timer? _clockTimer;
  int? _batteryLevel;

  double _brightness = 0.5;
  double _volume = 0.5;
  bool _draggingLeft = true;
  bool _draggingHud = false;
  double _hudValue = 0.5;
  Timer? _hudHideTimer;

  bool _seekHudVisible = false;
  bool _isHorizontalDragging = false;
  Duration _seekDragStartPos = Duration.zero;
  Duration _seekHudTarget = Duration.zero;
  int _seekHudDeltaSec = 0;
  Timer? _seekHudTimer;

  String? _toastText;
  Timer? _toastTimer;

  List<_ExoTrackItem> _tracks = const [];
  StreamSubscription<dynamic>? _eventSub;
  StreamSubscription<bool>? _pipSub;
  late final AnimationController _playPauseCtrl;

  @override
  void initState() {
    super.initState();
    _currentArgs = widget.args;
    _playPauseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _enterFullscreen();
    _preloadHardware();
    _bindChannels();
    _clockTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      _refreshBattery();
      if (mounted) setState(() {});
    });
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
    await SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
  }

  Future<void> _preloadHardware() async {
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

  Future<void> _refreshBattery() async {
    final bat = await ref.read(platformBridgeProvider).getBatteryLevel();
    if (mounted && bat != null && bat != _batteryLevel) {
      setState(() => _batteryLevel = bat);
    }
  }

  void _bindChannels() {
    _pipSub = ref.read(platformBridgeProvider).pipModeStream.listen((inPip) {
      if (mounted) {
        setState(() {
          _inPipMode = inPip;
          if (inPip) _osdVisible = false;
        });
      }
    });
    _eventSub = _events.receiveBroadcastStream().listen((event) {
      if (!mounted || event is! Map) return;
      final type = event['type'] as String?;
      if (type == 'error') {
        setState(() {
          _error = (event['message'] as String?) ?? 'ExoPlayer error';
          _loading = false;
        });
        return;
      }
      final posMs = (event['positionMs'] as num?)?.toInt() ?? 0;
      final durMs = (event['durationMs'] as num?)?.toInt() ?? 0;
      final playing = (event['playing'] as bool?) ?? false;
      final buffering = (event['buffering'] as bool?) ?? false;
      final completed = (event['completed'] as bool?) ?? false;
      final tracksChanged = (event['tracksChanged'] as bool?) ?? false;

      if (playing != _playing) {
        if (playing) {
          _playPauseCtrl.forward();
        } else {
          _playPauseCtrl.reverse();
        }
      }
      setState(() {
        _position = Duration(milliseconds: posMs);
        _duration = Duration(milliseconds: durMs);
        _playing = playing;
        _buffering = buffering;
        if (durMs > 0 || playing) _loading = false;
      });
      if (tracksChanged) _refreshTracks();
      if (completed && _nextEpisode != null) _playEpisode(_nextEpisode!);
    });
  }

  Future<void> _startPlayback() async {
    if (!_viewReady) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final prefs = ref.read(playerPrefsProviderV148);
      if (_currentArgs.isOffline) {
        final task = _currentArgs.offlineTask!;
        final startMs = _currentArgs.startFromBeginning
            ? 0
            : (task.resumePositionTicks ~/ 10000);
        await _control.invokeMethod('load', {
          'url': 'file://${task.localVideoPath}',
          'headers': const <String, String>{},
          'startMs': startMs,
          'preferredAudioLang': prefs.preferredAudioLang,
          'preferredSubLang': prefs.preferredSubLang,
        });
      } else {
        final api = await ref.read(activeApiProvider.future);
        if (api == null) throw Exception('No active server');
        _api = api;
        final item = _currentArgs.item!;
        final info = await api.getPlaybackInfo(item.id);
        _playSessionId = info.playSessionId;
        final source = info.mediaSources
                .where((s) => s.id == _currentArgs.mediaSourceId)
                .firstOrNull ??
            info.mediaSources.firstOrNull;
        if (source == null) throw Exception('No playable media source');
        _activeSource = source;

        final streamUrl = api.buildDirectStreamUrl(item.id, source.id);
        final startMs = _currentArgs.startFromBeginning
            ? 0
            : (item.playbackPositionTicks ~/ 10000);

        await _control.invokeMethod('load', {
          'url': streamUrl,
          'headers': api.authHeaders,
          'startMs': startMs,
          'preferredAudioLang': prefs.preferredAudioLang,
          'preferredSubLang': prefs.preferredSubLang,
        });
        await _control.invokeMethod('setSubStyle', {
          'scale': 1.15,
          'background': prefs.subBackground,
        });

        await api.reportPlaybackStart(
          itemId: item.id,
          mediaSourceId: source.id,
          playSessionId: _playSessionId,
          positionTicks: startMs * 10000,
          isTranscoding: false,
        );
        _progressTimer?.cancel();
        _progressTimer = Timer.periodic(
          const Duration(seconds: 12),
          (_) => _reportProgress(),
        );
      }
      _showOsd();
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = '$e';
          _loading = false;
        });
      }
    }
  }

  Future<void> _refreshTracks() async {
    try {
      final raw = await _control.invokeMethod<List<dynamic>>('getTracks');
      if (raw == null || !mounted) return;
      final parsed = raw.whereType<Map>().map((m) {
        return _ExoTrackItem(
          type: (m['type'] as String?) ?? 'audio',
          groupIndex: (m['groupIndex'] as num?)?.toInt() ?? 0,
          trackIndex: (m['trackIndex'] as num?)?.toInt() ?? 0,
          label: (m['label'] as String?) ?? '',
          language: (m['language'] as String?) ?? '',
          codec: (m['codec'] as String?) ?? '',
          selected: (m['selected'] as bool?) ?? false,
        );
      }).toList();
      setState(() => _tracks = parsed);
    } catch (_) {}
  }

  Future<void> _reportProgress() async {
    if (_currentArgs.isOffline || _api == null || _activeSource == null) return;
    try {
      await _api!.reportPlaybackProgress(
        itemId: _currentArgs.item!.id,
        mediaSourceId: _activeSource!.id,
        playSessionId: _playSessionId,
        positionTicks: _position.inMicroseconds * 10,
        isPaused: !_playing,
        isTranscoding: false,
      );
    } catch (_) {}
  }

  Future<void> _stopSession() async {
    _progressTimer?.cancel();
    if (_currentArgs.isOffline || _api == null || _activeSource == null) return;
    try {
      await _api!.reportPlaybackStopped(
        itemId: _currentArgs.item!.id,
        mediaSourceId: _activeSource!.id,
        playSessionId: _playSessionId,
        positionTicks: _position.inMicroseconds * 10,
      );
    } catch (_) {}
  }

  MediaItem? get _prevEpisode {
    if (_currentArgs.isOffline) return null;
    final q = _currentArgs.episodeQueue;
    final idx = q.indexWhere((e) => e.id == _currentArgs.item?.id);
    return idx > 0 ? q[idx - 1] : null;
  }

  MediaItem? get _nextEpisode {
    if (_currentArgs.isOffline) return null;
    final q = _currentArgs.episodeQueue;
    final idx = q.indexWhere((e) => e.id == _currentArgs.item?.id);
    return (idx >= 0 && idx < q.length - 1) ? q[idx + 1] : null;
  }

  Future<void> _playEpisode(MediaItem ep) async {
    await _stopSession();
    _currentArgs = PlayerArgs.online(
      item: ep,
      episodeQueue: _currentArgs.episodeQueue,
      startFromBeginning: true,
      engine: PlayerEngine.exo,
    );
    await _startPlayback();
  }

  void _showOsd() {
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

  void _flash(String msg) {
    _toastTimer?.cancel();
    if (mounted) setState(() => _toastText = msg);
    _toastTimer = Timer(const Duration(milliseconds: 900), () {
      if (mounted) setState(() => _toastText = null);
    });
  }

  void _seekRelative(int sec) {
    final maxMs = _duration.inMilliseconds > 0 ? _duration.inMilliseconds : 1 << 30;
    final targetMs = (_position.inMilliseconds + sec * 1000).clamp(0, maxMs);
    _control.invokeMethod('seek', {'ms': targetMs});
    _seekHudTimer?.cancel();
    setState(() {
      _seekHudVisible = true;
      _seekHudTarget = Duration(milliseconds: targetMs);
      _seekHudDeltaSec = sec;
    });
    _seekHudTimer = Timer(const Duration(milliseconds: 900), () {
      if (mounted && !_isHorizontalDragging) {
        setState(() => _seekHudVisible = false);
      }
    });
  }

  void _stepSpeed(int delta) {
    final cur = _speedSteps.indexOf(_playbackRate);
    final next = ((cur < 0 ? 2 : cur) + delta).clamp(0, _speedSteps.length - 1);
    final rate = _speedSteps[next];
    _control.invokeMethod('setSpeed', {'speed': rate});
    setState(() => _playbackRate = rate);
    _flash('${rate}x');
    _showOsd();
  }

  String get _clockText {
    final now = DateTime.now();
    return '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
  }

  String _fmt(Duration d) {
    final s = d.inSeconds.clamp(0, 86400 * 10);
    final h = s ~/ 3600;
    final m = (s % 3600) ~/ 60;
    final sec = s % 60;
    String two(int n) => n.toString().padLeft(2, '0');
    return h > 0 ? '${two(h)}:${two(m)}:${two(sec)}' : '${two(m)}:${two(sec)}';
  }

  @override
  void dispose() {
    _osdTimer?.cancel();
    _progressTimer?.cancel();
    _clockTimer?.cancel();
    _hudHideTimer?.cancel();
    _seekHudTimer?.cancel();
    _toastTimer?.cancel();
    _eventSub?.cancel();
    _pipSub?.cancel();
    _playPauseCtrl.dispose();
    _stopSession();
    _exitFullscreen();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProviderV144);
    final item = _currentArgs.item;
    final title = _currentArgs.isOffline
        ? _currentArgs.offlineTask!.title
        : (item?.name ?? 'Velox');
    final logoUrl = (item != null && item.logoImageTag != null && _api != null)
        ? _api!.buildImageUrl(
            item.id,
            type: 'Logo',
            tag: item.logoImageTag,
            maxWidth: 420,
          )
        : null;
    final durationMs =
        _duration.inMilliseconds > 0 ? _duration.inMilliseconds.toDouble() : 1.0;
    final posMs = _position.inMilliseconds.toDouble().clamp(0.0, durationMs);
    final audioTracks = _tracks.where((t) => t.type == 'audio').toList();
    final subTracks = _tracks.where((t) => t.type == 'subtitle').toList();

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Native AndroidX Media3 ExoPlayer surface
          AndroidView(
            viewType: 'com.velox.player/exo_view',
            onPlatformViewCreated: (_) {
              _viewReady = true;
              _startPlayback();
            },
          ),

          // Full-screen gesture layer
          if (!_inPipMode)
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _toggleOsd,
                onDoubleTapDown: (d) {
                  if (_locked) return;
                  final w = MediaQuery.sizeOf(context).width;
                  _seekRelative(d.localPosition.dx < w / 2 ? -10 : 10);
                },
                onLongPressStart: (_) {
                  if (_locked || !_playing) return;
                  HapticFeedback.lightImpact();
                  _preHoldRate = _playbackRate;
                  _holding2x = true;
                  _control.invokeMethod('setSpeed', {'speed': 2.0});
                  setState(() {});
                },
                onLongPressEnd: (_) {
                  if (!_holding2x) return;
                  _holding2x = false;
                  _control.invokeMethod('setSpeed', {'speed': _preHoldRate});
                  setState(() {});
                },
                onVerticalDragStart: (d) {
                  if (_locked) return;
                  _hudHideTimer?.cancel();
                  _draggingLeft =
                      d.localPosition.dx < MediaQuery.sizeOf(context).width / 2;
                  setState(() {
                    _draggingHud = true;
                    _hudValue = _draggingLeft ? _brightness : _volume;
                  });
                },
                onVerticalDragUpdate: (d) {
                  if (_locked) return;
                  _hudHideTimer?.cancel();
                  final bridge = ref.read(platformBridgeProvider);
                  final delta = -d.delta.dy / 220.0;
                  if (_draggingLeft) {
                    _brightness = (_brightness + delta).clamp(0.01, 1.0);
                    unawaited(bridge.setBrightness(_brightness));
                    setState(() => _hudValue = _brightness);
                  } else {
                    _volume = (_volume + delta).clamp(0.0, 1.0);
                    unawaited(bridge.setVolume(_volume));
                    setState(() => _hudValue = _volume);
                  }
                },
                onVerticalDragEnd: (_) {
                  _hudHideTimer?.cancel();
                  _hudHideTimer = Timer(const Duration(milliseconds: 350), () {
                    if (mounted) setState(() => _draggingHud = false);
                  });
                },
                onHorizontalDragStart: (_) {
                  if (_locked || _duration.inMilliseconds <= 0) return;
                  _seekHudTimer?.cancel();
                  _isHorizontalDragging = true;
                  _seekDragStartPos = _position;
                  setState(() {
                    _seekHudVisible = true;
                    _seekHudTarget = _position;
                    _seekHudDeltaSec = 0;
                  });
                },
                onHorizontalDragUpdate: (d) {
                  if (!_isHorizontalDragging || _locked) return;
                  final w = MediaQuery.sizeOf(context).width.clamp(320.0, 2000.0);
                  final span = (_duration.inSeconds * 0.25).clamp(45.0, 180.0);
                  final nextSec =
                      (_seekHudTarget.inMilliseconds / 1000.0 + (d.delta.dx / w) * span)
                          .clamp(0.0, _duration.inMilliseconds / 1000.0);
                  final target = Duration(milliseconds: (nextSec * 1000).round());
                  setState(() {
                    _seekHudTarget = target;
                    _seekHudDeltaSec = (target - _seekDragStartPos).inSeconds;
                  });
                },
                onHorizontalDragEnd: (_) {
                  if (!_isHorizontalDragging) return;
                  _isHorizontalDragging = false;
                  _control.invokeMethod('seek', {'ms': _seekHudTarget.inMilliseconds});
                  _seekHudTimer?.cancel();
                  _seekHudTimer = Timer(const Duration(milliseconds: 550), () {
                    if (mounted) setState(() => _seekHudVisible = false);
                  });
                },
              ),
            ),

          if ((_loading || _buffering) && (!_osdVisible || _locked))
            const IgnorePointer(
              child: Center(
                child: VeloxLoaderV160(size: 48),
              ),
            ),

          // OSD Overlay
          if (!_inPipMode && _error == null)
            IgnorePointer(
              ignoring: !_osdVisible,
              child: AnimatedOpacity(
                opacity: _osdVisible ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 190),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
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
                                padding: const EdgeInsets.only(left: 16),
                                child: GestureDetector(
                                  onTap: () => setState(() => _locked = false),
                                  child: const _ExoCircleBtn(
                                    icon: Icons.lock_rounded,
                                  ),
                                ),
                              ),
                            )
                          : Stack(
                              children: [
                                // TOP BAR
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
                                          child: const _ExoCircleBtn(
                                            icon: Icons.arrow_back_rounded,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Row(
                                            children: [
                                              Flexible(
                                                child: logoUrl != null
                                                    ? ConstrainedBox(
                                                        constraints:
                                                            const BoxConstraints(
                                                          maxHeight: 40,
                                                          maxWidth: 190,
                                                        ),
                                                        child:
                                                            CachedNetworkImage(
                                                          imageUrl: logoUrl,
                                                          httpHeaders:
                                                              _api?.authHeaders,
                                                          fit: BoxFit.contain,
                                                          errorWidget:
                                                              (_, _, _) => Text(
                                                            title,
                                                            maxLines: 1,
                                                            overflow: TextOverflow
                                                                .ellipsis,
                                                            style:
                                                                const TextStyle(
                                                              color:
                                                                  Colors.white,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w700,
                                                              fontSize: 15,
                                                            ),
                                                          ),
                                                        ),
                                                      )
                                                    : Text(
                                                        title,
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: const TextStyle(
                                                          color: Colors.white,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          fontSize: 15,
                                                        ),
                                                      ),
                                              ),
                                              const SizedBox(width: 8),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 7,
                                                  vertical: 2.5,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: const Color(0xFF16A34A)
                                                      .withValues(alpha: 0.85),
                                                  borderRadius:
                                                      BorderRadius.circular(6),
                                                ),
                                                child: const Text(
                                                  'EXO',
                                                  style: TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 9.5,
                                                    fontWeight: FontWeight.w900,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.end,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                GestureDetector(
                                                  onTap: () => ref
                                                      .read(
                                                        platformBridgeProvider,
                                                      )
                                                      .enterPip(),
                                                  child: const _ExoCircleBtn(
                                                    icon: Icons
                                                        .picture_in_picture_alt_rounded,
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                GestureDetector(
                                                  onTap: () {
                                                    setState(() => _aspectIdx =
                                                        (_aspectIdx + 1) %
                                                            _aspectModes
                                                                .length);
                                                    final mode =
                                                        _aspectModes[_aspectIdx];
                                                    _control.invokeMethod(
                                                      'setResizeMode',
                                                      {'mode': mode},
                                                    );
                                                    _flash(mode.toUpperCase());
                                                  },
                                                  child: const _ExoCircleBtn(
                                                    icon: Icons
                                                        .fit_screen_rounded,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 5),
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                if (_batteryLevel != null) ...[
                                                  Container(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 5,
                                                      vertical: 1.5,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: _batteryLevel! <= 20
                                                          ? const Color(
                                                              0xFFEF4444)
                                                          : const Color(
                                                              0xFF22C55E),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                        4,
                                                      ),
                                                    ),
                                                    child: Text(
                                                      '$_batteryLevel',
                                                      style: const TextStyle(
                                                        color: Colors.white,
                                                        fontSize: 10,
                                                        fontWeight:
                                                            FontWeight.w800,
                                                      ),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 6),
                                                ],
                                                Text(
                                                  _clockText,
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 11.5,
                                                    fontWeight: FontWeight.w600,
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

                                // LEFT EDGE: Lock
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
                                      child: GestureDetector(
                                        onTap: () =>
                                            setState(() => _locked = true),
                                        child: const _ExoCircleBtn(
                                          icon: Icons.lock_open_rounded,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),

                                // RIGHT EDGE: Speed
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
                                            child: const _ExoCircleBtn(
                                              icon: Icons.remove_rounded,
                                              size: 34,
                                            ),
                                          ),
                                          Padding(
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
                                          GestureDetector(
                                            onTap: () => _stepSpeed(1),
                                            child: const _ExoCircleBtn(
                                              icon: Icons.add_rounded,
                                              size: 34,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),

                                // BOTTOM BAR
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
                                      children: [
                                        if (_prevEpisode != null ||
                                            _nextEpisode != null)
                                          Row(
                                            children: [
                                              if (_prevEpisode != null)
                                                GestureDetector(
                                                  onTap: () => _playEpisode(
                                                    _prevEpisode!,
                                                  ),
                                                  child: const _ExoCircleBtn(
                                                    icon: Icons
                                                        .skip_previous_rounded,
                                                    size: 32,
                                                  ),
                                                ),
                                              if (_nextEpisode != null) ...[
                                                const SizedBox(width: 8),
                                                GestureDetector(
                                                  onTap: () => _playEpisode(
                                                    _nextEpisode!,
                                                  ),
                                                  child: const _ExoCircleBtn(
                                                    icon:
                                                        Icons.skip_next_rounded,
                                                    size: 32,
                                                  ),
                                                ),
                                              ],
                                            ],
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
                                              child: Slider(
                                                value: posMs,
                                                max: durationMs,
                                                activeColor:
                                                    const Color(0xFF93C5FD),
                                                inactiveColor: Colors.white24,
                                                onChanged: (v) {
                                                  _control.invokeMethod('seek', {
                                                    'ms': v.round(),
                                                  });
                                                  _showOsd();
                                                },
                                              ),
                                            ),
                                            // Audio track popup
                                            PopupMenuButton<_ExoTrackItem>(
                                              tooltip: s.audio,
                                              color: VeloxColors.surface,
                                              onSelected: (t) {
                                                _control.invokeMethod(
                                                  'selectTrack',
                                                  {
                                                    'type': 'audio',
                                                    'groupIndex': t.groupIndex,
                                                    'trackIndex': t.trackIndex,
                                                  },
                                                );
                                                ref
                                                    .read(
                                                      playerPrefsProviderV148
                                                          .notifier,
                                                    )
                                                    .setAudioLang(
                                                      t.language,
                                                      fallbackTitle: t.label,
                                                    );
                                                _refreshTracks();
                                              },
                                              itemBuilder: (_) => [
                                                for (final t in audioTracks)
                                                  PopupMenuItem(
                                                    value: t,
                                                    child: Row(
                                                      children: [
                                                        Icon(
                                                          t.selected
                                                              ? Icons
                                                                  .check_rounded
                                                              : Icons
                                                                  .audiotrack_rounded,
                                                          size: 16,
                                                          color: t.selected
                                                              ? VeloxColors
                                                                  .indigoGlow
                                                              : VeloxColors
                                                                  .mutedForeground,
                                                        ),
                                                        const SizedBox(width: 8),
                                                        Flexible(
                                                          child: Text(
                                                            t.displayName,
                                                            overflow: TextOverflow
                                                                .ellipsis,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                              ],
                                              child: const _ExoCircleBtn(
                                                icon: Icons.music_note_rounded,
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            // Subtitle track popup
                                            PopupMenuButton<_ExoTrackItem?>(
                                              tooltip: s.subtitles,
                                              color: VeloxColors.surface,
                                              onSelected: (t) {
                                                final prefs = ref.read(
                                                  playerPrefsProviderV148
                                                      .notifier,
                                                );
                                                if (t == null) {
                                                  _control.invokeMethod(
                                                    'selectTrack',
                                                    {
                                                      'type': 'subtitle',
                                                      'groupIndex': -1,
                                                      'trackIndex': -1,
                                                    },
                                                  );
                                                  prefs.setSubLang('off');
                                                } else {
                                                  _control.invokeMethod(
                                                    'selectTrack',
                                                    {
                                                      'type': 'subtitle',
                                                      'groupIndex': t.groupIndex,
                                                      'trackIndex': t.trackIndex,
                                                    },
                                                  );
                                                  prefs.setSubLang(
                                                    t.language,
                                                    fallbackTitle: t.label,
                                                  );
                                                }
                                                _refreshTracks();
                                              },
                                              itemBuilder: (_) => [
                                                PopupMenuItem<_ExoTrackItem?>(
                                                  value: null,
                                                  child: Text(s.subOff),
                                                ),
                                                for (final t in subTracks)
                                                  PopupMenuItem<_ExoTrackItem?>(
                                                    value: t,
                                                    child: Row(
                                                      children: [
                                                        Icon(
                                                          t.selected
                                                              ? Icons
                                                                  .check_rounded
                                                              : Icons
                                                                  .subtitles_outlined,
                                                          size: 16,
                                                          color: t.selected
                                                              ? VeloxColors
                                                                  .indigoGlow
                                                              : VeloxColors
                                                                  .mutedForeground,
                                                        ),
                                                        const SizedBox(width: 8),
                                                        Flexible(
                                                          child: Text(
                                                            t.displayName,
                                                            overflow: TextOverflow
                                                                .ellipsis,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                              ],
                                              child: const _ExoCircleBtn(
                                                icon: Icons.subtitles_outlined,
                                              ),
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
                  ],
                ),
              ),
            ),

          // True screen-centered Play/Pause/Seek row
          if (!_inPipMode && _error == null && !_locked)
            IgnorePointer(
              ignoring: !_osdVisible,
              child: AnimatedOpacity(
                opacity: _osdVisible ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 190),
                child: Align(
                  alignment: Alignment.center,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      GestureDetector(
                        onTap: () => _seekRelative(-10),
                        child: const _ExoCircleBtn(
                          icon: Icons.fast_rewind_rounded,
                          size: 48,
                          iconSize: 26,
                        ),
                      ),
                      const SizedBox(width: 24),
                      GestureDetector(
                        onTap: () {
                          _control.invokeMethod('togglePlayPause');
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
                        onTap: () => _seekRelative(10),
                        child: const _ExoCircleBtn(
                          icon: Icons.fast_forward_rounded,
                          size: 48,
                          iconSize: 26,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          // Long-press 2.0x pill
          if (_holding2x && !_inPipMode)
            Positioned(
              top: 22,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: Center(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    decoration: BoxDecoration(
                      color: const Color(0xD911131C),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Text(
                      '» 2.0x',
                      style: TextStyle(
                        color: Color(0xFF93C5FD),
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
            ),

          // Top-center Seek HUD
          if (_seekHudVisible && !_inPipMode)
            Positioned(
              top: 22,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xCC11131C),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${_fmt(_seekHudTarget)} / ${_fmt(_duration)}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${_seekHudDeltaSec >= 0 ? '+' : ''}${_seekHudDeltaSec}s',
                          style: const TextStyle(
                            color: Color(0xFF93C5FD),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

          // Brightness/Volume opposite-side HUD
          if (_draggingHud && !_inPipMode)
            Positioned(
              left: _draggingLeft ? null : 36,
              right: _draggingLeft ? 36 : null,
              top: 0,
              bottom: 0,
              child: IgnorePointer(
                child: Center(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: const Color(0xCC141A26),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _draggingLeft
                              ? Icons.wb_sunny_outlined
                              : Icons.music_note_rounded,
                          color: const Color(0xFF93C5FD),
                          size: 18,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${(_hudValue * 100).round()}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

          if (_toastText != null && !_inPipMode)
            IgnorePointer(
              child: Center(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
                  decoration: BoxDecoration(
                    color: const Color(0xCC11131C),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    _toastText!,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),

          if (_error != null)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white70),
                    ),
                    const SizedBox(height: 14),
                    FilledButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      child: const Text('Back'),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ExoCircleBtn extends StatelessWidget {
  const _ExoCircleBtn({
    required this.icon,
    this.size = 40,
    this.iconSize = 21,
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
