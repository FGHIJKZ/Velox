import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme_v7.dart';
import '../../core/api/media_server_api_v1_4_7.dart';
import '../../core/i18n/app_strings_v1_4_4.dart';
import '../../core/models/media_item_v1_4_6.dart';
import '../../core/models/server_profile.dart';
import '../../core/providers.dart';
import '../../shared/widgets/focusable_card.dart';
import '../../shared/widgets/glass_components_v3.dart';
import '../../shared/widgets/velox_logo_v1_4_7.dart';
import '../../shared/widgets/media_poster_card_v1_4_7.dart';
import '../../shared/widgets/poster_image.dart';
import '../../shared/widgets/tactile_press_v1_4_2.dart';

enum TopRankCategory { movie, series }

enum TopRankMetric { popular, rating }

class HomeFeedDataV143 {
  const HomeFeedDataV143({
    required this.api,
    required this.views,
    required this.resumeItems,
    required this.nextUpItems,
    required this.topMoviesPopular,
    required this.librarySections,
  });

  final MediaServerApi api;
  final List<MediaItem> views;
  final List<MediaItem> resumeItems;
  final List<MediaItem> nextUpItems;
  final List<MediaItem> topMoviesPopular;
  final List<({MediaItem library, List<MediaItem> items})> librarySections;

  List<MediaItem> get heroItems {
    final seen = <String>{};
    final list = <MediaItem>[];
    void addAll(Iterable<MediaItem> src) {
      for (final item in src) {
        if (list.length >= 6) break;
        if (seen.add(item.dedupKey)) list.add(item);
      }
    }

    addAll(topMoviesPopular.take(3));
    for (final s in librarySections) {
      addAll(s.items.take(3));
    }
    addAll(resumeItems);
    return list;
  }
  Map<String, dynamic> toCacheJson() => {
        'views': views.map((e) => e.toJson()).toList(),
        'resume': resumeItems.map((e) => e.toJson()).toList(),
        'nextUp': nextUpItems.map((e) => e.toJson()).toList(),
        'topMovies': topMoviesPopular.map((e) => e.toJson()).toList(),
        'sections': [
          for (final s in librarySections)
            {
              'library': s.library.toJson(),
              'items': s.items.map((e) => e.toJson()).toList(),
            },
        ],
      };

  static HomeFeedDataV143? fromCacheJson(MediaServerApi api, String raw) {
    try {
      final map = jsonDecode(raw);
      if (map is! Map<String, dynamic>) return null;
      List<MediaItem> parseList(dynamic v) => ((v as List?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(MediaItem.fromJson)
          .toList();

      final rawSections = (map['sections'] as List?) ?? const [];
      final sections = <({MediaItem library, List<MediaItem> items})>[];
      for (final s in rawSections.whereType<Map<String, dynamic>>()) {
        final libMap = s['library'];
        if (libMap is Map<String, dynamic>) {
          sections.add((
            library: MediaItem.fromJson(libMap),
            items: parseList(s['items']),
          ));
        }
      }
      return HomeFeedDataV143(
        api: api,
        views: parseList(map['views']),
        resumeItems: parseList(map['resume']),
        nextUpItems: parseList(map['nextUp']),
        topMoviesPopular: parseList(map['topMovies']),
        librarySections: sections,
      );
    } catch (_) {
      return null;
    }
  }
}

Future<HomeFeedDataV143> _fetchFreshHomeFeed(MediaServerApi api) async {
  final results = await Future.wait([
    api.getResumeItems(limit: 12),
    api.getNextUp(limit: 12),
    api.getViews(),
    api
        .getTopRankedItems(
          includeItemTypes: 'Movie',
          sortBy: 'PlayCount,CommunityRating',
          limit: 10,
        )
        .catchError((_) => const <MediaItem>[]),
  ]);

  final resume = results[0];
  final nextUp = results[1];
  final views = results[2].where((v) {
    final ct = (v.collectionType ?? '').toLowerCase();
    return ct != 'music' && ct != 'books' && ct != 'playlists';
  }).toList();
  final topMovies = results[3];

  final latestLists = await Future.wait(
    views.map((v) => api.getLatestItems(v.id, limit: 16)),
  );

  final sections = <({MediaItem library, List<MediaItem> items})>[];
  for (var i = 0; i < views.length; i++) {
    if (latestLists[i].isNotEmpty) {
      sections.add((library: views[i], items: latestLists[i]));
    }
  }

  return HomeFeedDataV143(
    api: api,
    views: views,
    resumeItems: resume,
    nextUpItems: nextUp,
    topMoviesPopular: topMovies,
    librarySections: sections,
  );
}

class HomeFeedControllerV143 extends AsyncNotifier<HomeFeedDataV143?> {
  @override
  Future<HomeFeedDataV143?> build() async {
    final api = await ref.watch(activeApiProvider.future);
    if (api == null) return null;

    // 1) Instant SQLite cache render (0ms perceived wait like Yamby)
    try {
      final cachedRaw =
          await ref.read(appDatabaseProvider).getHomeCache(api.server.id);
      if (cachedRaw != null && cachedRaw.isNotEmpty) {
        final cached = HomeFeedDataV143.fromCacheJson(api, cachedRaw);
        if (cached != null) {
          unawaited(_refreshSilently(api));
          return cached;
        }
      }
    } catch (_) {}

    // 2) First load (no cache yet): fetch fresh lean feed & cache it
    final fresh = await _fetchFreshHomeFeed(api);
    unawaited(_persistCache(api.server.id, fresh));
    return fresh;
  }

  Future<void> refreshNow() async {
    final api = await ref.read(activeApiProvider.future);
    if (api == null) return;
    final fresh = await _fetchFreshHomeFeed(api);
    state = AsyncData(fresh);
    unawaited(_persistCache(api.server.id, fresh));
  }

  Future<void> _refreshSilently(MediaServerApi api) async {
    try {
      final fresh = await _fetchFreshHomeFeed(api);
      state = AsyncData(fresh);
      await _persistCache(api.server.id, fresh);
    } catch (_) {}
  }

  Future<void> _persistCache(String serverId, HomeFeedDataV143 feed) async {
    try {
      await ref
          .read(appDatabaseProvider)
          .saveHomeCache(serverId, jsonEncode(feed.toCacheJson()));
    } catch (_) {}
  }
}

final homeFeedProviderV143 =
    AsyncNotifierProvider<HomeFeedControllerV143, HomeFeedDataV143?>(
  HomeFeedControllerV143.new,
);

/// True once Home has cached/fresh data (or empty-server state) so Splash can fade out cleanly.
final homeReadyProviderV143 = Provider<bool>((ref) {
  final serversAsync = ref.watch(serversProvider);
  if (serversAsync.isLoading) return false;
  if (serversAsync.hasError) return true;
  if (serversAsync.valueOrNull?.activeServer == null) return true;
  final feedAsync = ref.watch(homeFeedProviderV143);
  return feedAsync.hasValue || feedAsync.hasError;
});

final topRankedQueryProviderV143 = FutureProvider.family<List<MediaItem>,
    ({TopRankCategory cat, TopRankMetric metric})>((ref, args) async {
  final api = await ref.watch(activeApiProvider.future);
  if (api == null) return const [];
  final type = args.cat == TopRankCategory.movie ? 'Movie' : 'Series';
  final sortBy = args.metric == TopRankMetric.popular
      ? 'PlayCount,CommunityRating'
      : 'CommunityRating,PlayCount';
  return api.getTopRankedItems(
    includeItemTypes: type,
    sortBy: sortBy,
    limit: 10,
  );
});

class HomeScreenV147 extends ConsumerWidget {
  const HomeScreenV147({super.key});

  void _openQuickServerSwitcher(
    BuildContext context,
    WidgetRef ref,
    AppStrings s,
    List<ServerProfile> servers,
    ServerProfile active,
  ) {
    if (servers.length <= 1) {
      context.go('/servers');
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: VeloxColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        side: BorderSide(color: VeloxColors.glassBorder),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  s.switchServerQuick,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    context.go('/servers');
                  },
                  child: Text(s.navServers),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (final srv in servers)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () async {
                    Navigator.pop(ctx);
                    if (srv.id != active.id) {
                      await ref
                          .read(serversProvider.notifier)
                          .switchServer(srv.id);
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: srv.id == active.id
                          ? VeloxColors.accent.withValues(alpha: 0.14)
                          : VeloxColors.elevated,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: srv.id == active.id
                            ? VeloxColors.accent
                            : VeloxColors.glassBorder,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: VeloxColors.nightHero,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: VeloxColors.glassBorder),
                          ),
                          child: const Icon(
                            Icons.dns_rounded,
                            size: 18,
                            color: VeloxColors.accent,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                srv.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                              Text(
                                '${srv.serverType.label} • ${srv.username}',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: VeloxColors.mutedForeground,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (srv.id == active.id)
                          PillTag(
                            label: s.hereBadge,
                            color: VeloxColors.accent,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(appStringsProviderV144);
    final serversAsync = ref.watch(serversProvider);
    final feedAsync = ref.watch(homeFeedProviderV143);

    return Scaffold(
      backgroundColor: VeloxColors.background,
      body: serversAsync.when(
        loading: () => const _HomeShimmerSkeletonV143(),
        error: (e, _) => _OfflineFallbackV143(
          s: s,
          message: 'Error: $e',
          onRetry: () => ref.invalidate(serversProvider),
        ),
        data: (serversState) {
          final active = serversState.activeServer;
          if (active == null) {
            return _WelcomeEmptyStateV143(s: s);
          }

          return feedAsync.when(
            loading: () => const _HomeShimmerSkeletonV143(),
            error: (err, _) => _OfflineFallbackV143(
              s: s,
              serverName: active.name,
              message: s.serverUnreachableHint(active.name),
              onRetry: () => ref.invalidate(homeFeedProviderV143),
            ),
            data: (feed) {
              if (feed == null) {
                return _OfflineFallbackV143(
                  s: s,
                  serverName: active.name,
                  message: s.serverUnreachableHint(active.name),
                  onRetry: () => context.go('/servers'),
                );
              }
              return RefreshIndicator(
                color: VeloxColors.accent,
                backgroundColor: VeloxColors.surface,
                onRefresh: () async {
                  ref.invalidate(topRankedQueryProviderV143);
                  await ref.read(homeFeedProviderV143.notifier).refreshNow();
                },
                child: CustomScrollView(
                  slivers: [
                    // Pinned compact 1-row Top Bar (never overlaps Status Bar!)
                    SliverAppBar(
                      pinned: true,
                      floating: false,
                      toolbarHeight: 52,
                      backgroundColor:
                          VeloxColors.background.withValues(alpha: 0.94),
                      surfaceTintColor: Colors.transparent,
                      leading: IconButton(
                        tooltip: s.switchServerQuick,
                        icon: const Icon(
                          Icons.account_circle_outlined,
                          size: 25,
                          color: VeloxColors.foreground,
                        ),
                        onPressed: () => _openQuickServerSwitcher(
                          context,
                          ref,
                          s,
                          serversState.servers,
                          active,
                        ),
                      ),
                      centerTitle: true,
                      title: GestureDetector(
                        onTap: () => _openQuickServerSwitcher(
                          context,
                          ref,
                          s,
                          serversState.servers,
                          active,
                        ),
                        child: Text(
                          active.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ),
                      actions: [
                        IconButton(
                          tooltip: s.favoritesTitle,
                          icon: const Icon(
                            Icons.favorite_outline_rounded,
                            size: 22,
                            color: VeloxColors.foreground,
                          ),
                          onPressed: () => context.push('/favorites'),
                        ),
                        IconButton(
                          tooltip: s.navDownloads,
                          icon: const Icon(
                            Icons.download_done_rounded,
                            size: 22,
                            color: VeloxColors.foreground,
                          ),
                          onPressed: () => context.push('/downloads'),
                        ),
                      ],
                    ),
                    // Compact Peek-Next Hero Carousel (~194px height)
                    if (feed.heroItems.isNotEmpty)
                      SliverToBoxAdapter(
                        child: _CompactHeroCarouselV143(
                          api: feed.api,
                          items: feed.heroItems,
                        ),
                      ),
                    // Libraries horizontal artwork cards (16:9)
                    if (feed.views.isNotEmpty)
                      SliverToBoxAdapter(
                        child: _LibrariesArtworkStripV143(
                          s: s,
                          api: feed.api,
                          views: feed.views,
                        ),
                      ),
                    // Continue Watching compact landscape cards
                    if (feed.resumeItems.isNotEmpty)
                      SliverToBoxAdapter(
                        child: _CompactLandscapeCarouselV143(
                          s: s,
                          title: s.continueWatching,
                          api: feed.api,
                          items: feed.resumeItems,
                        ),
                      ),
                    // Next Up compact landscape cards
                    if (feed.nextUpItems.isNotEmpty)
                      SliverToBoxAdapter(
                        child: _CompactLandscapeCarouselV143(
                          s: s,
                          title: s.nextUp,
                          api: feed.api,
                          items: feed.nextUpItems,
                        ),
                      ),
                    // Top 10 Server Ranking (deduplicated)
                    SliverToBoxAdapter(
                      child: _TopRankedSectionV143(
                        s: s,
                        api: feed.api,
                        initialPopularMovies: feed.topMoviesPopular,
                      ),
                    ),
                    // Latest per Library (compact 3+ cards visible)
                    for (final section in feed.librarySections)
                      SliverToBoxAdapter(
                        child: _CompactPosterCarouselV143(
                          s: s,
                          title: section.library.name,
                          api: feed.api,
                          items: section.items,
                          onSeeAll: () => context.go(
                            '/library?viewId=${section.library.id}',
                          ),
                        ),
                      ),
                    const SliverPadding(
                      padding: EdgeInsets.only(bottom: 118),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _CompactHeroCarouselV143 extends StatefulWidget {
  const _CompactHeroCarouselV143({
    required this.api,
    required this.items,
  });

  final MediaServerApi api;
  final List<MediaItem> items;

  @override
  State<_CompactHeroCarouselV143> createState() =>
      _CompactHeroCarouselV143State();
}

class _CompactHeroCarouselV143State
    extends State<_CompactHeroCarouselV143> {
  late final PageController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = PageController(viewportFraction: 0.90);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 16),
      child: SizedBox(
        height: 194,
        child: PageView.builder(
          controller: _ctrl,
          padEnds: false,
          itemCount: widget.items.length,
          itemBuilder: (context, index) {
            final item = widget.items[index];
            final backdropUrl = widget.api.buildImageUrl(
              item.backdropItemId,
              type: item.effectiveBackdropTag != null ? 'Backdrop' : 'Primary',
              tag: item.effectiveBackdropTag ?? item.primaryImageTag,
              maxWidth: 960,
            );
            final metaParts = <String>[
              if (item.genres.isNotEmpty) item.genres.take(2).join('•'),
              if (item.effectiveYear != null) '${item.effectiveYear}',
            ];

            return Padding(
              padding: EdgeInsets.only(
                left: index == 0 ? 14 : 6,
                right: index == widget.items.length - 1 ? 14 : 6,
              ),
              child: FocusableCard(
                borderRadius: 20,
                onTap: () => context.push(
                  '/item/${item.id}',
                  extra: item.alternateItemIds,
                ),
                child: Container(
                  decoration: BoxDecoration(
                    color: VeloxColors.nightHero,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  foregroundDecoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: VeloxColors.glassBorder),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      PosterImage(
                        imageUrl: backdropUrl,
                        headers: widget.api.authHeaders,
                      ),
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            stops: [0.35, 1.0],
                            colors: [Colors.transparent, Color(0xCC000000)],
                          ),
                        ),
                      ),
                      Positioned(
                        left: 14,
                        right: 14,
                        bottom: 12,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Text(
                                item.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  shadows: [
                                    Shadow(
                                      color: Colors.black87,
                                      blurRadius: 8,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.62),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.18),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (item.communityRating != null) ...[
                                    const Icon(
                                      Icons.star_rounded,
                                      size: 13,
                                      color: VeloxColors.amber,
                                    ),
                                    const SizedBox(width: 3),
                                    Text(
                                      item.communityRating!.toStringAsFixed(1),
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: VeloxColors.amber,
                                      ),
                                    ),
                                    if (metaParts.isNotEmpty)
                                      const Text(
                                        ' | ',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          color: Colors.white54,
                                        ),
                                      ),
                                  ],
                                  if (metaParts.isNotEmpty)
                                    Text(
                                      metaParts.join(' | '),
                                      style: const TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.white,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _LibrariesArtworkStripV143 extends StatelessWidget {
  const _LibrariesArtworkStripV143({
    required this.s,
    required this.api,
    required this.views,
  });

  final AppStrings s;
  final MediaServerApi api;
  final List<MediaItem> views;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
            child: Text(
              s.navLibrary,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          SizedBox(
            height: 112,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              itemCount: views.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, i) {
                final v = views[i];
                final imgUrl = v.primaryImageTag != null
                    ? api.buildImageUrl(
                        v.id,
                        type: 'Primary',
                        tag: v.primaryImageTag,
                        maxWidth: 420,
                      )
                    : null;
                return SizedBox(
                  width: 152,
                  child: Column(
                    children: [
                      FocusableCard(
                        borderRadius: 14,
                        onTap: () => context.go('/library?viewId=${v.id}'),
                        child: Container(
                          width: 152,
                          height: 86,
                          decoration: BoxDecoration(
                            color: VeloxColors.surface,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          foregroundDecoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: VeloxColors.glassBorder),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: PosterImage(
                            imageUrl: imgUrl,
                            headers: api.authHeaders,
                            placeholderIcon: Icons.video_library_rounded,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        v.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: VeloxColors.mutedForeground,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _CompactLandscapeCarouselV143 extends StatelessWidget {
  const _CompactLandscapeCarouselV143({
    required this.s,
    required this.title,
    required this.api,
    required this.items,
  });

  final AppStrings s;
  final String title;
  final MediaServerApi api;
  final List<MediaItem> items;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
            child: Text(
              title,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          SizedBox(
            height: 156,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final item = items[index];
                final imgUrl = api.buildImageUrl(
                  item.backdropItemId,
                  type: item.effectiveBackdropTag != null
                      ? 'Backdrop'
                      : 'Primary',
                  tag: item.effectiveBackdropTag ?? item.primaryImageTag,
                  maxWidth: 480,
                );
                final remainMins = item.runtimeTicks != null &&
                        item.runtimeTicks! > item.playbackPositionTicks
                    ? ((item.runtimeTicks! - item.playbackPositionTicks) /
                            (kTicksPerSecond * 60))
                        .ceil()
                    : 0;
                final subtitle = item.isEpisode
                    ? '${item.episodeCode.isNotEmpty ? '${item.episodeCode} : ' : ''}${item.name}'
                    : item.yearOrTypeLabel;

                return SizedBox(
                  width: 196,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FocusableCard(
                        borderRadius: 14,
                        onTap: () => context.push(
                          '/item/${item.id}',
                          extra: item.alternateItemIds,
                        ),
                        child: Container(
                          width: 196,
                          height: 110,
                          decoration: BoxDecoration(
                            color: VeloxColors.surface,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          foregroundDecoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: VeloxColors.glassBorder),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              PosterImage(
                                imageUrl: imgUrl,
                                headers: api.authHeaders,
                              ),
                              if (remainMins > 0 && item.progressFraction > 0)
                                Positioned(
                                  left: 7,
                                  bottom: 8,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: VeloxColors.accentDeep
                                          .withValues(alpha: 0.90),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      s.remainingMinutes(remainMins),
                                      style: const TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              if (item.progressFraction > 0)
                                Positioned(
                                  left: 0,
                                  right: 0,
                                  bottom: 0,
                                  child: LinearProgressIndicator(
                                    value: item.progressFraction,
                                    minHeight: 3,
                                    backgroundColor:
                                        Colors.white.withValues(alpha: 0.2),
                                    valueColor: const AlwaysStoppedAnimation(
                                      VeloxColors.accent,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        item.isEpisode && item.seriesName != null
                            ? item.seriesName!
                            : item.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: VeloxColors.mutedForeground,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _TopRankedSectionV143 extends ConsumerStatefulWidget {
  const _TopRankedSectionV143({
    required this.s,
    required this.api,
    required this.initialPopularMovies,
  });

  final AppStrings s;
  final MediaServerApi api;
  final List<MediaItem> initialPopularMovies;

  @override
  ConsumerState<_TopRankedSectionV143> createState() =>
      _TopRankedSectionV143State();
}

class _TopRankedSectionV143State
    extends ConsumerState<_TopRankedSectionV143> {
  TopRankCategory _cat = TopRankCategory.movie;
  TopRankMetric _metric = TopRankMetric.popular;

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final useInitial =
        _cat == TopRankCategory.movie && _metric == TopRankMetric.popular;

    final AsyncValue<List<MediaItem>> itemsAsync = useInitial
        ? AsyncData(widget.initialPopularMovies)
        : ref.watch(topRankedQueryProviderV143((cat: _cat, metric: _metric)));

    final items = itemsAsync.valueOrNull ?? const <MediaItem>[];
    if (useInitial && items.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
            child: Row(
              children: [
                ShaderMask(
                  shaderCallback: (bounds) =>
                      VeloxColors.heroTextGradient.createShader(bounds),
                  child: const Icon(
                    Icons.local_fire_department_rounded,
                    color: Colors.white,
                    size: 19,
                  ),
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    s.top10Title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                TactilePress(
                  onTap: () => setState(() {
                    _metric = _metric == TopRankMetric.popular
                        ? TopRankMetric.rating
                        : TopRankMetric.popular;
                  }),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: VeloxColors.surface,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: VeloxColors.glassBorder),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _metric == TopRankMetric.popular
                              ? Icons.trending_up_rounded
                              : Icons.star_rounded,
                          size: 13,
                          color: VeloxColors.accent,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _metric == TopRankMetric.popular
                              ? s.rankByPopular
                              : s.rankByRating,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
            child: Row(
              children: [
                _MiniPillTab(
                  label: s.movies,
                  selected: _cat == TopRankCategory.movie,
                  onTap: () => setState(() => _cat = TopRankCategory.movie),
                ),
                const SizedBox(width: 8),
                _MiniPillTab(
                  label: s.series,
                  selected: _cat == TopRankCategory.series,
                  onTap: () => setState(() => _cat = TopRankCategory.series),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 212,
            child: itemsAsync.isLoading
                ? ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    itemCount: 5,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (_, _) => const ShimmerBox(
                      width: 114,
                      height: 166,
                      borderRadius: 13,
                    ),
                  )
                : items.isEmpty
                    ? Center(
                        child: Text(
                          s.noMatches,
                          style: const TextStyle(
                            color: VeloxColors.mutedForeground,
                          ),
                        ),
                      )
                    : ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        itemCount: items.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 10),
                        itemBuilder: (context, index) {
                          final item = items[index];
                          final imgUrl = widget.api.buildImageUrl(
                            item.id,
                            type: 'Primary',
                            tag: item.primaryImageTag,
                            maxWidth: 320,
                          );
                          return MediaPosterCardV147(
                            width: 114,
                            posterHeight: 166,
                            rank: index + 1,
                            item: item,
                            imageUrl: imgUrl,
                            headers: widget.api.authHeaders,
                            onTap: () => context.push(
                              '/item/${item.id}',
                              extra: item.alternateItemIds,
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

class _MiniPillTab extends StatelessWidget {
  const _MiniPillTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TactilePress(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: selected
              ? VeloxColors.accent.withValues(alpha: 0.22)
              : VeloxColors.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? VeloxColors.accent : VeloxColors.glassBorder,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: selected
                ? VeloxColors.foreground
                : VeloxColors.mutedForeground,
          ),
        ),
      ),
    );
  }
}

class _CompactPosterCarouselV143 extends StatelessWidget {
  const _CompactPosterCarouselV143({
    required this.s,
    required this.title,
    required this.api,
    required this.items,
    required this.onSeeAll,
  });

  final AppStrings s;
  final String title;
  final MediaServerApi api;
  final List<MediaItem> items;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                GestureDetector(
                  onTap: onSeeAll,
                  child: Text(
                    s.moreLabel,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: VeloxColors.indigoGlow,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 212,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final item = items[index];
                final imgUrl = api.buildImageUrl(
                  item.id,
                  type: 'Primary',
                  tag: item.primaryImageTag,
                  maxWidth: 320,
                );
                return MediaPosterCardV147(
                  width: 114,
                  posterHeight: 166,
                  item: item,
                  imageUrl: imgUrl,
                  headers: api.authHeaders,
                  onTap: () => context.push(
                    '/item/${item.id}',
                    extra: item.alternateItemIds,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _WelcomeEmptyStateV143 extends StatelessWidget {
  const _WelcomeEmptyStateV143({required this.s});

  final AppStrings s;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: VeloxColors.nightHero,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: VeloxColors.nightHeroBorder),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const VeloxLogoV147(
                size: 76,
                borderRadius: 22,
                showBorder: true,
              ),
              const SizedBox(height: 22),
              Text(
                s.welcomeTitle,
                style: Theme.of(context).textTheme.headlineLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              Text(
                s.welcomeSubtitle,
                style: const TextStyle(
                  color: VeloxColors.mutedForeground,
                  fontSize: 14,
                  height: 1.55,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 26),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                alignment: WrapAlignment.center,
                children: [
                  FilledButton.icon(
                    autofocus: true,
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: const Color(0xFF0D1019),
                    ),
                    onPressed: () => context.go('/servers'),
                    icon: const Icon(Icons.add_rounded),
                    label: Text(s.addServer),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => context.push('/downloads'),
                    icon: const Icon(Icons.download_done_rounded),
                    label: Text(s.openDownloads),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeShimmerSkeletonV143 extends StatelessWidget {
  const _HomeShimmerSkeletonV143();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 62, 14, 20),
      children: [
        const ShimmerBox(height: 194, borderRadius: 20),
        const SizedBox(height: 20),
        const ShimmerBox(width: 140, height: 16, borderRadius: 6),
        const SizedBox(height: 10),
        SizedBox(
          height: 86,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: 3,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (_, _) =>
                const ShimmerBox(width: 152, height: 86, borderRadius: 14),
          ),
        ),
        const SizedBox(height: 20),
        const ShimmerBox(width: 180, height: 16, borderRadius: 6),
        const SizedBox(height: 10),
        SizedBox(
          height: 166,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: 4,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (_, _) =>
                const ShimmerBox(width: 114, height: 166, borderRadius: 13),
          ),
        ),
      ],
    );
  }
}

class _OfflineFallbackV143 extends StatelessWidget {
  const _OfflineFallbackV143({
    required this.s,
    this.serverName,
    required this.message,
    required this.onRetry,
  });

  final AppStrings s;
  final String? serverName;
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: VeloxColors.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: VeloxColors.glassBorder),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.cloud_off_rounded,
                size: 52,
                color: VeloxColors.mutedForeground,
              ),
              const SizedBox(height: 14),
              Text(
                serverName == null
                    ? s.offline
                    : s.serverUnreachable(serverName!),
                style: Theme.of(context).textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                message,
                style: const TextStyle(color: VeloxColors.mutedForeground),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                alignment: WrapAlignment.center,
                children: [
                  FilledButton.icon(
                    autofocus: true,
                    onPressed: () => context.push('/downloads'),
                    icon: const Icon(Icons.download_done_rounded),
                    label: Text(s.openDownloads),
                  ),
                  OutlinedButton.icon(
                    onPressed: onRetry,
                    icon: const Icon(Icons.refresh_rounded),
                    label: Text(s.retry),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
