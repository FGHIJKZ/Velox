import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme_v3.dart';
import '../../core/api/media_server_api_v2.dart';
import '../../core/models/media_item_v2.dart';
import '../../core/providers.dart';
import '../../shared/widgets/focusable_card.dart';
import '../../shared/widgets/glass_components_v3.dart';
import '../../shared/widgets/poster_image.dart';
import '../player/player_args.dart';

class HomeFeedDataV3 {
  const HomeFeedDataV3({
    required this.api,
    required this.resumeItems,
    required this.nextUpItems,
    required this.librarySections,
  });

  final MediaServerApi api;
  final List<MediaItem> resumeItems;
  final List<MediaItem> nextUpItems;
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

    for (final s in librarySections) {
      addAll(s.items.take(3));
    }
    addAll(resumeItems);
    return list;
  }
}

final homeFeedProviderV3 = FutureProvider<HomeFeedDataV3?>((ref) async {
  final api = await ref.watch(activeApiProvider.future);
  if (api == null) return null;

  final results = await Future.wait([
    api.getResumeItems(limit: 16),
    api.getNextUp(limit: 16),
    api.getViews(),
  ]);

  final resume = results[0];
  final nextUp = results[1];
  final views = results[2].where((v) {
    final ct = (v.collectionType ?? '').toLowerCase();
    return ct != 'music' && ct != 'books' && ct != 'playlists';
  }).toList();

  final latestLists = await Future.wait(
    views.map((v) => api.getLatestItems(v.id, limit: 18)),
  );

  final sections = <({MediaItem library, List<MediaItem> items})>[];
  for (var i = 0; i < views.length; i++) {
    if (latestLists[i].isNotEmpty) {
      sections.add((library: views[i], items: latestLists[i]));
    }
  }

  return HomeFeedDataV3(
    api: api,
    resumeItems: resume,
    nextUpItems: nextUp,
    librarySections: sections,
  );
});

class HomeScreenV3 extends ConsumerWidget {
  const HomeScreenV3({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final serversAsync = ref.watch(serversProvider);
    final feedAsync = ref.watch(homeFeedProviderV3);

    return Scaffold(
      backgroundColor: VeloxColors.background,
      body: serversAsync.when(
        loading: () => const _HomeShimmerSkeleton(),
        error: (e, _) => _OfflineFallbackV3(
          message: 'Error reading server config: $e',
          onRetry: () => ref.invalidate(serversProvider),
        ),
        data: (serversState) {
          final active = serversState.activeServer;
          if (active == null) {
            return _WelcomeEmptyState();
          }

          return feedAsync.when(
            loading: () => const _HomeShimmerSkeleton(),
            error: (err, _) => _OfflineFallbackV3(
              serverName: active.name,
              message:
                  'Cannot reach ${active.name}. Check your network or watch offline downloads.',
              onRetry: () => ref.invalidate(homeFeedProviderV3),
            ),
            data: (feed) {
              if (feed == null) {
                return _OfflineFallbackV3(
                  serverName: active.name,
                  message:
                      'Missing session token for ${active.name}. Please reconnect.',
                  onRetry: () => context.go('/servers'),
                );
              }
              return RefreshIndicator(
                color: VeloxColors.accent,
                backgroundColor: VeloxColors.surface,
                onRefresh: () async {
                  ref.invalidate(homeFeedProviderV3);
                  await ref.read(homeFeedProviderV3.future);
                },
                child: CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(
                      child: _FullBleedHeroCarousel(
                        api: feed.api,
                        items: feed.heroItems,
                        serverName: active.name,
                        serverTypeLabel: active.serverType.label,
                      ),
                    ),
                    if (feed.resumeItems.isNotEmpty)
                      SliverToBoxAdapter(
                        child: _LandscapeCarouselV3(
                          title: 'Continue Watching',
                          api: feed.api,
                          items: feed.resumeItems,
                        ),
                      ),
                    if (feed.nextUpItems.isNotEmpty)
                      SliverToBoxAdapter(
                        child: _LandscapeCarouselV3(
                          title: 'Next Up',
                          api: feed.api,
                          items: feed.nextUpItems,
                        ),
                      ),
                    for (final section in feed.librarySections)
                      SliverToBoxAdapter(
                        child: _PosterCarouselV3(
                          title: 'Latest ${section.library.name}',
                          api: feed.api,
                          items: section.items,
                        ),
                      ),
                    const SliverPadding(padding: EdgeInsets.only(bottom: 112)),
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

class _WelcomeEmptyState extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0, -0.35),
          radius: 1.1,
          colors: [Color(0xFF1D1026), VeloxColors.background],
        ),
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 74,
                height: 74,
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
                  size: 44,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 22),
              Text(
                'Welcome to Velox',
                style: Theme.of(context).textTheme.headlineLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              const Text(
                'Connect your Emby or Jellyfin server to stream in Direct Play or HLS, or watch your offline downloads.',
                style: TextStyle(
                  color: VeloxColors.mutedForeground,
                  fontSize: 14,
                  height: 1.5,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 28),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                alignment: WrapAlignment.center,
                children: [
                  FilledButton.icon(
                    autofocus: true,
                    onPressed: () => context.go('/servers'),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Add Server'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => context.go('/downloads'),
                    icon: const Icon(Icons.download_done_rounded),
                    label: const Text('Open Downloads'),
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

class _FullBleedHeroCarousel extends StatefulWidget {
  const _FullBleedHeroCarousel({
    required this.api,
    required this.items,
    required this.serverName,
    required this.serverTypeLabel,
  });

  final MediaServerApi api;
  final List<MediaItem> items;
  final String serverName;
  final String serverTypeLabel;

  @override
  State<_FullBleedHeroCarousel> createState() => _FullBleedHeroCarouselState();
}

class _FullBleedHeroCarouselState extends State<_FullBleedHeroCarousel> {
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
    final heroHeight = (screenH * 0.56).clamp(360.0, 520.0);

    if (widget.items.isEmpty) {
      return SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
          child: _FloatingTopHeader(
            serverName: widget.serverName,
            serverTypeLabel: widget.serverTypeLabel,
          ),
        ),
      );
    }

    return SizedBox(
      height: heroHeight,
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
                type:
                    item.effectiveBackdropTag != null ? 'Backdrop' : 'Primary',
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
                        stops: [0.0, 0.28, 0.68, 1.0],
                        colors: [
                          Color(0x9907080C),
                          Color(0x1807080C),
                          Color(0xB807080C),
                          VeloxColors.background,
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 20,
                    right: 20,
                    bottom: 34,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            if (item.communityRating != null)
                              RatingPill(rating: item.communityRating!),
                            if (item.productionYear != null)
                              PillTag(label: '${item.productionYear}'),
                            if (item.officialRating != null &&
                                item.officialRating!.isNotEmpty)
                              PillTag(label: item.officialRating!),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          item.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.6,
                            height: 1.15,
                            shadows: [
                              Shadow(
                                color: Colors.black87,
                                blurRadius: 12,
                                offset: Offset(0, 2),
                              ),
                            ],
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
                              color: Colors.white.withValues(alpha: 0.78),
                              fontSize: 13,
                              height: 1.4,
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            if (item.isPlayable)
                              FilledButton.icon(
                                onPressed: () => context.push(
                                  '/player',
                                  extra: PlayerArgs.online(item: item),
                                ),
                                icon: const Icon(Icons.play_arrow_rounded),
                                label: Text(
                                  item.playbackPositionTicks > 0
                                      ? 'Resume'
                                      : 'Play Now',
                                ),
                              ),
                            OutlinedButton.icon(
                              onPressed: () =>
                                  context.push('/item/${item.id}'),
                              icon: const Icon(
                                Icons.info_outline_rounded,
                                size: 18,
                              ),
                              label: const Text('Details'),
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

          // Floating Glass Top Bar
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: _FloatingTopHeader(
                  serverName: widget.serverName,
                  serverTypeLabel: widget.serverTypeLabel,
                ),
              ),
            ),
          ),

          // Carousel dot indicators
          if (widget.items.length > 1)
            Positioned(
              left: 0,
              right: 0,
              bottom: 10,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < widget.items.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: i == _page ? 20 : 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: i == _page
                            ? VeloxColors.accent
                            : Colors.white.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _FloatingTopHeader extends StatelessWidget {
  const _FloatingTopHeader({
    required this.serverName,
    required this.serverTypeLabel,
  });

  final String serverName;
  final String serverTypeLabel;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        GlassBox(
          borderRadius: 999,
          blur: 16,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 22,
                height: 22,
                decoration: const BoxDecoration(
                  gradient: VeloxColors.accentGradient,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.play_arrow_rounded,
                  color: Colors.white,
                  size: 15,
                ),
              ),
              const SizedBox(width: 8),
              const Text(
                'Velox',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
            ],
          ),
        ),
        const Spacer(),
        GestureDetector(
          onTap: () => context.go('/servers'),
          child: GlassBox(
            borderRadius: 999,
            blur: 16,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: const BoxDecoration(
                    color: Color(0xFF4ADE80),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 7),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 160),
                  child: Text(
                    '$serverName • $serverTypeLabel',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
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

class _LandscapeCarouselV3 extends StatelessWidget {
  const _LandscapeCarouselV3({
    required this.title,
    required this.api,
    required this.items,
  });

  final String title;
  final MediaServerApi api;
  final List<MediaItem> items;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeaderV3(title: title),
          SizedBox(
            height: 194,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(width: 14),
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
                return SizedBox(
                  width: 242,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FocusableCard(
                        borderRadius: 16,
                        onTap: () => context.push('/item/${item.id}'),
                        child: SizedBox(
                          width: 242,
                          height: 136,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              PosterImage(
                                imageUrl: imgUrl,
                                headers: api.authHeaders,
                              ),
                              const DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Colors.transparent,
                                      Color(0x99000000),
                                    ],
                                  ),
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
                                    color: Colors.black.withValues(alpha: 0.65),
                                  ),
                                ),
                              if (item.progressFraction > 0)
                                Positioned(
                                  left: 10,
                                  right: 10,
                                  bottom: 8,
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(999),
                                    child: LinearProgressIndicator(
                                      value: item.progressFraction,
                                      minHeight: 4,
                                      backgroundColor:
                                          Colors.white.withValues(alpha: 0.25),
                                      valueColor: const AlwaysStoppedAnimation(
                                        VeloxColors.accent,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        item.isEpisode && item.seriesName != null
                            ? item.seriesName!
                            : item.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.isEpisode ? item.name : item.displaySubtitle,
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

class _PosterCarouselV3 extends StatelessWidget {
  const _PosterCarouselV3({
    required this.title,
    required this.api,
    required this.items,
  });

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
            height: 254,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(width: 13),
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
                        child: SizedBox(
                          width: 136,
                          height: 200,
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
                        item.productionYear?.toString() ?? item.type,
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

class _HomeShimmerSkeleton extends StatelessWidget {
  const _HomeShimmerSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        const ShimmerBox(height: 390, borderRadius: 0),
        const SizedBox(height: 24),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 20),
          child: ShimmerBox(width: 160, height: 18, borderRadius: 6),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 140,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: 4,
            separatorBuilder: (_, _) => const SizedBox(width: 14),
            itemBuilder: (_, _) => const ShimmerBox(width: 240, height: 136),
          ),
        ),
        const SizedBox(height: 24),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 20),
          child: ShimmerBox(width: 140, height: 18, borderRadius: 6),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 200,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: 5,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (_, _) => const ShimmerBox(width: 136, height: 200),
          ),
        ),
      ],
    );
  }
}

class _OfflineFallbackV3 extends StatelessWidget {
  const _OfflineFallbackV3({
    this.serverName,
    required this.message,
    required this.onRetry,
  });

  final String? serverName;
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: GlassBox(
          borderRadius: 24,
          padding: const EdgeInsets.all(24),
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
                serverName == null ? 'Offline' : '$serverName Unreachable',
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
                    onPressed: () => context.go('/downloads'),
                    icon: const Icon(Icons.download_done_rounded),
                    label: const Text('Open Downloads'),
                  ),
                  OutlinedButton.icon(
                    onPressed: onRetry,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Retry'),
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
