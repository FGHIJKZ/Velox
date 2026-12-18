import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/detail/detail_screen_v3.dart';
import '../features/downloads/downloads_screen_v3.dart';
import '../features/home/home_screen_v3.dart';
import '../features/library/library_screen_v3.dart';
import '../features/library/search_screen_v3.dart';
import '../features/player/player_args.dart';
import '../features/player/video_player_screen_v3.dart';
import '../features/servers/servers_screen_v3.dart';
import '../shared/widgets/adaptive_shell_v3.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();

GoRouter createAppRouter() {
  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/home',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AdaptiveShellV3(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                builder: (_, _) => const HomeScreenV3(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/library',
                builder: (_, _) => const LibraryScreenV3(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/search',
                builder: (_, _) => const SearchScreenV3(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/downloads',
                builder: (_, _) => const DownloadsScreenV3(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/servers',
                builder: (_, _) => const ServersScreenV3(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/item/:id',
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          return DetailScreenV3(itemId: id);
        },
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/player',
        builder: (context, state) {
          final args = state.extra as PlayerArgs;
          return VideoPlayerScreenV3(args: args);
        },
      ),
    ],
  );
}
