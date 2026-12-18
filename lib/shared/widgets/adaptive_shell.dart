import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/providers.dart';
import '../../core/services/update_checker_v2.dart';
import 'update_dialog_v2.dart';

class AdaptiveShell extends ConsumerStatefulWidget {
  const AdaptiveShell({
    super.key,
    required this.navigationShell,
  });

  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<AdaptiveShell> createState() => _AdaptiveShellState();
}

class _AdaptiveShellState extends ConsumerState<AdaptiveShell> {
  bool _checkedUpdate = false;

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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkUpdateOnce());
  }

  Future<void> _checkUpdateOnce() async {
    if (_checkedUpdate) return;
    _checkedUpdate = true;
    final info = await ref.read(appUpdateProviderV2.notifier).checkForUpdate();
    if (info != null && mounted) {
      await showDialog<void>(
        context: context,
        barrierDismissible: true,
        builder: (_) => UpdateDialogV2(update: info),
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

    if (useRail) {
      return Scaffold(
        backgroundColor: KinoColors.background,
        body: Row(
          children: [
            FocusTraversalGroup(
              child: NavigationRail(
                selectedIndex: widget.navigationShell.currentIndex,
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
              child: FocusTraversalGroup(child: widget.navigationShell),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: KinoColors.background,
      body: widget.navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: widget.navigationShell.currentIndex,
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
