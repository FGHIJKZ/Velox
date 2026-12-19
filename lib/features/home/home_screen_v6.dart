import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme_v4.dart';
import '../../core/api/media_server_api_v6.dart';
import '../../core/i18n/app_strings_v6.dart';
import '../../core/models/media_item_v6.dart';
import '../../core/providers.dart';
import '../../shared/widgets/focusable_card.dart';
import '../../shared/widgets/glass_components_v3.dart';
import '../../shared/widgets/poster_image.dart';
import '../player/player_args.dart';

class HomeFeedDataV6 {
  const HomeFeedDataV6({
    required this.api,
    required this.views,
    required this.resumeItems,
    required this.nextUpItems,
    required this.librarySections,
  });

  final MediaServerApi api;
  final List<MediaItem> views;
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

final homeFeedProviderV6 = FutureProvider<HomeFeedDataV6?>((ref) async {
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

  return HomeFeedDataV6(
    api: api,
    views: views,
    resumeItems: resume,
    nextUpItems: nextUp,
    librarySections: sections,
  );
});

class HomeScreenV6 extends ConsumerWidget {
  const HomeScreenV6({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(appStringsProviderV6);
    final serversAsync = ref.watch(serversProvider);
    final feedAsync = ref.watch(homeFeedProviderV6);

    return Scaffold(
      backgroundColor: VeloxColors.background,
      body: serversAsync.when(
        loading: () => const _HomeShimmerSkeletonV6(),
        error: (e, _) => _OfflineFallbackV6(
          s: s,
          message: 'Error: $e',
          onRetry: () => ref.invalidate(serversProvider),
        ),
        data: (serversState) {
          final active = serversState.activeServer;
          if (active == null) {
            return _WelcomeEmptyStateV6(s: s);
          }

          return feedAsync.when(
            loading: () => const _HomeShimmerSkeletonV6(),
            error: (err, _) => _OfflineFallbackV6(
              s: s,
              serverName: active.name,
              message: s.serverUnreachableHint(active.name),
              onRetry: () => ref.invalidate(homeFeedProviderV6),
            ),
            data: (feed) {
              if (feed == null) {
                return _OfflineFallbackV6(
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
                  ref.invalidate(homeFeedProviderV6);
                  await ref.read(homeFeedProviderV6.future);
                },
                child: CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(
                      child: _CinemaHeroCarouselV6(
                        s: s,
                        api: feed.api,
                        items: feed.heroItems,
                        serverName: active.name,
                        serverTypeLabel: active.serverType.label,
                      ),
                    ),
                    if (feed.views.isNotEmpty)
                      SliverToBoxAdapter(
                        child: _QuickLibrariesStrip(views: feed.views),
                      ),
                    if (feed.resumeItems.isNotEmpty)
                      SliverToBoxAdapter(
                        child: _LandscapeCarouselV6(
                          s: s,
                          title: s.continueWatching,
                          api: feed.api,
                          items: feed.resumeItems,
                        ),
                      ),
                    if (feed.nextUpItems.isNotEmpty)
                      SliverToBoxAdapter(
                        child: _LandscapeCarouselV6(
                          s: s,
                          title: s.nextUp,
                          api: feed.api,
                          items: feed.nextUpItems,
                        ),
                      ),
                    for (final section in feed.librarySections)
                      SliverToBoxAdapter(
                        child: _PosterCarouselV6(
                          s: s,
                          title: s.latestIn(section.library.name),
                          api: feed.api,
                          items: section.items,
                          onSeeAll: () => context.go('/library'),
                        ),
                      ),
                    const SliverPadding(padding: EdgeInsets.only(bottom: 118)),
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

class _QuickLibrariesStrip extends StatelessWidget {
  const _QuickLibrariesStrip({required this.views});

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
      padding: const EdgeInsets.only(top: 6, bottom: 12),
      child: SizedBox(
        height: 44,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          itemCount: views.length,
          separatorBuilder: (_, _) => const SizedBox(width: 10),
          itemBuilder: (context, i) {
            final v = views[i];
            return GestureDetector(
              onTap: () => context.go('/library'),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                decoration: BoxDecoration(
                  color: VeloxColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: VeloxColors.glassBorder),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(_iconFor(v.collectionType),
                        size: 16, color: VeloxColors.accent),
                    const SizedBox(width: 7),
                    Text(
                      v.name,
                      style: const TextStyle(
                        fontSize: 13,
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

class _WelcomeEmptyStateV6 extends StatelessWidget {
  const _WelcomeEmptyStateV6({required this.s});

  final AppStrings s;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0, -0.35),
          radius: 1.1,
          colors: [Color(0xFF20102D), VeloxColors.background],
        ),
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 78,
                height: 78,
                decoration: BoxDecoration(
                  gradient: VeloxColors.accentGradient,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: VeloxColors.accent.withValues(alpha: 0.45),
                      blurRadius: 30,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.play_arrow_rounded,
                  size: 46,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 24),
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

class _CinemaHeroCarouselV6 extends StatefulWidget {
  const _CinemaHeroCarouselV6({
    required this.s,
    required this.api,
    required this.items,
    required this.serverName,
    required this.serverTypeLabel,
  });

  final AppStrings s;
  final MediaServerApi api;
  final List<MediaItem> items;
  final String serverName;
  final String serverTypeLabel;

  @override
  State<_CinemaHeroCarouselV6> createState() => _CinemaHeroCarouselV6State();
}

class _CinemaHeroCarouselV6State extends State<_CinemaHeroCarouselV6> {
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
    final heroHeight = (screenH * 0.60).clamp(390.0, 560.0);

    if (widget.items.isEmpty) {
      return SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
          child: _FloatingTopHeaderV6(
            s: widget.s,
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
                        stops: [0.0, 0.25, 0.64, 1.0],
                        colors: [
                          Color(0xA607080C),
                          Color(0x1407080C),
                          Color(0xCC07080C),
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
                            if (item.effectiveYear != null)
                              PillTag(label: '${item.effectiveYear}'),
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
                            fontSize: 31,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.8,
                            height: 1.12,
                            shadows: [
                              Shadow(
                                color: Colors.black87,
                                blurRadius: 14,
                                offset: Offset(0, 3),
                              ),
                            ],
                          ),
                        ),
                        if (item.overview != null &&
                            item.overview!.isNotEmpty) ...[
                          const SizedBox(height: 7),
                          Text(
                            item.overview!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.78),
                              fontSize: 13,
                              height: 1.45,
                            ),
                          ),
                        ],
                        const SizedBox(height: 18),
                        Row(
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
                                      ? widget.s.resume
                                      : widget.s.playNow,
                                ),
                              ),
                            if (item.isPlayable) const SizedBox(width: 10),
                            OutlinedButton.icon(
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
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: _FloatingTopHeaderV6(
                  s: widget.s,
                  serverName: widget.serverName,
                  serverTypeLabel: widget.serverTypeLabel,
                ),
              ),
            ),
          ),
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
                      width: i == _page ? 22 : 6,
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

class _FloatingTopHeaderV6 extends StatelessWidget {
  const _FloatingTopHeaderV6({
    required this.s,
    required this.serverName,
    required this.serverTypeLabel,
  });

  final AppStrings s;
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
          onTap: () => context.push('/downloads'),
          child: Tooltip(
            message: s.navDownloads,
            child: const GlassBox(
              borderRadius: 999,
              blur: 16,
              padding: EdgeInsets.all(8),
              child: Icon(
                Icons.download_done_rounded,
                size: 18,
                color: VeloxColors.foreground,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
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
                  constraints: const BoxConstraints(maxWidth: 140),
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

class _LandscapeCarouselV6 extends StatelessWidget {
  const _LandscapeCarouselV6({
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
      padding: const EdgeInsets.only(top: 10, bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeaderV3(title: title),
          SizedBox(
            height: 204,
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

                return SizedBox(
                  width: 248,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FocusableCard(
                        borderRadius: 16,
                        onTap: () => context.push('/item/${item.id}'),
                        child: SizedBox(
                          width: 248,
                          height: 140,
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
                                      Color(0xAA000000),
                                    ],
                                  ),
                                ),
                              ),
                              Center(
                                child: Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.52),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color:
                                          Colors.white.withValues(alpha: 0.35),
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.play_arrow_rounded,
                                    color: Colors.white,
                                    size: 26,
                                  ),
                                ),
                              ),
                              if (item.episodeCode.isNotEmpty)
                                Positioned(
                                  top: 8,
                                  left: 8,
                                  child: PillTag(
                                    label: item.episodeCode,
                                    color: Colors.black.withValues(alpha: 0.68),
                                  ),
                                ),
                              if (remainMins > 0 && item.progressFraction > 0)
                                Positioned(
                                  top: 8,
                                  right: 8,
                                  child: PillTag(
                                    label: s.remainingMinutes(remainMins),
                                    color: Colors.black.withValues(alpha: 0.68),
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
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _PosterCarouselV6 extends StatelessWidget {
  const _PosterCarouselV6({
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
                          height: 202,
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

class _HomeShimmerSkeletonV6 extends StatelessWidget {
  const _HomeShimmerSkeletonV6();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        const ShimmerBox(height: 410, borderRadius: 0),
        const SizedBox(height: 22),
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
            itemBuilder: (_, _) => const ShimmerBox(width: 244, height: 140),
          ),
        ),
      ],
    );
  }
}

class _OfflineFallbackV6 extends StatelessWidget {
  const _OfflineFallbackV6({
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
