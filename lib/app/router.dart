import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/detail/detail_screen_v1_4_3.dart';
import '../features/downloads/downloads_screen_v5.dart';
import '../features/favorites/favorites_screen_v1_4_1.dart';
import '../features/home/home_screen_v1_4_5.dart';
import '../features/library/library_screen_v1_4_3.dart';
import '../features/library/search_screen_v1_4_1.dart';
import '../features/person/person_screen_v1_4_4.dart';
import '../features/player/player_args.dart';
import '../features/player/video_player_screen_v1_4_5.dart';
import '../features/requests/requests_screen_v6.dart';
import '../features/servers/servers_screen_v1_4_5.dart';
import '../shared/widgets/adaptive_shell_v1_4_5.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();

CustomTransitionPage<void> _zoomFadePage({
  required LocalKey key,
  required Widget child,
}) {
  return CustomTransitionPage<void>(
    key: key,
    child: child,
    transitionDuration: const Duration(milliseconds: 240),
    reverseTransitionDuration: const Duration(milliseconds: 200),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.93, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
}

GoRouter createAppRouter() {
  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/home',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AdaptiveShellV145(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                builder: (_, _) => const HomeScreenV145(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/library',
                builder: (_, state) => LibraryScreenV143(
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
                builder: (_, _) => const ServersScreenV145(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/favorites',
        pageBuilder: (_, state) => _zoomFadePage(
          key: state.pageKey,
          child: const FavoritesScreenV141(),
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/downloads',
        pageBuilder: (_, state) => _zoomFadePage(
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
          return _zoomFadePage(
            key: state.pageKey,
            child: DetailScreenV143(itemId: id, alternateItemIds: alts),
          );
        },
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/person/:id',
        pageBuilder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          final name = state.extra is String ? state.extra as String : null;
          return _zoomFadePage(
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
          return VideoPlayerScreenV145(args: args);
        },
      ),
    ],
  );
}
