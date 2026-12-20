import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/admin/server_admin_screen_v1_7_0.dart';
import '../features/detail/detail_screen_v1_7_0.dart';
import '../features/downloads/downloads_screen_v5.dart';
import '../features/favorites/favorites_screen_v1_4_1.dart';
import '../features/home/home_screen_v1_6_0.dart';
import '../features/library/library_screen_v1_7_0.dart';
import '../features/library/search_screen_v1_4_1.dart';
import '../features/person/person_screen_v1_6_4.dart';
import '../features/player/exo_player_screen_v1_6_6.dart';
import '../features/player/player_args.dart';
import '../features/player/video_player_screen_v1_7_0.dart';
import '../features/requests/requests_screen_v6.dart';
import '../features/servers/servers_screen_v1_7_0.dart';
import '../features/settings/settings_screen_v1_7_0.dart';
import '../shared/widgets/adaptive_shell_v1_7_0.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();

/// Yamby/iOS-grade True Dual-Layer Interactive Parallax Slide Page:
/// - Drives the actual route AnimationController during left-edge drag so BOTH
///   the incoming and underlying pages slide smoothly together at 120FPS.
/// - Wraps each layer in RepaintBoundary for zero-jank GPU texture compositing.
/// - Uses Cubic(0.22, 1.0, 0.36, 1.0) deceleration curve + subtle left-edge drop shadow.
class _InteractiveParallaxPage<T> extends Page<T> {
  const _InteractiveParallaxPage({
    required super.key,
    required this.child,
  });

  final Widget child;

  @override
  Route<T> createRoute(BuildContext context) {
    return _InteractiveParallaxRoute<T>(page: this);
  }
}

class _InteractiveParallaxRoute<T> extends PageRoute<T> {
  _InteractiveParallaxRoute({required _InteractiveParallaxPage<T> page})
      : super(settings: page);

  _InteractiveParallaxPage<T> get _page =>
      settings as _InteractiveParallaxPage<T>;

  bool _userDragging = false;

  @override
  bool get maintainState => true;

  @override
  bool get opaque => true;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 340);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 280);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    return RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          _page.child,
          // Left-edge 28px interactive drag handle driving the real route controller
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: 28,
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onHorizontalDragStart: (_) {
                if (navigator == null || !navigator!.canPop()) return;
                _userDragging = true;
              },
              onHorizontalDragUpdate: (details) {
                if (controller == null || !(navigator?.canPop() ?? false)) return;
                final width = MediaQuery.sizeOf(context).width.clamp(300.0, 2000.0);
                controller!.value =
                    (controller!.value - details.delta.dx / width).clamp(0.0, 1.0);
              },
              onHorizontalDragEnd: (details) {
                if (controller == null) return;
                _userDragging = false;
                final vel = details.primaryVelocity ?? 0;
                final shouldPop = controller!.value < 0.72 || vel > 420;
                if (shouldPop && (navigator?.canPop() ?? false)) {
                  controller!.animateBack(
                    0.0,
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                  ).whenComplete(() {
                    if (isCurrent && (navigator?.canPop() ?? false)) {
                      navigator!.pop();
                    }
                  });
                } else {
                  controller!.animateTo(
                    1.0,
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                  );
                }
              },
              onHorizontalDragCancel: () {
                _userDragging = false;
                controller?.animateTo(
                  1.0,
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutCubic,
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final inAnim = _userDragging
        ? animation
        : CurvedAnimation(
            parent: animation,
            curve: const Cubic(0.22, 1.0, 0.36, 1.0),
            reverseCurve: Curves.easeInCubic,
          );
    final outAnim = CurvedAnimation(
      parent: secondaryAnimation,
      curve: const Cubic(0.22, 1.0, 0.36, 1.0),
      reverseCurve: Curves.easeInCubic,
    );

    return SlideTransition(
      position: Tween<Offset>(
        begin: const Offset(1.0, 0.0),
        end: Offset.zero,
      ).animate(inAnim),
      child: SlideTransition(
        position: Tween<Offset>(
          begin: Offset.zero,
          end: const Offset(-0.26, 0.0),
        ).animate(outAnim),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            boxShadow: [
              BoxShadow(
                color: Color(0x88000000),
                blurRadius: 24,
                offset: Offset(-6, 0),
              ),
            ],
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              child,
              IgnorePointer(
                child: FadeTransition(
                  opacity: Tween<double>(begin: 0.0, end: 0.36).animate(outAnim),
                  child: const ColoredBox(color: Colors.black),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Page<void> _parallaxSlidePage({
  required LocalKey key,
  required Widget child,
}) {
  return _InteractiveParallaxPage<void>(key: key, child: child);
}

GoRouter createAppRouter() {
  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/home',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AdaptiveShellV170(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                builder: (_, _) => const HomeScreenV160(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/library',
                builder: (_, state) => LibraryScreenV170(
                  initialViewId: state.uri.queryParameters['viewId'],
                  initialGenre: state.uri.queryParameters['genre'],
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/search',
                builder: (_, _) => const SearchScreenV141(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/requests',
                builder: (_, _) => const RequestsScreenV6(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/servers',
                builder: (_, _) => const ServersScreenV170(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/admin',
        pageBuilder: (_, state) => _parallaxSlidePage(
          key: state.pageKey,
          child: const ServerAdminScreenV170(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/settings',
        pageBuilder: (_, state) => _parallaxSlidePage(
          key: state.pageKey,
          child: const SettingsScreenV170(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/favorites',
        pageBuilder: (_, state) => _parallaxSlidePage(
          key: state.pageKey,
          child: const FavoritesScreenV141(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/downloads',
        pageBuilder: (_, state) => _parallaxSlidePage(
          key: state.pageKey,
          child: const DownloadsScreenV5(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/item/:id',
        pageBuilder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          final extra = state.extra;
          final alts = extra is List<String> ? extra : const <String>[];
          return _parallaxSlidePage(
            key: state.pageKey,
            child: DetailScreenV170(itemId: id, alternateItemIds: alts),
          );
        },
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/person/:id',
        pageBuilder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          final name = state.extra is String ? state.extra as String : null;
          return _parallaxSlidePage(
            key: state.pageKey,
            child: PersonScreenV164(personId: id, initialName: name),
          );
        },
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/player',
        builder: (context, state) {
          final args = state.extra as PlayerArgs;
          if (args.engine == PlayerEngine.exo) {
            return ExoPlayerScreenV166(args: args);
          }
          return VideoPlayerScreenV170(args: args);
        },
      ),
    ],
  );
}
