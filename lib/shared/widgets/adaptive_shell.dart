import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/providers.dart';

class AdaptiveShell extends ConsumerWidget {
  const AdaptiveShell({
    super.key,
    required this.navigationShell,
  });

  final StatefulNavigationShell navigationShell;

  static const _destinations = [
    (label: 'Home', icon: Icons.home_outlined, activeIcon: Icons.home_rounded),
    (
      label: 'Library',
      icon: Icons.video_library_outlined,
      activeIcon: Icons.video_library_rounded,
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

  void _onTap(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isTv = ref.watch(isAndroidTvProvider).valueOrNull ?? false;
    final width = MediaQuery.sizeOf(context).width;
    final useRail = isTv || width >= 600;

    if (useRail) {
      return Scaffold(
        backgroundColor: KinoColors.background,
        body: Row(
          children: [
            FocusTraversalGroup(
              child: NavigationRail(
                selectedIndex: navigationShell.currentIndex,
                onDestinationSelected: _onTap,
                extended: width >= 1000,
                labelType: width >= 1000
                    ? NavigationRailLabelType.none
                    : NavigationRailLabelType.all,
                leading: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: KinoColors.accent,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.play_arrow_rounded,
                          color: Colors.white,
                          size: 24,
                        ),
                      ),
                      if (width >= 1000) ...[
                        const SizedBox(width: 10),
                        const Text(
                          'Velox',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: KinoColors.foreground,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                destinations: _destinations
                    .map(
                      (d) => NavigationRailDestination(
                        icon: Icon(d.icon),
                        selectedIcon: Icon(d.activeIcon),
                        label: Text(d.label),
                      ),
                    )
                    .toList(),
              ),
            ),
            const VerticalDivider(width: 1, color: Colors.white10),
            Expanded(
              child: FocusTraversalGroup(child: navigationShell),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: KinoColors.background,
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: _onTap,
        destinations: _destinations
            .map(
              (d) => NavigationDestination(
                icon: Icon(d.icon),
                selectedIcon: Icon(d.activeIcon),
                label: d.label,
              ),
            )
            .toList(),
      ),
    );
  }
}
