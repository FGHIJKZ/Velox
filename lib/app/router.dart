import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/detail/detail_screen_v1_4_8.dart';
import '../features/downloads/downloads_screen_v5.dart';
import '../features/favorites/favorites_screen_v1_4_1.dart';
import '../features/home/home_screen_v1_4_8.dart';
import '../features/library/library_screen_v1_4_8.dart';
import '../features/library/search_screen_v1_4_1.dart';
import '../features/person/person_screen_v1_4_4.dart';
import '../features/player/player_args.dart';
import '../features/player/video_player_screen_v1_4_8.dart';
import '../features/requests/requests_screen_v6.dart';
import '../features/servers/servers_screen_v1_4_8.dart';
import '../shared/widgets/adaptive_shell_v1_4_8.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();

/// Interactive Horizontal Parallax Slide with finger-tracking left-edge swipe-back.
Page<void> _parallaxSlidePage({
  required LocalKey key,
  required Widget child,
}) {
  return CustomTransitionPage<void>(
    key: key,
    child: _EdgeSwipeBackWrapper(child: child),
    transitionDuration: const Duration(milliseconds: 280),
    reverseTransitionDuration: const Duration(milliseconds: 240),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final inCurve = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      final outCurve = CurvedAnimation(
        parent: secondaryAnimation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(1.0, 0.0),
          end: Offset.zero,
        ).animate(inCurve),
        child: SlideTransition(
          position: Tween<Offset>(
            begin: Offset.zero,
            end: const Offset(-0.26, 0.0),
          ).animate(outCurve),
          child: Stack(
            fit: StackFit.expand,
            children: [
              child,
              IgnorePointer(
                child: FadeTransition(
                  opacity: Tween<double>(begin: 0.0, end: 0.32).animate(outCurve),
                  child: const ColoredBox(color: Colors.black),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _EdgeSwipeBackWrapper extends StatefulWidget {
  const _EdgeSwipeBackWrapper({required this.child});

  final Widget child;

  @override
  State<_EdgeSwipeBackWrapper> createState() => _EdgeSwipeBackWrapperState();
}

class _EdgeSwipeBackWrapperState extends State<_EdgeSwipeBackWrapper> {
  double _dragDx = 0.0;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        AnimatedContainer(
          duration: _dragDx == 0
              ? const Duration(milliseconds: 200)
              : Duration.zero,
          curve: Curves.easeOutCubic,
          transform: Matrix4.translationValues(_dragDx, 0, 0),
          child: widget.child,
        ),
        Positioned(
          left: 0,
          top: 0,
          bottom: 0,
          width: 26,
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onHorizontalDragUpdate: (d) {
              if (!Navigator.of(context).canPop()) return;
              final next = (_dragDx + d.delta.dx).clamp(0.0, 600.0);
              setState(() => _dragDx = next);
            },
            onHorizontalDragEnd: (d) {
              final width = MediaQuery.sizeOf(context).width;
              final vel = d.primaryVelocity ?? 0;
              if (_dragDx > width * 0.25 || vel > 450) {
                setState(() => _dragDx = 0);
                if (Navigator.of(context).canPop()) {
                  Navigator.of(context).pop();
                }
              } else {
                setState(() => _dragDx = 0);
              }
            },
            onHorizontalDragCancel: () => setState(() => _dragDx = 0),
          ),
        ),
      ],
    );
  }
}

GoRouter createAppRouter() {
  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/home',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AdaptiveShellV148(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                builder: (_, _) => const HomeScreenV148(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/library',
                builder: (_, state) => LibraryScreenV148(
                  initialViewId: state.uri.queryParameters['viewId'],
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
                builder: (_, _) => const ServersScreenV148(),
              ),
            ],
          ),
        ],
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
            child: DetailScreenV148(itemId: id, alternateItemIds: alts),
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
            child: PersonScreenV144(personId: id, initialName: name),
          );
        },
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/player',
        builder: (context, state) {
          final args = state.extra as PlayerArgs;
          return VideoPlayerScreenV148(args: args);
        },
      ),
    ],
  );
}
