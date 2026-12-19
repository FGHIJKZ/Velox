import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme_v7.dart';
import '../../core/i18n/app_strings_v1_4_4.dart';
import '../../core/providers.dart';
import '../../core/services/update_checker_v1_4_4.dart';
import '../../features/downloads/download_controller_v4.dart';
import 'glass_components_v3.dart';
import 'tactile_press_v1_4_2.dart';
import 'update_dialog_v1_4_4.dart';

class AdaptiveShellV144 extends ConsumerStatefulWidget {
  const AdaptiveShellV144({
    super.key,
    required this.navigationShell,
  });

  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<AdaptiveShellV144> createState() =>
      _AdaptiveShellV144State();
}

class _AdaptiveShellV144State extends ConsumerState<AdaptiveShellV144>
    with WidgetsBindingObserver {
  bool _startupRan = false;
  bool _updateDialogOpen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _runStartupTasks());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(
        ref.read(downloadControllerProviderV4.notifier).syncPendingProgress(),
      );
      unawaited(_checkUpdateAndPrompt(onlyIfStale: true));
    }
  }

  Future<void> _runStartupTasks() async {
    if (_startupRan) return;
    _startupRan = true;
    unawaited(
      ref.read(downloadControllerProviderV4.notifier).syncPendingProgress(),
    );
    await _checkUpdateAndPrompt(onlyIfStale: false);
  }

  Future<void> _checkUpdateAndPrompt({required bool onlyIfStale}) async {
    if (_updateDialogOpen) return;
    final notifier = ref.read(appUpdateProviderV144.notifier);
    final info = onlyIfStale
        ? await notifier.checkForUpdateIfStale()
        : await notifier.checkForUpdate();
    if (info != null && mounted && !_updateDialogOpen) {
      _updateDialogOpen = true;
      await showDialog<void>(
        context: context,
        barrierDismissible: true,
        builder: (_) => UpdateDialogV144(update: info),
      );
      _updateDialogOpen = false;
    }
  }

  void _onTap(int index) {
    widget.navigationShell.goBranch(
      index,
      initialLocation: index == widget.navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProviderV144);
    final isTv = ref.watch(isAndroidTvProvider).valueOrNull ?? false;
    final width = MediaQuery.sizeOf(context).width;
    final useRail = isTv || width >= 600;
    final currentIdx = widget.navigationShell.currentIndex;

    final destinations = [
      (label: s.navHome, icon: Icons.home_outlined, activeIcon: Icons.home_rounded),
      (
        label: s.navLibrary,
        icon: Icons.grid_view_outlined,
        activeIcon: Icons.grid_view_rounded,
      ),
      (
        label: s.navSearch,
        icon: Icons.search_outlined,
        activeIcon: Icons.search_rounded,
      ),
      (
        label: s.navRequests,
        icon: Icons.movie_filter_outlined,
        activeIcon: Icons.movie_filter_rounded,
      ),
      (
        label: s.navServers,
        icon: Icons.dns_outlined,
        activeIcon: Icons.dns_rounded,
      ),
    ];

    if (useRail) {
      final extended = width >= 1000;
      return Scaffold(
        backgroundColor: VeloxColors.background,
        body: Row(
          children: [
            FocusTraversalGroup(
              child: Container(
                width: extended ? 216 : 82,
                decoration: const BoxDecoration(
                  color: VeloxColors.surface,
                  border: Border(right: BorderSide(color: Color(0x18FFFFFF))),
                ),
                child: SafeArea(
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 20,
                        ),
                        child: Row(
                          mainAxisAlignment: extended
                              ? MainAxisAlignment.start
                              : MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                gradient: VeloxColors.accentGradient,
                                borderRadius: BorderRadius.circular(11),
                              ),
                              child: const Icon(
                                Icons.play_arrow_rounded,
                                color: Colors.white,
                                size: 24,
                              ),
                            ),
                            if (extended) ...[
                              const SizedBox(width: 12),
                              const Text(
                                'Velox',
                                style: TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.4,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      for (var i = 0; i < destinations.length; i++)
                        _RailItem(
                          extended: extended,
                          selected: i == currentIdx,
                          icon: destinations[i].icon,
                          activeIcon: destinations[i].activeIcon,
                          label: destinations[i].label,
                          onTap: () => _onTap(i),
                        ),
                      const Spacer(),
                      _RailItem(
                        extended: extended,
                        selected: false,
                        icon: Icons.favorite_outline_rounded,
                        activeIcon: Icons.favorite_rounded,
                        label: s.favoritesTitle,
                        onTap: () => context.push('/favorites'),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: _RailItem(
                          extended: extended,
                          selected: false,
                          icon: Icons.download_outlined,
                          activeIcon: Icons.download_done_rounded,
                          label: s.navDownloads,
                          onTap: () => context.push('/downloads'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              child: FocusTraversalGroup(child: widget.navigationShell),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: VeloxColors.background,
      extendBody: true,
      body: widget.navigationShell,
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
          child: GlassBox(
            borderRadius: 28,
            blur: 24,
            color: const Color(0xEB0C0E13),
            borderColor: VeloxColors.glassBorder,
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                for (var i = 0; i < destinations.length; i++)
                  Expanded(
                    child: TactilePress(
                      scaleDown: 0.90,
                      onTap: () => _onTap(i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: i == currentIdx
                              ? VeloxColors.accent.withValues(alpha: 0.22)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(22),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AnimatedScale(
                              scale: i == currentIdx ? 1.12 : 1.0,
                              duration: const Duration(milliseconds: 200),
                              curve: Curves.easeOutBack,
                              child: Icon(
                                i == currentIdx
                                    ? destinations[i].activeIcon
                                    : destinations[i].icon,
                                size: 22,
                                color: i == currentIdx
                                    ? VeloxColors.accent
                                    : VeloxColors.mutedForeground,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              destinations[i].label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: i == currentIdx
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: i == currentIdx
                                    ? VeloxColors.foreground
                                    : VeloxColors.mutedForeground,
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
        ),
      ),
    );
  }
}

class _RailItem extends StatelessWidget {
  const _RailItem({
    required this.extended,
    required this.selected,
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.onTap,
  });

  final bool extended;
  final bool selected;
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: EdgeInsets.symmetric(
            horizontal: extended ? 14 : 0,
            vertical: 12,
          ),
          decoration: BoxDecoration(
            color: selected
                ? VeloxColors.accent.withValues(alpha: 0.18)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected
                  ? VeloxColors.accent.withValues(alpha: 0.45)
                  : Colors.transparent,
            ),
          ),
          child: Row(
            mainAxisAlignment:
                extended ? MainAxisAlignment.start : MainAxisAlignment.center,
            children: [
              Icon(
                selected ? activeIcon : icon,
                color: selected
                    ? VeloxColors.accent
                    : VeloxColors.mutedForeground,
                size: 24,
              ),
              if (extended) ...[
                const SizedBox(width: 12),
                Text(
                  label,
                  style: TextStyle(
                    color: selected
                        ? VeloxColors.foreground
                        : VeloxColors.mutedForeground,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    fontSize: 14,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
