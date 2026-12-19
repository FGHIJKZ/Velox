import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/media_item_v1_4_6.dart';
import '../providers.dart';

class PlayerPrefsV148 {
  const PlayerPrefsV148({
    this.preferredAudioLang = 'tha',
    this.preferredSubLang = 'tha',
    this.subBottomPadding = 22.0,
    this.subBackground = false,
  });

  /// Sticky last-chosen audio language code (e.g. 'tha', 'eng', 'zho', 'jpn', 'kor').
  final String preferredAudioLang;

  /// Sticky last-chosen subtitle language code (e.g. 'tha', 'eng', 'off').
  final String preferredSubLang;

  /// Subtitle vertical bottom margin in logical pixels (12..120).
  final double subBottomPadding;

  /// Whether to render a translucent dark background box behind subtitles.
  final bool subBackground;

  PlayerPrefsV148 copyWith({
    String? preferredAudioLang,
    String? preferredSubLang,
    double? subBottomPadding,
    bool? subBackground,
  }) {
    return PlayerPrefsV148(
      preferredAudioLang: preferredAudioLang ?? this.preferredAudioLang,
      preferredSubLang: preferredSubLang ?? this.preferredSubLang,
      subBottomPadding: subBottomPadding ?? this.subBottomPadding,
      subBackground: subBackground ?? this.subBackground,
    );
  }
}

class PlayerPrefsNotifierV148 extends Notifier<PlayerPrefsV148> {
  static const _kAudioLang = 'sticky_audio_lang';
  static const _kSubLang = 'sticky_sub_lang';
  static const _kSubBottom = 'sub_bottom_padding';
  static const _kSubBg = 'sub_background';

  @override
  PlayerPrefsV148 build() {
    _hydrate();
    return const PlayerPrefsV148();
  }

  Future<void> _hydrate() async {
    try {
      final db = ref.read(appDatabaseProvider);
      final audio = await db.getSetting(_kAudioLang);
      final sub = await db.getSetting(_kSubLang);
      final bottomRaw = await db.getSetting(_kSubBottom);
      final bgRaw = await db.getSetting(_kSubBg);
      state = PlayerPrefsV148(
        preferredAudioLang: (audio != null && audio.isNotEmpty) ? audio : 'tha',
        preferredSubLang: (sub != null && sub.isNotEmpty) ? sub : 'tha',
        subBottomPadding:
            (double.tryParse(bottomRaw ?? '') ?? 22.0).clamp(12.0, 120.0),
        subBackground: bgRaw == '1',
      );
    } catch (_) {}
  }

  Future<void> setAudioLang(String? rawLang, {String? fallbackTitle}) async {
    final norm = normalizeTrackLang(rawLang, fallbackTitle: fallbackTitle);
    if (norm.isEmpty || norm == state.preferredAudioLang) return;
    state = state.copyWith(preferredAudioLang: norm);
    try {
      await ref.read(appDatabaseProvider).setSetting(_kAudioLang, norm);
    } catch (_) {}
  }

  Future<void> setSubLang(String? rawLang, {String? fallbackTitle}) async {
    final norm = rawLang == 'off'
        ? 'off'
        : normalizeTrackLang(rawLang, fallbackTitle: fallbackTitle);
    if (norm.isEmpty || norm == state.preferredSubLang) return;
    state = state.copyWith(preferredSubLang: norm);
    try {
      await ref.read(appDatabaseProvider).setSetting(_kSubLang, norm);
    } catch (_) {}
  }

  Future<void> setSubBottomPadding(double px) async {
    final clamped = px.clamp(12.0, 120.0);
    state = state.copyWith(subBottomPadding: clamped);
    try {
      await ref
          .read(appDatabaseProvider)
          .setSetting(_kSubBottom, clamped.toStringAsFixed(0));
    } catch (_) {}
  }

  Future<void> setSubBackground(bool enabled) async {
    state = state.copyWith(subBackground: enabled);
    try {
      await ref
          .read(appDatabaseProvider)
          .setSetting(_kSubBg, enabled ? '1' : '0');
    } catch (_) {}
  }

  /// Normalizes Emby/Jellyfin/mpv language codes & titles into canonical 3-letter tags.
  static String normalizeTrackLang(String? lang, {String? fallbackTitle}) {
    final l = (lang ?? '').trim().toLowerCase();
    final t = (fallbackTitle ?? '').trim().toLowerCase();
    if (l == 'th' || l == 'tha' || t.contains('thai') || t.contains('ไทย')) {
      return 'tha';
    }
    if (l == 'en' || l == 'eng' || t.contains('english') || t.contains('อังกฤษ')) {
      return 'eng';
    }
    if (l == 'zh' ||
        l == 'zho' ||
        l == 'chi' ||
        l == 'cmn' ||
        t.contains('chinese') ||
        t.contains('mandarin') ||
        t.contains('จีน')) {
      return 'zho';
    }
    if (l == 'ja' || l == 'jpn' || t.contains('japanese') || t.contains('ญี่ปุ่น')) {
      return 'jpn';
    }
    if (l == 'ko' || l == 'kor' || t.contains('korean') || t.contains('เกาหลี')) {
      return 'kor';
    }
    if (l == 'vi' || l == 'vie' || t.contains('vietnam')) return 'vie';
    if (l.isNotEmpty) return l;
    return '';
  }

  static bool matchesPreferredLang(MediaStream stream, String preferredLang) {
    if (preferredLang.isEmpty || preferredLang == 'off') return false;
    final norm = normalizeTrackLang(
      stream.language,
      fallbackTitle: '${stream.title ?? ''} ${stream.displayTitle ?? ''}',
    );
    return norm == preferredLang ||
        (stream.language ?? '').toLowerCase().startsWith(preferredLang);
  }

  /// Picks the stream index matching the user's sticky preferred audio language,
  /// falling back to the default stream or first stream.
  static int? pickBestAudioIndex(
    List<MediaStream> audioStreams,
    String preferredLang,
  ) {
    if (audioStreams.isEmpty) return null;
    for (final s in audioStreams) {
      if (matchesPreferredLang(s, preferredLang)) return s.index;
    }
    for (final s in audioStreams) {
      if (s.isDefault) return s.index;
    }
    return audioStreams.first.index;
  }

  /// Picks the stream index matching the user's sticky preferred subtitle language,
  /// or -1 when preferredSubLang == 'off' or no matching subtitle exists.
  static int pickBestSubtitleIndex(
    List<MediaStream> subStreams,
    String preferredLang,
  ) {
    if (preferredLang == 'off' || subStreams.isEmpty) return -1;
    for (final s in subStreams) {
      if (matchesPreferredLang(s, preferredLang)) return s.index;
    }
    for (final s in subStreams) {
      if (s.isDefault) return s.index;
    }
    return -1;
  }
}

final playerPrefsProviderV148 =
    NotifierProvider<PlayerPrefsNotifierV148, PlayerPrefsV148>(
  PlayerPrefsNotifierV148.new,
);
