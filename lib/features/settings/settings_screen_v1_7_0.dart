import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import '../../app/theme_v1_6_6.dart';
import '../../core/i18n/app_strings_v1_4_4.dart';
import '../../core/services/app_settings_v1_7_0.dart';
import '../../core/services/player_prefs_v1_4_8.dart';
import '../../core/services/update_checker_v1_7_0.dart';
import '../../shared/widgets/tactile_press_v1_4_8.dart';
import '../../shared/widgets/update_dialog_v1_7_0.dart';
import '../../shared/widgets/velox_loader_v1_6_0.dart';
import 'package:go_router/go_router.dart';
import '../player/player_args.dart';
import '../player/shader_manager_v1_7_0.dart';

/// Yamby-inspired Material 3 Expressive OLED Settings Hub for Velox v1.6.0.
class SettingsScreenV170 extends ConsumerWidget {
  const SettingsScreenV170({super.key});

  void _pushSub(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(appStringsProviderV144);
    final cfg = ref.watch(appSettingsProviderV170);
    final notifier = ref.read(appSettingsProviderV170.notifier);
    final lang = ref.watch(appLanguageProviderV144);
    final autoTranslate = ref.watch(autoTranslateOverviewProviderV144);

    return Scaffold(
      backgroundColor: VeloxColors.background,
      appBar: AppBar(
        backgroundColor: VeloxColors.background,
        title: Text(s.isThai ? 'ตั้งค่า' : 'Settings'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(0, 4, 0, 48),
        children: [
          _SectionTitle(s.isThai ? 'รูปลักษณ์' : 'Appearance'),
          _NavTile(
            icon: Icons.language_rounded,
            title: s.isThai ? 'ภาษาแอป' : 'App Language',
            subtitle: lang == AppLanguage.th ? 'ไทย' : 'English',
            onTap: () {
              final next =
                  lang == AppLanguage.th ? AppLanguage.en : AppLanguage.th;
              ref.read(appLanguageProviderV144.notifier).setLanguage(next);
            },
          ),
          _NavTile(
            icon: Icons.hourglass_bottom_rounded,
            title: s.isThai
                ? 'แอนิเมชันกำลังโหลดที่กำหนดเอง'
                : 'Custom Loading Animation',
            subtitle: cfg.loaderStyle.name,
            onTap: () => _pushSub(context, const _LoaderPickerPageV160()),
          ),
          _SwitchTile(
            icon: Icons.translate_rounded,
            title: s.isThai ? 'แปลเรื่องย่ออัตโนมัติ' : 'Auto-translate Overview',
            subtitle: s.isThai
                ? 'แปลเรื่องย่อภาษาอื่นเป็นภาษาที่เลือกอัตโนมัติ'
                : 'Automatically translate foreign summaries',
            value: autoTranslate,
            onChanged: (v) => ref
                .read(autoTranslateOverviewProviderV144.notifier)
                .setEnabled(v),
          ),
          _SwitchTile(
            icon: Icons.rocket_launch_outlined,
            title: s.isThai ? 'ข้ามหน้าจอเปิดตัว' : 'Skip Splash Screen',
            value: cfg.skipSplash,
            onChanged: (v) => notifier.update((c) => c.copyWith(skipSplash: v)),
          ),

          _SectionTitle(s.isThai ? 'ทั่วไป' : 'General'),
          _NavTile(
            icon: Icons.storage_rounded,
            title: s.isThai ? 'แคชรูปภาพ' : 'Image Cache',
            subtitle: '${cfg.imageCacheLimitMb} MB',
            onTap: () => _pushSub(context, const _ImageCachePageV160()),
          ),
          _NavTile(
            icon: Icons.video_library_outlined,
            title: s.isThai ? 'คลังสื่อ' : 'Library',
            onTap: () => _pushSub(context, const _LibrarySettingsPageV160()),
          ),
          _NavTile(
            icon: Icons.admin_panel_settings_outlined,
            title: s.isThai ? 'จัดการเซิร์ฟเวอร์ & เส้นทางสำรอง' : 'Server Admin & Multi-URL',
            subtitle: s.isThai
                ? 'ดูสตรีมสด สั่งสแกนคลัง และสลับ URL LAN/WAN'
                : 'Active streams, library scan & alternate URLs',
            onTap: () => context.push('/admin'),
          ),

          _SectionTitle(s.isThai ? 'เครื่องเล่น' : 'Player'),
          _NavTile(
            icon: Icons.touch_app_outlined,
            title: s.isThai ? 'การโต้ตอบและ UI' : 'Gestures & UI',
            onTap: () => _pushSub(context, const _GesturesSettingsPageV160()),
          ),
          _NavTile(
            icon: Icons.play_arrow_outlined,
            title: s.isThai ? 'ตั้งค่าเครื่องเล่น' : 'Player Settings',
            onTap: () => _pushSub(context, const _PlayerSettingsPageV160()),
          ),
          _NavTile(
            icon: Icons.play_circle_outline_rounded,
            title: s.isThai ? 'เครื่องเล่น MPV' : 'MPV Player',
            subtitle: cfg.defaultEngine == PlayerEngine.exo ? 'ExoPlayer' : 'MPV',
            onTap: () => _pushSub(context, const _MpvSettingsPageV160()),
          ),
          _NavTile(
            icon: Icons.camera_alt_outlined,
            title: s.isThai ? 'จับภาพหน้าจอ' : 'Screenshot',
            onTap: () => _pushSub(context, const _ScreenshotSettingsPageV160()),
          ),

          _SectionTitle(s.isThai ? 'ระบบ' : 'System'),
          _NavTile(
            icon: Icons.save_outlined,
            title: s.isThai ? 'สำรองข้อมูล / กู้คืนข้อมูล' : 'Backup / Restore',
            onTap: () => _pushSub(context, const _BackupRestorePageV160()),
          ),
          _NavTile(
            icon: Icons.info_outline_rounded,
            title: s.isThai ? 'เกี่ยวกับ' : 'About',
            subtitle:
                'Velox v${UpdateCheckerV170.currentVersionName} (${UpdateCheckerV170.currentVersionCode})',
            onTap: () => _pushSub(context, const _AboutPageV160()),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// 1. Custom Loading Animation Picker (2-column live animated grid)
// =============================================================================
class _LoaderPickerPageV160 extends ConsumerWidget {
  const _LoaderPickerPageV160();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(appStringsProviderV144);
    final selected = ref.watch(appSettingsProviderV170).loaderStyle;
    final notifier = ref.read(appSettingsProviderV170.notifier);

    return Scaffold(
      backgroundColor: VeloxColors.background,
      appBar: AppBar(
        backgroundColor: VeloxColors.background,
        title: Text(
          s.isThai ? 'แอนิเมชันกำลังโหลดที่กำหนดเอง' : 'Custom Loading Animation',
        ),
      ),
      body: GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 14,
          mainAxisSpacing: 14,
          childAspectRatio: 1.08,
        ),
        itemCount: VeloxLoaderStyle.values.length,
        itemBuilder: (context, i) {
          final style = VeloxLoaderStyle.values[i];
          final isSelected = style == selected;
          return TactilePress(
            onTap: () => notifier.update((c) => c.copyWith(loaderStyle: style)),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              decoration: BoxDecoration(
                color: const Color(0xFF181C26),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: isSelected
                      ? const Color(0xFF93C5FD)
                      : VeloxColors.glassBorder,
                  width: isSelected ? 2 : 1,
                ),
              ),
              child: Stack(
                children: [
                  Center(child: VeloxLoaderV160(styleOverride: style, size: 54)),
                  if (isSelected)
                    const Positioned(
                      top: 10,
                      right: 10,
                      child: Icon(
                        Icons.check_rounded,
                        color: Color(0xFF93C5FD),
                        size: 20,
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

// =============================================================================
// 2. Image Cache Page
// =============================================================================
class _ImageCachePageV160 extends ConsumerStatefulWidget {
  const _ImageCachePageV160();

  @override
  ConsumerState<_ImageCachePageV160> createState() => _ImageCachePageV160State();
}

class _ImageCachePageV160State extends ConsumerState<_ImageCachePageV160> {
  double _cacheMb = 0;
  bool _clearing = false;

  @override
  void initState() {
    super.initState();
    _measureCache();
  }

  Future<void> _measureCache() async {
    try {
      final dir = await getTemporaryDirectory();
      var total = 0;
      await for (final f in dir.list(recursive: true, followLinks: false)) {
        if (f is File) total += await f.length();
      }
      if (mounted) setState(() => _cacheMb = total / (1024 * 1024));
    } catch (_) {}
  }

  Future<void> _clearCache() async {
    setState(() => _clearing = true);
    try {
      PaintingBinding.instance.imageCache.clear();
      PaintingBinding.instance.imageCache.clearLiveImages();
      final dir = await getTemporaryDirectory();
      await for (final entity in dir.list(followLinks: false)) {
        try {
          await entity.delete(recursive: true);
        } catch (_) {}
      }
    } catch (_) {}
    await _measureCache();
    if (mounted) {
      setState(() => _clearing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ref.read(appStringsProviderV144).isThai
                ? 'ล้างแคชรูปภาพเรียบร้อยแล้ว'
                : 'Image cache cleared',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProviderV144);
    final cfg = ref.watch(appSettingsProviderV170);
    final notifier = ref.read(appSettingsProviderV170.notifier);

    return Scaffold(
      backgroundColor: VeloxColors.background,
      appBar: AppBar(
        backgroundColor: VeloxColors.background,
        title: Text(s.isThai ? 'แคชรูปภาพ' : 'Image Cache'),
      ),
      body: ListView(
        children: [
          _SectionTitle(s.isThai ? 'แคชรูปภาพ' : 'Image Cache'),
          PopupMenuButton<int>(
            color: const Color(0xF51A1E2B),
            onSelected: (mb) =>
                notifier.update((c) => c.copyWith(imageCacheLimitMb: mb)),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 200, child: Text('200 MB')),
              PopupMenuItem(value: 400, child: Text('400 MB')),
              PopupMenuItem(value: 600, child: Text('600 MB')),
              PopupMenuItem(value: 1000, child: Text('1000 MB')),
            ],
            child: _NavTile(
              icon: Icons.storage_rounded,
              title: s.isThai ? 'จำกัดแคชรูปภาพ' : 'Image Cache Limit',
              subtitle: '${cfg.imageCacheLimitMb} MB',
              onTap: null,
            ),
          ),
          _NavTile(
            icon: Icons.cleaning_services_outlined,
            title: s.isThai ? 'ล้างแคชรูปภาพ' : 'Clear Image Cache',
            subtitle: _clearing
                ? (s.isThai ? 'กำลังล้าง...' : 'Clearing...')
                : '${_cacheMb.toStringAsFixed(2)} MB',
            onTap: _clearing ? null : _clearCache,
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// 3. Library Settings Page
// =============================================================================
class _LibrarySettingsPageV160 extends ConsumerWidget {
  const _LibrarySettingsPageV160();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(appStringsProviderV144);
    final cfg = ref.watch(appSettingsProviderV170);
    final notifier = ref.read(appSettingsProviderV170.notifier);

    return Scaffold(
      backgroundColor: VeloxColors.background,
      appBar: AppBar(
        backgroundColor: VeloxColors.background,
        title: Text(s.isThai ? 'คลังสื่อ' : 'Library'),
      ),
      body: ListView(
        children: [
          _SectionTitle(s.isThai ? 'คลังสื่อ' : 'Library'),
          _SwitchTile(
            icon: Icons.star_outline_rounded,
            title: s.isThai ? 'แสดงคะแนนบนหน้าปก' : 'Show Rating on Poster',
            value: cfg.showRatingOnPoster,
            onChanged: (v) =>
                notifier.update((c) => c.copyWith(showRatingOnPoster: v)),
          ),
          _SliderTile(
            icon: Icons.blur_on_rounded,
            title: s.isThai
                ? 'รัศมีเบลอสำหรับภาพพื้นหลัง'
                : 'Detail Backdrop Blur Radius',
            value: cfg.detailBackdropBlur,
            min: 0,
            max: 20,
            divisions: 20,
            valueLabel: cfg.detailBackdropBlur.round().toString(),
            onChanged: (v) =>
                notifier.update((c) => c.copyWith(detailBackdropBlur: v)),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// 4. Gestures & UI Settings Page
// =============================================================================
class _GesturesSettingsPageV160 extends ConsumerWidget {
  const _GesturesSettingsPageV160();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(appStringsProviderV144);
    final cfg = ref.watch(appSettingsProviderV170);
    final notifier = ref.read(appSettingsProviderV170.notifier);

    return Scaffold(
      backgroundColor: VeloxColors.background,
      appBar: AppBar(
        backgroundColor: VeloxColors.background,
        title: Text(s.isThai ? 'การโต้ตอบและ UI' : 'Gestures & UI'),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 36),
        children: [
          _SectionTitle(s.isThai ? 'ท่าทางควบคุมเครื่องเล่น' : 'Player Gestures'),
          _SwitchTile(
            icon: Icons.brightness_6_outlined,
            title: s.isThai
                ? 'ปัดแนวตั้งบนหน้าจอด้านซ้าย'
                : 'Left Vertical Swipe',
            subtitle: s.isThai ? 'ปรับความสว่างหน้าจอ' : 'Adjust brightness',
            value: cfg.swipeBrightness,
            onChanged: (v) =>
                notifier.update((c) => c.copyWith(swipeBrightness: v)),
          ),
          _SwitchTile(
            icon: Icons.volume_up_outlined,
            title: s.isThai
                ? 'ปัดแนวตั้งบนหน้าจอด้านขวา'
                : 'Right Vertical Swipe',
            subtitle: s.isThai ? 'ปรับระดับเสียงระบบ' : 'Adjust volume',
            value: cfg.swipeVolume,
            onChanged: (v) =>
                notifier.update((c) => c.copyWith(swipeVolume: v)),
          ),
          _SwitchTile(
            icon: Icons.swap_horiz_rounded,
            title: s.isThai
                ? 'ปัดแนวนอนเพื่อกรอเวลาวิดีโอ'
                : 'Horizontal Swipe to Seek',
            value: cfg.swipeSeek,
            onChanged: (v) => notifier.update((c) => c.copyWith(swipeSeek: v)),
          ),
          _SwitchTile(
            icon: Icons.fast_forward_rounded,
            title: s.isThai ? 'กดค้างเพื่อเร่งความเร็ว' : 'Long-Press Speed Boost',
            value: cfg.longPress2x,
            onChanged: (v) =>
                notifier.update((c) => c.copyWith(longPress2x: v)),
          ),
          _SliderTile(
            icon: Icons.speed_rounded,
            title: s.isThai ? 'อัตราความเร็วเมื่อกดค้าง' : 'Long-Press Speed',
            value: cfg.holdSpeedRate,
            min: 1.5,
            max: 3.0,
            divisions: 6,
            valueLabel: '${cfg.holdSpeedRate.toStringAsFixed(2)}x',
            onChanged: (v) =>
                notifier.update((c) => c.copyWith(holdSpeedRate: v)),
          ),
          _SectionTitle(s.isThai ? 'อื่นๆ' : 'HUD & Seek'),
          _SwitchTile(
            icon: Icons.access_time_rounded,
            title: s.isThai ? 'แสดงเวลาบนตัวควบคุม' : 'Show Clock on OSD',
            value: cfg.showPlayerClock,
            onChanged: (v) =>
                notifier.update((c) => c.copyWith(showPlayerClock: v)),
          ),
          _SwitchTile(
            icon: Icons.network_check_rounded,
            title: s.isThai ? 'แสดงความเร็วบัฟเฟอร์' : 'Show Buffer Speed',
            value: cfg.showBufferSpeed,
            onChanged: (v) =>
                notifier.update((c) => c.copyWith(showBufferSpeed: v)),
          ),
          _SwitchTile(
            icon: Icons.battery_std_rounded,
            title: s.isThai ? 'แสดงแบตเตอรี่บนตัวควบคุม' : 'Show Battery on OSD',
            value: cfg.showPlayerBattery,
            onChanged: (v) =>
                notifier.update((c) => c.copyWith(showPlayerBattery: v)),
          ),
          _SliderTile(
            icon: Icons.replay_10_rounded,
            title: s.isThai ? 'เวลาย้อนกลับ (วินาที)' : 'Rewind Step (sec)',
            value: cfg.rewindSeconds.toDouble(),
            min: 5,
            max: 30,
            divisions: 5,
            valueLabel: '${cfg.rewindSeconds}s',
            onChanged: (v) =>
                notifier.update((c) => c.copyWith(rewindSeconds: v.round())),
          ),
          _SliderTile(
            icon: Icons.forward_10_rounded,
            title: s.isThai ? 'เวลาข้ามไปข้างหน้า (วินาที)' : 'Forward Step (sec)',
            value: cfg.forwardSeconds.toDouble(),
            min: 5,
            max: 30,
            divisions: 5,
            valueLabel: '${cfg.forwardSeconds}s',
            onChanged: (v) =>
                notifier.update((c) => c.copyWith(forwardSeconds: v.round())),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// 5. Player Settings Page
// =============================================================================
class _PlayerSettingsPageV160 extends ConsumerWidget {
  const _PlayerSettingsPageV160();

  static const _langOptions = <(String code, String label)>[
    ('tha', 'ภาษาไทย (THA)'),
    ('eng', 'English (ENG)'),
    ('jpn', '日本語 (JPN)'),
    ('zho', '中文 (ZHO)'),
    ('kor', '한국어 (KOR)'),
  ];

  static const _subColors = <(int hex, String name)>[
    (0xFFFFFFFF, 'White'),
    (0xFFFDE047, 'Yellow'),
    (0xFF93C5FD, 'Sky Blue'),
    (0xFF86EFAC, 'Mint'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(appStringsProviderV144);
    final cfg = ref.watch(appSettingsProviderV170);
    final notifier = ref.read(appSettingsProviderV170.notifier);
    final prefs = ref.watch(playerPrefsProviderV148);
    final prefsNotifier = ref.read(playerPrefsProviderV148.notifier);

    return Scaffold(
      backgroundColor: VeloxColors.background,
      appBar: AppBar(
        backgroundColor: VeloxColors.background,
        title: Text(s.isThai ? 'ตั้งค่าเครื่องเล่น' : 'Player Settings'),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 36),
        children: [
          _SectionTitle(s.isThai ? 'ภาษาเริ่มต้น (จำครั้งล่าสุด)' : 'Track Languages'),
          PopupMenuButton<String>(
            color: const Color(0xF51A1E2B),
            onSelected: (code) => prefsNotifier.setAudioLang(code),
            itemBuilder: (_) => [
              for (final opt in _langOptions)
                PopupMenuItem(value: opt.$1, child: Text(opt.$2)),
            ],
            child: _NavTile(
              icon: Icons.music_note_rounded,
              title: s.isThai ? 'ภาษาเสียงที่ต้องการ' : 'Preferred Audio Language',
              subtitle: prefs.preferredAudioLang.toUpperCase(),
              onTap: null,
            ),
          ),
          PopupMenuButton<String>(
            color: const Color(0xF51A1E2B),
            onSelected: (code) => prefsNotifier.setSubLang(code),
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'off',
                child: Text(s.isThai ? 'ปิดคำบรรยาย' : 'Off'),
              ),
              for (final opt in _langOptions)
                PopupMenuItem(value: opt.$1, child: Text(opt.$2)),
            ],
            child: _NavTile(
              icon: Icons.subtitles_outlined,
              title: s.isThai
                  ? 'ภาษาคำบรรยายที่ต้องการ'
                  : 'Preferred Subtitle Language',
              subtitle: prefs.preferredSubLang.toUpperCase(),
              onTap: null,
            ),
          ),
          PopupMenuButton<String>(
            color: const Color(0xF51A1E2B),
            onSelected: (mode) =>
                notifier.update((c) => c.copyWith(orientationMode: mode)),
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'landscape',
                child: Text(s.isThai ? 'แนวนอน' : 'Landscape'),
              ),
              PopupMenuItem(
                value: 'sensor',
                child: Text(s.isThai ? 'ตามเซนเซอร์' : 'Auto Sensor'),
              ),
            ],
            child: _NavTile(
              icon: Icons.screen_rotation_outlined,
              title: s.isThai
                  ? 'การวางแนวเริ่มต้นของเครื่องเล่น'
                  : 'Default Orientation',
              subtitle: cfg.orientationMode == 'sensor'
                  ? (s.isThai ? 'ตามเซนเซอร์' : 'Auto Sensor')
                  : (s.isThai ? 'แนวนอน' : 'Landscape'),
              onTap: null,
            ),
          ),
          _SwitchTile(
            icon: Icons.skip_next_outlined,
            title: s.isThai ? 'แสดงปุ่ม "ข้ามช่วงแนะนำ"' : 'Show Skip Intro Button',
            value: cfg.showSkipIntro,
            onChanged: (v) =>
                notifier.update((c) => c.copyWith(showSkipIntro: v)),
          ),
          _SwitchTile(
            icon: Icons.bolt_rounded,
            title: s.isThai ? 'ข้ามช่วงแนะนำโดยตรง' : 'Auto Skip Intro',
            value: cfg.autoSkipIntro,
            onChanged: (v) =>
                notifier.update((c) => c.copyWith(autoSkipIntro: v)),
          ),
          _SliderTile(
            icon: Icons.av_timer_rounded,
            title: s.isThai ? 'เวลาแสดง "ตอนต่อไป" (วินาที)' : 'Next Episode Prompt (s)',
            value: cfg.nextEpSeconds.toDouble(),
            min: 0,
            max: 60,
            divisions: 12,
            valueLabel: '${cfg.nextEpSeconds}s',
            onChanged: (v) =>
                notifier.update((c) => c.copyWith(nextEpSeconds: v.round())),
          ),
          _SliderTile(
            icon: Icons.volume_up_rounded,
            title: s.isThai ? 'อัตราขยายระดับเสียง (Boost)' : 'Volume Boost',
            value: cfg.volumeBoost.toDouble(),
            min: 0,
            max: 100,
            divisions: 10,
            valueLabel: '+${cfg.volumeBoost}%',
            onChanged: (v) =>
                notifier.update((c) => c.copyWith(volumeBoost: v.round())),
          ),
          _SectionTitle(s.isThai ? 'แคชเครื่องเล่น' : 'Player Cache'),
          _SliderTile(
            icon: Icons.memory_rounded,
            title: s.isThai ? 'ขนาดแคช (MB)' : 'Buffer Size (MB)',
            value: cfg.cacheSizeMb.toDouble(),
            min: 32,
            max: 256,
            divisions: 7,
            valueLabel: '${cfg.cacheSizeMb} MB',
            onChanged: (v) =>
                notifier.update((c) => c.copyWith(cacheSizeMb: v.round())),
          ),
          _SectionTitle(s.isThai ? 'คำบรรยาย' : 'Subtitles'),
          _SliderTile(
            icon: Icons.format_size_rounded,
            title: s.isThai ? 'ขนาดตัวอักษรคำบรรยาย' : 'Subtitle Font Size',
            value: cfg.subFontSize,
            min: 24,
            max: 72,
            divisions: 24,
            valueLabel: '${cfg.subFontSize.round()}',
            onChanged: (v) =>
                notifier.update((c) => c.copyWith(subFontSize: v)),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            child: Row(
              children: [
                const Icon(
                  Icons.palette_outlined,
                  color: VeloxColors.mutedForeground,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    s.isThai ? 'สีตัวอักษรคำบรรยาย' : 'Subtitle Text Color',
                    style: const TextStyle(fontSize: 15),
                  ),
                ),
                for (final col in _subColors)
                  GestureDetector(
                    onTap: () => notifier.update(
                      (c) => c.copyWith(subColorHex: col.$1),
                    ),
                    child: Container(
                      width: 26,
                      height: 26,
                      margin: const EdgeInsets.only(left: 8),
                      decoration: BoxDecoration(
                        color: Color(col.$1),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: cfg.subColorHex == col.$1
                              ? VeloxColors.accent
                              : Colors.white24,
                          width: cfg.subColorHex == col.$1 ? 2.5 : 1,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          _SliderTile(
            icon: Icons.vertical_align_bottom_rounded,
            title: s.isThai ? 'ระยะห่างซับจากขอบล่าง' : 'Subtitle Bottom Margin',
            value: prefs.subBottomPadding,
            min: 12,
            max: 120,
            divisions: 27,
            valueLabel: '${prefs.subBottomPadding.round()}px',
            onChanged: (v) => prefsNotifier.setSubBottomPadding(v),
          ),
          _SwitchTile(
            icon: Icons.subtitles_rounded,
            title: s.isThai ? 'กล่องพื้นหลังซับโปร่งแสง' : 'Subtitle Background Box',
            value: prefs.subBackground,
            onChanged: (v) => prefsNotifier.setSubBackground(v),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// 6. MPV Player Settings Page
// =============================================================================
class _MpvSettingsPageV160 extends ConsumerWidget {
  const _MpvSettingsPageV160();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(appStringsProviderV144);
    final cfg = ref.watch(appSettingsProviderV170);
    final notifier = ref.read(appSettingsProviderV170.notifier);

    return Scaffold(
      backgroundColor: VeloxColors.background,
      appBar: AppBar(
        backgroundColor: VeloxColors.background,
        title: Text(s.isThai ? 'เครื่องเล่น MPV' : 'MPV Player'),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 36),
        children: [
          _SectionTitle(s.isThai ? 'เครื่องเล่นเริ่มต้น' : 'Default Engine'),
          PopupMenuButton<PlayerEngine>(
            color: const Color(0xF51A1E2B),
            onSelected: (eng) =>
                notifier.update((c) => c.copyWith(defaultEngine: eng)),
            itemBuilder: (_) => const [
              PopupMenuItem(value: PlayerEngine.mpv, child: Text('MPV')),
              PopupMenuItem(value: PlayerEngine.exo, child: Text('ExoPlayer')),
            ],
            child: _NavTile(
              icon: Icons.android_rounded,
              title: s.isThai ? 'เครื่องเล่นเริ่มต้น' : 'Default Player Engine',
              subtitle:
                  cfg.defaultEngine == PlayerEngine.exo ? 'ExoPlayer' : 'MPV',
              onTap: null,
            ),
          ),
          _SwitchTile(
            icon: Icons.touch_app_rounded,
            title: s.isThai
                ? "กดปุ่ม 'เล่น' ค้างไว้เพื่อเล่นด้วยเครื่องเล่นทางเลือก"
                : 'Hold Play to Use Alternate Engine',
            subtitle: s.isThai
                ? 'แตะปกติใช้เครื่องเล่นเริ่มต้น กดค้างสลับไปอีกตัวทันที'
                : 'Tap uses default engine; long-press uses the other engine',
            value: cfg.holdPlayAltEngine,
            onChanged: (v) =>
                notifier.update((c) => c.copyWith(holdPlayAltEngine: v)),
          ),
          _SectionTitle(s.isThai ? 'เครื่องเล่น MPV' : 'MPV Engine'),
          _SwitchTile(
            icon: Icons.headphones_rounded,
            title: s.isThai ? 'บังคับสเตอริโอ' : 'Force Stereo Downmix',
            value: cfg.mpvForceStereo,
            onChanged: (v) =>
                notifier.update((c) => c.copyWith(mpvForceStereo: v)),
          ),
          PopupMenuButton<String>(
            color: const Color(0xF51A1E2B),
            onSelected: (hw) =>
                notifier.update((c) => c.copyWith(mpvHwdec: hw)),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'auto-safe', child: Text('Auto')),
              PopupMenuItem(value: 'mediacodec', child: Text('HW+ (MediaCodec)')),
              PopupMenuItem(value: 'mediacodec-copy', child: Text('HW (Copy)')),
              PopupMenuItem(value: 'no', child: Text('SW (Software)')),
            ],
            child: _NavTile(
              icon: Icons.developer_board_rounded,
              title: s.isThai
                  ? 'ประเภทการถอดรหัสเริ่มต้น'
                  : 'Hardware Decoding Mode',
              subtitle: cfg.mpvHwdec,
              onTap: null,
            ),
          ),
          _SectionTitle(s.isThai ? 'คำบรรยาย & ขั้นสูง' : 'Subtitles & Advanced'),
          _SliderTile(
            icon: Icons.border_style_rounded,
            title: s.isThai ? 'ขนาดขอบคำบรรยาย' : 'Subtitle Border Size',
            value: cfg.mpvSubBorderSize,
            min: 0,
            max: 6,
            divisions: 12,
            valueLabel: cfg.mpvSubBorderSize.toStringAsFixed(1),
            onChanged: (v) =>
                notifier.update((c) => c.copyWith(mpvSubBorderSize: v)),
          ),
          _SliderTile(
            icon: Icons.layers_outlined,
            title: s.isThai ? 'ระยะเงาคำบรรยาย' : 'Subtitle Shadow Offset',
            value: cfg.mpvSubShadowOffset,
            min: 0,
            max: 6,
            divisions: 12,
            valueLabel: cfg.mpvSubShadowOffset.toStringAsFixed(1),
            onChanged: (v) =>
                notifier.update((c) => c.copyWith(mpvSubShadowOffset: v)),
          ),
          PopupMenuButton<VeloxShaderPreset>(
            color: const Color(0xF51A1E2B),
            onSelected: (p) => notifier.update((c) => c.copyWith(shaderPreset: p)),
            itemBuilder: (_) => [
              for (final p in VeloxShaderPreset.values)
                PopupMenuItem(value: p, child: Text(p.label(isThai: s.isThai))),
            ],
            child: _NavTile(
              icon: Icons.auto_awesome_rounded,
              title: s.isThai ? 'AI อัปสเกลภาพ (GLSL Shader)' : 'AI Video Upscaler (GLSL)',
              subtitle: cfg.shaderPreset.label(isThai: s.isThai),
              onTap: null,
            ),
          ),
          _SwitchTile(
            icon: Icons.bolt_rounded,
            title: s.isThai ? 'Turbo เปิดไฟล์ไว & บัฟเฟอร์ย้อนหลัง' : 'Turbo MKV Startup & Back-Buffer',
            subtitle: s.isThai
                ? 'ข้ามการสแกนไฟล์ MKV และเก็บบัฟเฟอร์ย้อนหลัง 25% ใน RAM'
                : 'Fast MKV probe & 25% backward RAM ring-buffer',
            value: cfg.mpvTurboStartup,
            onChanged: (v) => notifier.update((c) => c.copyWith(mpvTurboStartup: v)),
          ),
          _SwitchTile(
            icon: Icons.hdr_on_rounded,
            title: s.isThai ? 'โหมด GPU-Next (HDR / Dolby Vision)' : 'GPU-Next Renderer (HDR/DV)',
            value: cfg.mpvGpuNext,
            onChanged: (v) => notifier.update((c) => c.copyWith(mpvGpuNext: v)),
          ),
          _SwitchTile(
            icon: Icons.motion_photos_on_rounded,
            title: s.isThai ? 'แทรกเฟรมภาพนุ่ม (120Hz Interpolation)' : '120Hz Frame Interpolation',
            value: cfg.mpvInterpolation,
            onChanged: (v) => notifier.update((c) => c.copyWith(mpvInterpolation: v)),
          ),
          _SwitchTile(
            icon: Icons.speed_rounded,
            title: s.isThai ? 'แสดงข้อมูลสตรีม (FPS / HWDec / Buffer)' : 'Show Playback Stats Overlay',
            value: cfg.showNerdStats,
            onChanged: (v) => notifier.update((c) => c.copyWith(showNerdStats: v)),
          ),
          _SwitchTile(
            icon: Icons.gradient_rounded,
            title: 'Enable Deband',
            subtitle: s.isThai
                ? 'ลดรอยแถบสีในฉากมืด (ใช้ GPU เพิ่มขึ้นเล็กน้อย)'
                : 'Reduce color banding in dark scenes',
            value: cfg.mpvDeband,
            onChanged: (v) => notifier.update((c) => c.copyWith(mpvDeband: v)),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// 7. Screenshot Settings Page
// =============================================================================
class _ScreenshotSettingsPageV160 extends ConsumerWidget {
  const _ScreenshotSettingsPageV160();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(appStringsProviderV144);
    final cfg = ref.watch(appSettingsProviderV170);
    final notifier = ref.read(appSettingsProviderV170.notifier);

    return Scaffold(
      backgroundColor: VeloxColors.background,
      appBar: AppBar(
        backgroundColor: VeloxColors.background,
        title: Text(s.isThai ? 'จับภาพหน้าจอ' : 'Screenshot'),
      ),
      body: ListView(
        children: [
          _SectionTitle(s.isThai ? 'จับภาพหน้าจอ' : 'Screenshot'),
          _SwitchTile(
            icon: Icons.pause_circle_outline_rounded,
            title: s.isThai
                ? 'หยุดชั่วคราวเมื่อจับภาพหน้าจอ'
                : 'Pause on Screenshot',
            value: cfg.pauseOnScreenshot,
            onChanged: (v) =>
                notifier.update((c) => c.copyWith(pauseOnScreenshot: v)),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// 8. Backup & Restore Page
// =============================================================================
class _BackupRestorePageV160 extends ConsumerWidget {
  const _BackupRestorePageV160();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(appStringsProviderV144);
    final notifier = ref.read(appSettingsProviderV170.notifier);

    return Scaffold(
      backgroundColor: VeloxColors.background,
      appBar: AppBar(
        backgroundColor: VeloxColors.background,
        title: Text(
          s.isThai ? 'สำรองข้อมูล / กู้คืนข้อมูล' : 'Backup & Restore',
        ),
      ),
      body: ListView(
        children: [
          _SectionTitle(s.isThai ? 'การตั้งค่า (JSON)' : 'Settings Backup (JSON)'),
          _NavTile(
            icon: Icons.copy_rounded,
            title: s.isThai ? 'สำรองข้อมูล (คัดลอก JSON)' : 'Export Settings JSON',
            subtitle: s.isThai
                ? 'คัดลอกการตั้งค่าทั้งหมดลงคลิปบอร์ด'
                : 'Copy all settings to clipboard',
            onTap: () async {
              final json = notifier.exportJson();
              await Clipboard.setData(ClipboardData(text: json));
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      s.isThai
                          ? 'คัดลอกข้อมูลสำรองลงคลิปบอร์ดแล้ว'
                          : 'Settings copied to clipboard',
                    ),
                  ),
                );
              }
            },
          ),
          _NavTile(
            icon: Icons.restore_rounded,
            title: s.isThai ? 'กู้คืนข้อมูล (วาง JSON)' : 'Restore Settings JSON',
            subtitle: s.isThai
                ? 'วางข้อความ JSON ที่สำรองไว้เพื่อกู้คืน'
                : 'Paste backed-up JSON to restore',
            onTap: () async {
              final ctrl = TextEditingController();
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: Text(s.isThai ? 'กู้คืนการตั้งค่า' : 'Restore Settings'),
                  content: TextField(
                    controller: ctrl,
                    maxLines: 6,
                    decoration: const InputDecoration(
                      hintText: '{ ... }',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: Text(s.cancel),
                    ),
                    FilledButton(
                      onPressed: () async {
                        final res = await notifier.importJson(ctrl.text.trim());
                        if (ctx.mounted) Navigator.pop(ctx, res);
                      },
                      child: Text(s.isThai ? 'กู้คืน' : 'Restore'),
                    ),
                  ],
                ),
              );
              if (context.mounted && ok != null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      ok
                          ? (s.isThai ? 'กู้คืนการตั้งค่าเรียบร้อย' : 'Settings restored')
                          : (s.isThai ? 'รูปแบบ JSON ไม่ถูกต้อง' : 'Invalid JSON'),
                    ),
                  ),
                );
              }
            },
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// 9. About Page
// =============================================================================
class _AboutPageV160 extends ConsumerWidget {
  const _AboutPageV160();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(appStringsProviderV144);
    final cfg = ref.watch(appSettingsProviderV170);
    final notifier = ref.read(appSettingsProviderV170.notifier);

    return Scaffold(
      backgroundColor: VeloxColors.background,
      appBar: AppBar(
        backgroundColor: VeloxColors.background,
        title: Text(s.isThai ? 'เกี่ยวกับ' : 'About'),
      ),
      body: ListView(
        children: [
          _SectionTitle(s.isThai ? 'เกี่ยวกับ' : 'About'),
          _NavTile(
            icon: Icons.system_update_rounded,
            title: s.isThai ? 'ตรวจสอบการอัปเดต' : 'Check for Updates',
            onTap: () async {
              final info = await ref
                  .read(appUpdateProviderV161.notifier)
                  .checkForUpdate();
              if (!context.mounted) return;
              if (info != null) {
                showDialog<void>(
                  context: context,
                  builder: (_) => UpdateDialogV170(update: info),
                );
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      s.isThai
                          ? 'ใช้งานเวอร์ชันล่าสุดอยู่แล้ว (v${UpdateCheckerV170.currentVersionName})'
                          : 'Already on latest version (v${UpdateCheckerV170.currentVersionName})',
                    ),
                  ),
                );
              }
            },
          ),
          _SwitchTile(
            icon: Icons.history_rounded,
            title: s.isThai
                ? 'ตรวจสอบการอัปเดตเมื่อเริ่มแอป'
                : 'Check Updates on Startup',
            value: cfg.autoCheckUpdate,
            onChanged: (v) =>
                notifier.update((c) => c.copyWith(autoCheckUpdate: v)),
          ),
          _NavTile(
            icon: Icons.info_outline_rounded,
            title: s.isThai ? 'เวอร์ชัน' : 'Version',
            subtitle:
                '${UpdateCheckerV170.currentVersionName} (${UpdateCheckerV170.currentVersionCode})',
            onTap: null,
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// Shared Settings Tile Primitives
// =============================================================================
class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 6),
      child: Text(
        text,
        style: const TextStyle(
          color: Color(0xFF93C5FD),
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _NavTile extends StatelessWidget {
  const _NavTile({
    required this.icon,
    required this.title,
    this.subtitle,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
      leading: Icon(icon, color: VeloxColors.mutedForeground, size: 22),
      title: Text(
        title,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
      ),
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle!,
              style: const TextStyle(
                color: VeloxColors.mutedForeground,
                fontSize: 12.5,
              ),
            ),
      onTap: onTap,
    );
  }
}

class _SwitchTile extends StatelessWidget {
  const _SwitchTile({
    required this.icon,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
      secondary: Icon(icon, color: VeloxColors.mutedForeground, size: 22),
      title: Text(
        title,
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
      ),
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle!,
              style: const TextStyle(
                color: VeloxColors.mutedForeground,
                fontSize: 12,
              ),
            ),
      value: value,
      activeThumbColor: const Color(0xFF0F172A),
      activeTrackColor: const Color(0xFF93C5FD),
      onChanged: onChanged,
    );
  }
}

class _SliderTile extends StatelessWidget {
  const _SliderTile({
    required this.icon,
    required this.title,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.valueLabel,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final String valueLabel;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: VeloxColors.mutedForeground, size: 21),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              Text(
                valueLabel,
                style: const TextStyle(
                  color: Color(0xFF93C5FD),
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            divisions: divisions,
            activeColor: const Color(0xFF93C5FD),
            inactiveColor: Colors.white12,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
