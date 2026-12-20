import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/player/player_args.dart';
import '../providers.dart';

enum VeloxLoaderStyle {
  morphBlob,
  pacman,
  threeDots,
  fourDots,
  solarOrbit,
  ring;

  static VeloxLoaderStyle fromName(String? name) {
    return VeloxLoaderStyle.values.firstWhere(
      (e) => e.name == name,
      orElse: () => VeloxLoaderStyle.fourDots,
    );
  }
}

class AppSettingsV161 {
  const AppSettingsV161({
    this.skipSplash = false,
    this.loaderStyle = VeloxLoaderStyle.fourDots,
    this.imageCacheLimitMb = 400,
    this.showRatingOnPoster = true,
    this.detailBackdropBlur = 0.0,
    this.swipeBrightness = true,
    this.swipeVolume = true,
    this.swipeSeek = true,
    this.longPress2x = true,
    this.holdSpeedRate = 2.0,
    this.rewindSeconds = 10,
    this.forwardSeconds = 10,
    this.showPlayerClock = true,
    this.showBufferSpeed = true,
    this.showPlayerBattery = true,
    this.defaultEngine = PlayerEngine.mpv,
    this.holdPlayAltEngine = true,
    this.orientationMode = 'landscape',
    this.showSkipIntro = true,
    this.autoSkipIntro = false,
    this.nextEpSeconds = 15,
    this.cacheSizeMb = 64,
    this.volumeBoost = 0,
    this.subColorHex = 0xFFFFFFFF,
    this.subFontSize = 44.0,
    this.mpvForceStereo = false,
    this.mpvHwdec = 'auto-safe',
    this.mpvSubBorderSize = 2.4,
    this.mpvSubShadowOffset = 1.2,
    this.mpvDeband = false,
    this.pauseOnScreenshot = false,
    this.autoCheckUpdate = true,
  });

  // Appearance
  final bool skipSplash;
  final VeloxLoaderStyle loaderStyle;

  // Image cache & Library
  final int imageCacheLimitMb;
  final bool showRatingOnPoster;
  final double detailBackdropBlur;

  // Gestures & Player UI
  final bool swipeBrightness;
  final bool swipeVolume;
  final bool swipeSeek;
  final bool longPress2x;
  final double holdSpeedRate;
  final int rewindSeconds;
  final int forwardSeconds;
  final bool showPlayerClock;
  final bool showBufferSpeed;
  final bool showPlayerBattery;

  // Player & Engine
  final PlayerEngine defaultEngine;
  final bool holdPlayAltEngine;
  final String orientationMode; // 'landscape' | 'sensor'
  final bool showSkipIntro;
  final bool autoSkipIntro;
  final int nextEpSeconds;
  final int cacheSizeMb;
  final int volumeBoost;
  final int subColorHex;
  final double subFontSize;

  // MPV Specific
  final bool mpvForceStereo;
  final String mpvHwdec; // 'auto-safe' | 'mediacodec' | 'mediacodec-copy' | 'no'
  final double mpvSubBorderSize;
  final double mpvSubShadowOffset;
  final bool mpvDeband;

  // Screenshot & System
  final bool pauseOnScreenshot;
  final bool autoCheckUpdate;

  AppSettingsV161 copyWith({
    bool? skipSplash,
    VeloxLoaderStyle? loaderStyle,
    int? imageCacheLimitMb,
    bool? showRatingOnPoster,
    double? detailBackdropBlur,
    bool? swipeBrightness,
    bool? swipeVolume,
    bool? swipeSeek,
    bool? longPress2x,
    double? holdSpeedRate,
    int? rewindSeconds,
    int? forwardSeconds,
    bool? showPlayerClock,
    bool? showBufferSpeed,
    bool? showPlayerBattery,
    PlayerEngine? defaultEngine,
    bool? holdPlayAltEngine,
    String? orientationMode,
    bool? showSkipIntro,
    bool? autoSkipIntro,
    int? nextEpSeconds,
    int? cacheSizeMb,
    int? volumeBoost,
    int? subColorHex,
    double? subFontSize,
    bool? mpvForceStereo,
    String? mpvHwdec,
    double? mpvSubBorderSize,
    double? mpvSubShadowOffset,
    bool? mpvDeband,
    bool? pauseOnScreenshot,
    bool? autoCheckUpdate,
  }) {
    return AppSettingsV161(
      skipSplash: skipSplash ?? this.skipSplash,
      loaderStyle: loaderStyle ?? this.loaderStyle,
      imageCacheLimitMb: imageCacheLimitMb ?? this.imageCacheLimitMb,
      showRatingOnPoster: showRatingOnPoster ?? this.showRatingOnPoster,
      detailBackdropBlur: detailBackdropBlur ?? this.detailBackdropBlur,
      swipeBrightness: swipeBrightness ?? this.swipeBrightness,
      swipeVolume: swipeVolume ?? this.swipeVolume,
      swipeSeek: swipeSeek ?? this.swipeSeek,
      longPress2x: longPress2x ?? this.longPress2x,
      holdSpeedRate: holdSpeedRate ?? this.holdSpeedRate,
      rewindSeconds: rewindSeconds ?? this.rewindSeconds,
      forwardSeconds: forwardSeconds ?? this.forwardSeconds,
      showPlayerClock: showPlayerClock ?? this.showPlayerClock,
      showBufferSpeed: showBufferSpeed ?? this.showBufferSpeed,
      showPlayerBattery: showPlayerBattery ?? this.showPlayerBattery,
      defaultEngine: defaultEngine ?? this.defaultEngine,
      holdPlayAltEngine: holdPlayAltEngine ?? this.holdPlayAltEngine,
      orientationMode: orientationMode ?? this.orientationMode,
      showSkipIntro: showSkipIntro ?? this.showSkipIntro,
      autoSkipIntro: autoSkipIntro ?? this.autoSkipIntro,
      nextEpSeconds: nextEpSeconds ?? this.nextEpSeconds,
      cacheSizeMb: cacheSizeMb ?? this.cacheSizeMb,
      volumeBoost: volumeBoost ?? this.volumeBoost,
      subColorHex: subColorHex ?? this.subColorHex,
      subFontSize: subFontSize ?? this.subFontSize,
      mpvForceStereo: mpvForceStereo ?? this.mpvForceStereo,
      mpvHwdec: mpvHwdec ?? this.mpvHwdec,
      mpvSubBorderSize: mpvSubBorderSize ?? this.mpvSubBorderSize,
      mpvSubShadowOffset: mpvSubShadowOffset ?? this.mpvSubShadowOffset,
      mpvDeband: mpvDeband ?? this.mpvDeband,
      pauseOnScreenshot: pauseOnScreenshot ?? this.pauseOnScreenshot,
      autoCheckUpdate: autoCheckUpdate ?? this.autoCheckUpdate,
    );
  }

  Map<String, dynamic> toJson() => {
        'skipSplash': skipSplash,
        'loaderStyle': loaderStyle.name,
        'imageCacheLimitMb': imageCacheLimitMb,
        'showRatingOnPoster': showRatingOnPoster,
        'detailBackdropBlur': detailBackdropBlur,
        'swipeBrightness': swipeBrightness,
        'swipeVolume': swipeVolume,
        'swipeSeek': swipeSeek,
        'longPress2x': longPress2x,
        'holdSpeedRate': holdSpeedRate,
        'rewindSeconds': rewindSeconds,
        'forwardSeconds': forwardSeconds,
        'showPlayerClock': showPlayerClock,
        'showBufferSpeed': showBufferSpeed,
        'showPlayerBattery': showPlayerBattery,
        'defaultEngine': defaultEngine.name,
        'holdPlayAltEngine': holdPlayAltEngine,
        'orientationMode': orientationMode,
        'showSkipIntro': showSkipIntro,
        'autoSkipIntro': autoSkipIntro,
        'nextEpSeconds': nextEpSeconds,
        'cacheSizeMb': cacheSizeMb,
        'volumeBoost': volumeBoost,
        'subColorHex': subColorHex,
        'subFontSize': subFontSize,
        'mpvForceStereo': mpvForceStereo,
        'mpvHwdec': mpvHwdec,
        'mpvSubBorderSize': mpvSubBorderSize,
        'mpvSubShadowOffset': mpvSubShadowOffset,
        'mpvDeband': mpvDeband,
        'pauseOnScreenshot': pauseOnScreenshot,
        'autoCheckUpdate': autoCheckUpdate,
      };

  factory AppSettingsV161.fromJson(Map<String, dynamic> j) {
    return AppSettingsV161(
      skipSplash: (j['skipSplash'] as bool?) ?? false,
      loaderStyle: VeloxLoaderStyle.fromName(j['loaderStyle'] as String?),
      imageCacheLimitMb: ((j['imageCacheLimitMb'] as num?)?.toInt() ?? 400).clamp(100, 2000),
      showRatingOnPoster: (j['showRatingOnPoster'] as bool?) ?? true,
      detailBackdropBlur: ((j['detailBackdropBlur'] as num?)?.toDouble() ?? 0.0).clamp(0.0, 20.0),
      swipeBrightness: (j['swipeBrightness'] as bool?) ?? true,
      swipeVolume: (j['swipeVolume'] as bool?) ?? true,
      swipeSeek: (j['swipeSeek'] as bool?) ?? true,
      longPress2x: (j['longPress2x'] as bool?) ?? true,
      holdSpeedRate: ((j['holdSpeedRate'] as num?)?.toDouble() ?? 2.0).clamp(1.5, 3.0),
      rewindSeconds: ((j['rewindSeconds'] as num?)?.toInt() ?? 10).clamp(5, 30),
      forwardSeconds: ((j['forwardSeconds'] as num?)?.toInt() ?? 10).clamp(5, 30),
      showPlayerClock: (j['showPlayerClock'] as bool?) ?? true,
      showBufferSpeed: (j['showBufferSpeed'] as bool?) ?? true,
      showPlayerBattery: (j['showPlayerBattery'] as bool?) ?? true,
      defaultEngine: (j['defaultEngine'] == 'exo') ? PlayerEngine.exo : PlayerEngine.mpv,
      holdPlayAltEngine: (j['holdPlayAltEngine'] as bool?) ?? true,
      orientationMode: (j['orientationMode'] as String?) ?? 'landscape',
      showSkipIntro: (j['showSkipIntro'] as bool?) ?? true,
      autoSkipIntro: (j['autoSkipIntro'] as bool?) ?? false,
      nextEpSeconds: ((j['nextEpSeconds'] as num?)?.toInt() ?? 15).clamp(0, 60),
      cacheSizeMb: ((j['cacheSizeMb'] as num?)?.toInt() ?? 64).clamp(32, 256),
      volumeBoost: ((j['volumeBoost'] as num?)?.toInt() ?? 0).clamp(0, 100),
      subColorHex: (j['subColorHex'] as num?)?.toInt() ?? 0xFFFFFFFF,
      subFontSize: ((j['subFontSize'] as num?)?.toDouble() ?? 44.0).clamp(24.0, 72.0),
      mpvForceStereo: (j['mpvForceStereo'] as bool?) ?? false,
      mpvHwdec: (j['mpvHwdec'] as String?) ?? 'auto-safe',
      mpvSubBorderSize: ((j['mpvSubBorderSize'] as num?)?.toDouble() ?? 2.4).clamp(0.0, 6.0),
      mpvSubShadowOffset: ((j['mpvSubShadowOffset'] as num?)?.toDouble() ?? 1.2).clamp(0.0, 6.0),
      mpvDeband: (j['mpvDeband'] as bool?) ?? false,
      pauseOnScreenshot: (j['pauseOnScreenshot'] as bool?) ?? false,
      autoCheckUpdate: (j['autoCheckUpdate'] as bool?) ?? true,
    );
  }
}

class AppSettingsNotifierV161 extends Notifier<AppSettingsV161> {
  static const _kSettingsJson = 'velox_settings_v160';

  @override
  AppSettingsV161 build() {
    _hydrate();
    return const AppSettingsV161();
  }

  Future<void> _hydrate() async {
    try {
      final raw = await ref.read(appDatabaseProvider).getSetting(_kSettingsJson);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          state = AppSettingsV161.fromJson(decoded);
        }
      }
    } catch (_) {}
  }

  Future<void> update(AppSettingsV161 Function(AppSettingsV161 s) transform) async {
    final next = transform(state);
    state = next;
    try {
      await ref
          .read(appDatabaseProvider)
          .setSetting(_kSettingsJson, jsonEncode(next.toJson()));
    } catch (_) {}
  }

  String exportJson() => const JsonEncoder.withIndent('  ').convert(state.toJson());

  Future<bool> importJson(String raw) async {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return false;
      final parsed = AppSettingsV161.fromJson(decoded);
      state = parsed;
      await ref
          .read(appDatabaseProvider)
          .setSetting(_kSettingsJson, jsonEncode(parsed.toJson()));
      return true;
    } catch (_) {
      return false;
    }
  }
}

final appSettingsProviderV161 =
    NotifierProvider<AppSettingsNotifierV161, AppSettingsV161>(
  AppSettingsNotifierV161.new,
);
