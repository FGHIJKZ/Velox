import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme_v7.dart';
import '../../core/api/media_server_api_v7.dart';
import '../../core/i18n/app_strings_v7.dart';
import '../../core/models/media_item_v6.dart';
import '../../core/models/server_profile.dart';
import '../../core/providers.dart';
import '../../shared/widgets/focusable_card.dart';
import '../../shared/widgets/glass_components_v3.dart';
import '../../shared/widgets/poster_image.dart';
import '../player/player_args.dart';

enum TopRankCategory { movie, series }

enum TopRankMetric { popular, rating }

class HomeFeedDataV7 {
  const HomeFeedDataV7({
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
        if (seen.add(item.id)) list.add(item);
      }
    }

    addAll(topMoviesPopular.take(3));
    for (final s in librarySections) {
      addAll(s.items.take(3));
    }
    addAll(resumeItems);
    return list;
  }
}

final homeFeedProviderV7 = FutureProvider<HomeFeedDataV7?>((ref) async {
  final api = await ref.watch(activeApiProvider.future);
  if (api == null) return null;

  final results = await Future.wait([
    api.getResumeItems(limit: 16),
    api.getNextUp(limit: 16),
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
    views.map((v) => api.getLatestItems(v.id, limit: 18)),
  );

  final sections = <({MediaItem library, List<MediaItem> items})>[];
  for (var i = 0; i < views.length; i++) {
    if (latestLists[i].isNotEmpty) {
      sections.add((library: views[i], items: latestLists[i]));
    }
  }

  return HomeFeedDataV7(
    api: api,
    views: views,
    resumeItems: resume,
    nextUpItems: nextUp,
    topMoviesPopular: topMovies,
    librarySections: sections,
  );
});

final topRankedQueryProviderV7 = FutureProvider.family<List<MediaItem>,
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

class HomeScreenV7 extends ConsumerWidget {
  const HomeScreenV7({super.key});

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
    final s = ref.watch(appStringsProviderV7);
    final serversAsync = ref.watch(serversProvider);
    final feedAsync = ref.watch(homeFeedProviderV7);

    return Scaffold(
      backgroundColor: VeloxColors.background,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Subtle OLED corner radial glows (crgwwdc.shop Dark Mode)
          const Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment(0.85, -0.9),
                    radius: 0.95,
                    colors: [Color(0x880A1430), Colors.transparent],
                  ),
                ),
              ),
            ),
          ),
          const Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment(-0.9, -0.85),
                    radius: 0.85,
                    colors: [Color(0x66071E16), Colors.transparent],
                  ),
                ),
              ),
            ),
          ),
          serversAsync.when(
            loading: () => const _HomeShimmerSkeletonV7(),
            error: (e, _) => _OfflineFallbackV7(
              s: s,
              message: 'Error: $e',
              onRetry: () => ref.invalidate(serversProvider),
            ),
            data: (serversState) {
              final active = serversState.activeServer;
              if (active == null) {
                return _WelcomeEmptyStateV7(s: s);
              }

              return feedAsync.when(
                loading: () => const _HomeShimmerSkeletonV7(),
                error: (err, _) => _OfflineFallbackV7(
                  s: s,
                  serverName: active.name,
                  message: s.serverUnreachableHint(active.name),
                  onRetry: () => ref.invalidate(homeFeedProviderV7),
                ),
                data: (feed) {
                  if (feed == null) {
                    return _OfflineFallbackV7(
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
                      ref.invalidate(homeFeedProviderV7);
                      ref.invalidate(topRankedQueryProviderV7);
                      await ref.read(homeFeedProviderV7.future);
                    },
                    child: CustomScrollView(
                      slivers: [
                        SliverToBoxAdapter(
                          child: SafeArea(
                            bottom: false,
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                              child: _FloatingTopHeaderV7(
                                s: s,
                                serverName: active.name,
                                serverTypeLabel: active.serverType.label,
                                serverCount: serversState.servers.length,
                                onServerTap: () => _openQuickServerSwitcher(
                                  context,
                                  ref,
                                  s,
                                  serversState.servers,
                                  active,
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (feed.heroItems.isNotEmpty)
                          SliverToBoxAdapter(
                            child: _NightHeroSpotlightV7(
                              s: s,
                              api: feed.api,
                              items: feed.heroItems,
                              serverName: active.name,
                            ),
                          ),
                        if (feed.views.isNotEmpty)
                          SliverToBoxAdapter(
                            child: _QuickLibrariesStripV7(views: feed.views),
                          ),
                        SliverToBoxAdapter(
                          child: _TopRankedSectionV7(
                            s: s,
                            api: feed.api,
                            initialPopularMovies: feed.topMoviesPopular,
                          ),
                        ),
                        if (feed.resumeItems.isNotEmpty)
                          SliverToBoxAdapter(
                            child: _CoverMeltLandscapeCarouselV7(
                              s: s,
                              title: s.continueWatching,
                              api: feed.api,
                              items: feed.resumeItems,
                            ),
                          ),
                        if (feed.nextUpItems.isNotEmpty)
                          SliverToBoxAdapter(
                            child: _CoverMeltLandscapeCarouselV7(
                              s: s,
                              title: s.nextUp,
                              api: feed.api,
                              items: feed.nextUpItems,
                            ),
                          ),
                        for (final section in feed.librarySections)
                          SliverToBoxAdapter(
                            child: _PosterCarouselV7(
                              s: s,
                              title: s.latestIn(section.library.name),
                              api: feed.api,
                              items: section.items,
                              onSeeAll: () => context.go('/library'),
                            ),
                          ),
                        const SliverPadding(
                          padding: EdgeInsets.only(bottom: 122),
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }
}

class _FloatingTopHeaderV7 extends StatelessWidget {
  const _FloatingTopHeaderV7({
    required this.s,
    required this.serverName,
    required this.serverTypeLabel,
    required this.serverCount,
    required this.onServerTap,
  });

  final AppStrings s;
  final String serverName;
  final String serverTypeLabel;
  final int serverCount;
  final VoidCallback onServerTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: BoxDecoration(
            color: VeloxColors.surface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: VeloxColors.glassBorder),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  gradient: VeloxColors.accentGradient,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.play_arrow_rounded,
                  color: Colors.white,
                  size: 16,
                ),
              ),
              const SizedBox(width: 8),
              const Text(
                'Velox',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                ),
              ),
            ],
          ),
        ),
        const Spacer(),
        GestureDetector(
          onTap: () => context.push('/downloads'),
          child: Tooltip(
            message: s.navDownloads,
            child: Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: VeloxColors.surface,
                shape: BoxShape.circle,
                border: Border.all(color: VeloxColors.glassBorder),
              ),
              child: const Icon(
                Icons.download_done_rounded,
                size: 18,
                color: VeloxColors.foreground,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        GestureDetector(
          onTap: onServerTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: VeloxColors.surface,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: VeloxColors.glassBorder),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: VeloxColors.emerald,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: VeloxColors.emerald.withValues(alpha: 0.6),
                        blurRadius: 6,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 7),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 132),
                  child: Text(
                    '$serverName • $serverTypeLabel',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (serverCount > 1) ...[
                  const SizedBox(width: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: VeloxColors.accent.withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '$serverCount',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: VeloxColors.indigoGlow,
                      ),
                    ),
                  ),
                ],
                const SizedBox(width: 2),
                const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 16,
                  color: VeloxColors.mutedForeground,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Night Hero Spotlight card (`28px` radius, hairline border, high-contrast white CTA)
class _NightHeroSpotlightV7 extends StatefulWidget {
  const _NightHeroSpotlightV7({
    required this.s,
    required this.api,
    required this.items,
    required this.serverName,
  });

  final AppStrings s;
  final MediaServerApi api;
  final List<MediaItem> items;
  final String serverName;

  @override
  State<_NightHeroSpotlightV7> createState() => _NightHeroSpotlightV7State();
}

class _NightHeroSpotlightV7State extends State<_NightHeroSpotlightV7> {
  final _pageCtrl = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenH = MediaQuery.sizeOf(context).height;
    final heroHeight = (screenH * 0.48).clamp(320.0, 440.0);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: Container(
        height: heroHeight,
        decoration: BoxDecoration(
          color: VeloxColors.nightHero,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: VeloxColors.nightHeroBorder, width: 1.2),
          boxShadow: [
            BoxShadow(
              color: VeloxColors.accent.withValues(alpha: 0.16),
              blurRadius: 32,
              offset: const Offset(0, 16),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            PageView.builder(
              controller: _pageCtrl,
              itemCount: widget.items.length,
              onPageChanged: (i) => setState(() => _page = i),
              itemBuilder: (context, index) {
                final item = widget.items[index];
                final backdropUrl = widget.api.buildImageUrl(
                  item.backdropItemId,
                  type: item.effectiveBackdropTag != null
                      ? 'Backdrop'
                      : 'Primary',
                  tag: item.effectiveBackdropTag ?? item.primaryImageTag,
                  maxWidth: 1280,
                );

                return Stack(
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
                          stops: [0.0, 0.35, 0.72, 1.0],
                          colors: [
                            Color(0x550C0E1F),
                            Color(0x220C0E1F),
                            Color(0xD90C0E1F),
                            Color(0xFF0C0E1F),
                          ],
                        ),
                      ),
                    ),
                    Positioned(
                      left: 20,
                      right: 20,
                      bottom: 26,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              if (item.communityRating != null)
                                RatingPill(rating: item.communityRating!),
                              if (item.effectiveYear != null)
                                PillTag(
                                  label: '${item.effectiveYear}',
                                  color: Colors.black.withValues(alpha: 0.55),
                                ),
                              if (item.officialRating != null &&
                                  item.officialRating!.isNotEmpty)
                                PillTag(
                                  label: item.officialRating!,
                                  color: Colors.black.withValues(alpha: 0.55),
                                ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            item.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 27,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.7,
                              height: 1.12,
                            ),
                          ),
                          if (item.overview != null &&
                              item.overview!.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              item.overview!,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.76),
                                fontSize: 12.5,
                                height: 1.4,
                              ),
                            ),
                          ],
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              if (item.isPlayable)
                                FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: Colors.white,
                                    foregroundColor: const Color(0xFF0D1019),
                                    minimumSize: const Size(48, 44),
                                  ),
                                  onPressed: () => context.push(
                                    '/player',
                                    extra: PlayerArgs.online(item: item),
                                  ),
                                  icon: const Icon(Icons.play_arrow_rounded),
                                  label: Text(
                                    item.playbackPositionTicks > 0
                                        ? widget.s.resume
                                        : widget.s.playNow,
                                  ),
                                ),
                              if (item.isPlayable) const SizedBox(width: 10),
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(48, 44),
                                  backgroundColor:
                                      Colors.white.withValues(alpha: 0.10),
                                  side: BorderSide(
                                    color: Colors.white.withValues(alpha: 0.24),
                                  ),
                                ),
                                onPressed: () =>
                                    context.push('/item/${item.id}'),
                                icon: const Icon(
                                  Icons.info_outline_rounded,
                                  size: 18,
                                ),
                                label: Text(widget.s.details),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
            if (widget.items.length > 1)
              Positioned(
                left: 0,
                right: 0,
                bottom: 9,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < widget.items.length; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: i == _page ? 20 : 6,
                        height: 5,
                        decoration: BoxDecoration(
                          color: i == _page
                              ? VeloxColors.accent
                              : Colors.white.withValues(alpha: 0.30),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _QuickLibrariesStripV7 extends StatelessWidget {
  const _QuickLibrariesStripV7({required this.views});

  final List<MediaItem> views;

  IconData _iconFor(String? ct) {
    switch ((ct ?? '').toLowerCase()) {
      case 'movies':
        return Icons.movie_creation_outlined;
      case 'tvshows':
        return Icons.live_tv_rounded;
      default:
        return Icons.video_library_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: SizedBox(
        height: 40,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: views.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (context, i) {
            final v = views[i];
            return GestureDetector(
              onTap: () => context.go('/library'),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: VeloxColors.surface,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: VeloxColors.glassBorder),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(_iconFor(v.collectionType),
                        size: 15, color: VeloxColors.accent),
                    const SizedBox(width: 7),
                    Text(
                      v.name,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Top 10 Server Ranking Carousel with Metallic Rank Crests & Holographic #1 Sheen.
class _TopRankedSectionV7 extends ConsumerStatefulWidget {
  const _TopRankedSectionV7({
    required this.s,
    required this.api,
    required this.initialPopularMovies,
  });

  final AppStrings s;
  final MediaServerApi api;
  final List<MediaItem> initialPopularMovies;

  @override
  ConsumerState<_TopRankedSectionV7> createState() =>
      _TopRankedSectionV7State();
}

class _TopRankedSectionV7State extends ConsumerState<_TopRankedSectionV7> {
  TopRankCategory _cat = TopRankCategory.movie;
  TopRankMetric _metric = TopRankMetric.popular;

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final useInitial =
        _cat == TopRankCategory.movie && _metric == TopRankMetric.popular;

    final AsyncValue<List<MediaItem>> itemsAsync = useInitial
        ? AsyncData(widget.initialPopularMovies)
        : ref.watch(topRankedQueryProviderV7((cat: _cat, metric: _metric)));

    final items = itemsAsync.valueOrNull ?? const <MediaItem>[];
    if (useInitial && items.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Row(
              children: [
                ShaderMask(
                  shaderCallback: (bounds) =>
                      VeloxColors.heroTextGradient.createShader(bounds),
                  child: const Icon(
                    Icons.local_fire_department_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    s.top10Title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                // Metric toggle pill (Popular vs Top Rated)
                GestureDetector(
                  onTap: () => setState(() {
                    _metric = _metric == TopRankMetric.popular
                        ? TopRankMetric.rating
                        : TopRankMetric.popular;
                  }),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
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
                          size: 14,
                          color: VeloxColors.accent,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _metric == TopRankMetric.popular
                              ? s.rankByPopular
                              : s.rankByRating,
                          style: const TextStyle(
                            fontSize: 11.5,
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
          // Category chips: Movies / Series
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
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
            height: 274,
            child: itemsAsync.isLoading
                ? ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: 5,
                    separatorBuilder: (_, _) => const SizedBox(width: 12),
                    itemBuilder: (_, _) =>
                        const ShimmerBox(width: 142, height: 212),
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
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: items.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 12),
                        itemBuilder: (context, index) {
                          final rank = index + 1;
                          final item = items[index];
                          final imgUrl = widget.api.buildImageUrl(
                            item.id,
                            type: 'Primary',
                            tag: item.primaryImageTag,
                            maxWidth: 340,
                          );
                          return _TopRankPosterCardV7(
                            rank: rank,
                            item: item,
                            imageUrl: imgUrl,
                            headers: widget.api.authHeaders,
                            onTap: () => context.push('/item/${item.id}'),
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
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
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
            fontSize: 12,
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

class _TopRankPosterCardV7 extends StatelessWidget {
  const _TopRankPosterCardV7({
    required this.rank,
    required this.item,
    required this.imageUrl,
    required this.headers,
    required this.onTap,
  });

  final int rank;
  final MediaItem item;
  final String imageUrl;
  final Map<String, String> headers;
  final VoidCallback onTap;

  Gradient? get _crestGradient {
    if (rank == 1) return VeloxColors.goldRankGradient;
    if (rank == 2) return VeloxColors.silverRankGradient;
    if (rank == 3) return VeloxColors.bronzeRankGradient;
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final isTop3 = rank <= 3;

    return SizedBox(
      width: 144,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FocusableCard(
            borderRadius: 18,
            onTap: onTap,
            child: Container(
              width: 144,
              height: 214,
              decoration: BoxDecoration(
                color: VeloxColors.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: rank == 1
                      ? VeloxColors.amber.withValues(alpha: 0.7)
                      : VeloxColors.glassBorder,
                  width: rank == 1 ? 1.4 : 1,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  PosterImage(imageUrl: imageUrl, headers: headers),
                  // Subtle holographic diagonal sheen on #1
                  if (rank == 1)
                    IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            stops: const [0.0, 0.35, 0.5, 0.65, 1.0],
                            colors: [
                              Colors.transparent,
                              Colors.transparent,
                              Colors.white.withValues(alpha: 0.16),
                              Colors.transparent,
                              Colors.transparent,
                            ],
                          ),
                        ),
                      ),
                    ),
                  // Metallic Rank Crest (#1-#10)
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        gradient: _crestGradient,
                        color: isTop3
                            ? null
                            : VeloxColors.surface.withValues(alpha: 0.88),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: isTop3
                              ? Colors.white.withValues(alpha: 0.5)
                              : VeloxColors.glassBorder,
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x88000000),
                            blurRadius: 8,
                            offset: Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Text(
                        '#$rank',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          color: isTop3
                              ? const Color(0xFF0D1019)
                              : VeloxColors.foreground,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ),
                  ),
                  if (item.communityRating != null)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: RatingPill(rating: item.communityRating!),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            item.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(
            item.yearOrTypeLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11.5,
              color: VeloxColors.mutedForeground,
            ),
          ),
        ],
      ),
    );
  }
}

/// Cover-Melt Landscape Cards (ShaderMask alpha melt into `#0C0E13` surface)
class _CoverMeltLandscapeCarouselV7 extends StatelessWidget {
  const _CoverMeltLandscapeCarouselV7({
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
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeaderV3(title: title),
          SizedBox(
            height: 206,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final item = items[index];
                final imgUrl = api.buildImageUrl(
                  item.backdropItemId,
                  type: item.effectiveBackdropTag != null
                      ? 'Backdrop'
                      : 'Primary',
                  tag: item.effectiveBackdropTag ?? item.primaryImageTag,
                  maxWidth: 540,
                );
                final remainMins = item.runtimeTicks != null &&
                        item.runtimeTicks! > item.playbackPositionTicks
                    ? ((item.runtimeTicks! - item.playbackPositionTicks) /
                            (kTicksPerSecond * 60))
                        .ceil()
                    : 0;
                final subtitle = item.isEpisode
                    ? (item.effectiveYear != null
                        ? '${item.name} • ${item.effectiveYear}'
                        : item.name)
                    : item.yearOrTypeLabel;

                return FocusableCard(
                  borderRadius: 20,
                  onTap: () => context.push('/item/${item.id}'),
                  child: Container(
                    width: 248,
                    decoration: BoxDecoration(
                      color: VeloxColors.surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: VeloxColors.glassBorder),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 248,
                          height: 138,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              ShaderMask(
                                shaderCallback: (rect) => const LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  stops: [0.0, 0.55, 1.0],
                                  colors: [
                                    Colors.white,
                                    Colors.white,
                                    Colors.transparent,
                                  ],
                                ).createShader(rect),
                                blendMode: BlendMode.dstIn,
                                child: PosterImage(
                                  imageUrl: imgUrl,
                                  headers: api.authHeaders,
                                ),
                              ),
                              Center(
                                child: Container(
                                  width: 42,
                                  height: 42,
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.55),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color:
                                          Colors.white.withValues(alpha: 0.35),
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.play_arrow_rounded,
                                    color: Colors.white,
                                    size: 24,
                                  ),
                                ),
                              ),
                              if (item.episodeCode.isNotEmpty)
                                Positioned(
                                  top: 8,
                                  left: 8,
                                  child: PillTag(
                                    label: item.episodeCode,
                                    color: Colors.black.withValues(alpha: 0.72),
                                  ),
                                ),
                              if (remainMins > 0 && item.progressFraction > 0)
                                Positioned(
                                  top: 8,
                                  right: 8,
                                  child: PillTag(
                                    label: s.remainingMinutes(remainMins),
                                    color: Colors.black.withValues(alpha: 0.72),
                                  ),
                                ),
                              if (item.progressFraction > 0)
                                Positioned(
                                  left: 12,
                                  right: 12,
                                  bottom: 4,
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(999),
                                    child: LinearProgressIndicator(
                                      value: item.progressFraction,
                                      minHeight: 3.5,
                                      backgroundColor:
                                          Colors.white.withValues(alpha: 0.2),
                                      valueColor: const AlwaysStoppedAnimation(
                                        VeloxColors.accent,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.isEpisode && item.seriesName != null
                                    ? item.seriesName!
                                    : item.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: VeloxColors.mutedForeground,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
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

class _PosterCarouselV7 extends StatelessWidget {
  const _PosterCarouselV7({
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
      padding: const EdgeInsets.only(bottom: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeaderV3(
            title: title,
            trailing: GestureDetector(
              onTap: onSeeAll,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    s.seeAll,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: VeloxColors.mutedForeground,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 2),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 16,
                    color: VeloxColors.mutedForeground,
                  ),
                ],
              ),
            ),
          ),
          SizedBox(
            height: 262,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final item = items[index];
                final imgUrl = api.buildImageUrl(
                  item.id,
                  type: 'Primary',
                  tag: item.primaryImageTag,
                  maxWidth: 340,
                );
                return SizedBox(
                  width: 136,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FocusableCard(
                        borderRadius: 16,
                        onTap: () => context.push('/item/${item.id}'),
                        child: Container(
                          width: 136,
                          height: 202,
                          decoration: BoxDecoration(
                            color: VeloxColors.surface,
                            borderRadius: BorderRadius.circular(16),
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
                              if (item.communityRating != null)
                                Positioned(
                                  top: 7,
                                  right: 7,
                                  child:
                                      RatingPill(rating: item.communityRating!),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        item.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.yearOrTypeLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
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

class _WelcomeEmptyStateV7 extends StatelessWidget {
  const _WelcomeEmptyStateV7({required this.s});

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
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  gradient: VeloxColors.accentGradient,
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: [
                    BoxShadow(
                      color: VeloxColors.accent.withValues(alpha: 0.45),
                      blurRadius: 28,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.play_arrow_rounded,
                  size: 42,
                  color: Colors.white,
                ),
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

class _HomeShimmerSkeletonV7 extends StatelessWidget {
  const _HomeShimmerSkeletonV7();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 60, 16, 20),
      children: [
        const ShimmerBox(height: 350, borderRadius: 28),
        const SizedBox(height: 22),
        const ShimmerBox(width: 180, height: 18, borderRadius: 6),
        const SizedBox(height: 12),
        SizedBox(
          height: 210,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: 4,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (_, _) =>
                const ShimmerBox(width: 142, height: 210, borderRadius: 18),
          ),
        ),
      ],
    );
  }
}

class _OfflineFallbackV7 extends StatelessWidget {
  const _OfflineFallbackV7({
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
