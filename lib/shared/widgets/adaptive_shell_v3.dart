import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme_v3.dart';
import '../../core/providers.dart';
import '../../core/services/update_checker_v3.dart';
import 'glass_components_v3.dart';
import 'update_dialog_v3.dart';

class AdaptiveShellV3 extends ConsumerStatefulWidget {
  const AdaptiveShellV3({
    super.key,
    required this.navigationShell,
  });

  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<AdaptiveShellV3> createState() => _AdaptiveShellV3State();
}

class _AdaptiveShellV3State extends ConsumerState<AdaptiveShellV3> {
  bool _checkedUpdate = false;

  static const _destinations = [
    (label: 'Home', icon: Icons.home_outlined, activeIcon: Icons.home_rounded),
    (
      label: 'Library',
      icon: Icons.grid_view_outlined,
      activeIcon: Icons.grid_view_rounded,
    ),
    (
      label: 'Search',
      icon: Icons.search_outlined,
      activeIcon: Icons.search_rounded,
    ),
    (
      label: 'Downloads',
      icon: Icons.download_outlined,
      activeIcon: Icons.download_done_rounded,
    ),
    (
      label: 'Servers',
      icon: Icons.dns_outlined,
      activeIcon: Icons.dns_rounded,
    ),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkUpdateOnce());
  }

  Future<void> _checkUpdateOnce() async {
    if (_checkedUpdate) return;
    _checkedUpdate = true;
    final info = await ref.read(appUpdateProviderV3.notifier).checkForUpdate();
    if (info != null && mounted) {
      await showDialog<void>(
        context: context,
        barrierDismissible: true,
        builder: (_) => UpdateDialogV3(update: info),
      );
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
    final isTv = ref.watch(isAndroidTvProvider).valueOrNull ?? false;
    final width = MediaQuery.sizeOf(context).width;
    final useRail = isTv || width >= 600;
    final currentIdx = widget.navigationShell.currentIndex;

    if (useRail) {
      final extended = width >= 1000;
      return Scaffold(
        backgroundColor: VeloxColors.background,
        body: Row(
          children: [
            FocusTraversalGroup(
              child: Container(
                width: extended ? 210 : 82,
                decoration: const BoxDecoration(
                  color: VeloxColors.surface,
                  border: Border(
                    right: BorderSide(color: Color(0x18FFFFFF)),
                  ),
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
                                boxShadow: [
                                  BoxShadow(
                                    color: VeloxColors.accent
                                        .withValues(alpha: 0.4),
                                    blurRadius: 14,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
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
                      for (var i = 0; i < _destinations.length; i++)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => _onTap(i),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              padding: EdgeInsets.symmetric(
                                horizontal: extended ? 14 : 0,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color: i == currentIdx
                                    ? VeloxColors.accent.withValues(alpha: 0.18)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: i == currentIdx
                                      ? VeloxColors.accent
                                          .withValues(alpha: 0.45)
                                      : Colors.transparent,
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: extended
                                    ? MainAxisAlignment.start
                                    : MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    i == currentIdx
                                        ? _destinations[i].activeIcon
                                        : _destinations[i].icon,
                                    color: i == currentIdx
                                        ? VeloxColors.accent
                                        : VeloxColors.mutedForeground,
                                    size: 24,
                                  ),
                                  if (extended) ...[
                                    const SizedBox(width: 12),
                                    Text(
                                      _destinations[i].label,
                                      style: TextStyle(
                                        color: i == currentIdx
                                            ? VeloxColors.foreground
                                            : VeloxColors.mutedForeground,
                                        fontWeight: i == currentIdx
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ],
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
            Expanded(
              child: FocusTraversalGroup(child: widget.navigationShell),
            ),
          ],
        ),
      );
    }

    // Mobile: Floating Frosted-Glass Pill Bar (Yamby / iOS style)
    return Scaffold(
      backgroundColor: VeloxColors.background,
      extendBody: true,
      body: widget.navigationShell,
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: GlassBox(
            borderRadius: 28,
            blur: 24,
            color: const Color(0xCC10121B),
            borderColor: const Color(0x2BFFFFFF),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                for (var i = 0; i < _destinations.length; i++)
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _onTap(i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOutCubic,
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: i == currentIdx
                              ? VeloxColors.accent.withValues(alpha: 0.2)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(22),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              i == currentIdx
                                  ? _destinations[i].activeIcon
                                  : _destinations[i].icon,
                              size: 22,
                              color: i == currentIdx
                                  ? VeloxColors.accent
                                  : VeloxColors.mutedForeground,
                            ),
                            const SizedBox(height: 3),
                            Text(
                              _destinations[i].label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10.5,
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
