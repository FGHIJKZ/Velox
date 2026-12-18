import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/api/media_server_api_v2.dart';
import '../../core/models/media_item_v2.dart';
import '../../core/providers.dart';
import '../../shared/widgets/focusable_card.dart';
import '../../shared/widgets/poster_image.dart';
import '../player/player_args.dart';

class HomeFeedData {
  const HomeFeedData({
    required this.api,
    required this.resumeItems,
    required this.nextUpItems,
    required this.librarySections,
  });

  final MediaServerApi api;
  final List<MediaItem> resumeItems;
  final List<MediaItem> nextUpItems;
  final List<({MediaItem library, List<MediaItem> items})> librarySections;

  MediaItem? get heroItem {
    if (resumeItems.isNotEmpty) return resumeItems.first;
    for (final s in librarySections) {
      if (s.items.isNotEmpty) return s.items.first;
    }
    return null;
  }
}

final homeFeedProvider = FutureProvider<HomeFeedData?>((ref) async {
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

  return HomeFeedData(
    api: api,
    resumeItems: resume,
    nextUpItems: nextUp,
    librarySections: sections,
  );
});

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final serversAsync = ref.watch(serversProvider);
    final feedAsync = ref.watch(homeFeedProvider);

    return Scaffold(
      backgroundColor: KinoColors.background,
      body: serversAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => _OfflineFallback(
          message: 'Error reading server config: $e',
          onRetry: () => ref.invalidate(serversProvider),
        ),
        data: (serversState) {
          final active = serversState.activeServer;
          if (active == null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.live_tv_rounded,
                      size: 56,
                      color: KinoColors.accent,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Welcome to Velox',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Connect your Emby or Jellyfin server to start watching, or open your offline downloads.',
                      style: TextStyle(color: KinoColors.mutedForeground),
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
            );
          }

          return feedAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (err, _) => _OfflineFallback(
              serverName: active.name,
              message: 'Cannot reach ${active.name}. Check your network or watch offline downloads.',
              onRetry: () => ref.invalidate(homeFeedProvider),
            ),
            data: (feed) {
              if (feed == null) {
                return _OfflineFallback(
                  serverName: active.name,
                  message: 'Missing session token for ${active.name}. Please reconnect.',
                  onRetry: () => context.go('/servers'),
                );
              }
              return RefreshIndicator(
                color: KinoColors.accent,
                onRefresh: () async {
                  ref.invalidate(homeFeedProvider);
                  await ref.read(homeFeedProvider.future);
                },
                child: CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(
                      child: _TopServerBar(
                        serverName: active.name,
                        serverTypeLabel: active.serverType.label,
                      ),
                    ),
                    if (feed.heroItem != null)
                      SliverToBoxAdapter(
                        child: _HeroSpotlight(
                          api: feed.api,
                          item: feed.heroItem!,
                        ),
                      ),
                    if (feed.resumeItems.isNotEmpty)
                      SliverToBoxAdapter(
                        child: _MediaCarousel(
                          title: 'Continue Watching',
                          api: feed.api,
                          items: feed.resumeItems,
                          landscape: true,
                        ),
                      ),
                    if (feed.nextUpItems.isNotEmpty)
                      SliverToBoxAdapter(
                        child: _MediaCarousel(
                          title: 'Next Up',
                          api: feed.api,
                          items: feed.nextUpItems,
                          landscape: true,
                        ),
                      ),
                    for (final section in feed.librarySections)
                      SliverToBoxAdapter(
                        child: _MediaCarousel(
                          title: 'Latest ${section.library.name}',
                          api: feed.api,
                          items: section.items,
                          landscape: false,
                        ),
                      ),
                    const SliverPadding(padding: EdgeInsets.only(bottom: 32)),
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

class _TopServerBar extends StatelessWidget {
  const _TopServerBar({
    required this.serverName,
    required this.serverTypeLabel,
  });

  final String serverName;
  final String serverTypeLabel;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: Row(
          children: [
            const Icon(Icons.play_circle_filled_rounded,
                color: KinoColors.accent, size: 28),
            const SizedBox(width: 8),
            const Text(
              'Velox',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
              ),
            ),
            const Spacer(),
            ActionChip(
              backgroundColor: KinoColors.elevated,
              side: const BorderSide(color: Colors.white12),
              avatar: const Icon(Icons.dns_rounded,
                  size: 16, color: KinoColors.accent),
              label: Text(
                '$serverName ($serverTypeLabel)',
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12),
              ),
              onPressed: () => context.go('/servers'),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroSpotlight extends StatelessWidget {
  const _HeroSpotlight({required this.api, required this.item});

  final MediaServerApi api;
  final MediaItem item;

  @override
  Widget build(BuildContext context) {
    final backdropUrl = api.buildImageUrl(
      item.backdropItemId,
      type: item.effectiveBackdropTag != null ? 'Backdrop' : 'Primary',
      tag: item.effectiveBackdropTag ?? item.primaryImageTag,
      maxWidth: 1280,
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
      child: SizedBox(
        height: 260,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Stack(
            fit: StackFit.expand,
            children: [
              PosterImage(imageUrl: backdropUrl, headers: api.authHeaders),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Color(0x99000000),
                      Color(0xEE000000),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (item.displaySubtitle.isNotEmpty)
                      Text(
                        item.displaySubtitle,
                        style: const TextStyle(
                          color: KinoColors.mutedForeground,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    const SizedBox(height: 4),
                    Text(
                      item.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 10,
                      children: [
                        if (item.isPlayable)
                          FilledButton.icon(
                            onPressed: () => context.push(
                              '/player',
                              extra: PlayerArgs.online(item: item),
                            ),
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: Text(
                              item.playbackPositionTicks > 0 ? 'Resume' : 'Play',
                            ),
                          ),
                        OutlinedButton.icon(
                          onPressed: () => context.push('/item/${item.id}'),
                          icon: const Icon(Icons.info_outline_rounded, size: 18),
                          label: const Text('Details'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MediaCarousel extends StatelessWidget {
  const _MediaCarousel({
    required this.title,
    required this.api,
    required this.items,
    required this.landscape,
  });

  final String title;
  final MediaServerApi api;
  final List<MediaItem> items;
  final bool landscape;

  @override
  Widget build(BuildContext context) {
    final cardWidth = landscape ? 220.0 : 132.0;
    final imageHeight = landscape ? 124.0 : 196.0;

    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Text(
              title,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          SizedBox(
            height: imageHeight + 54,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final item = items[index];
                final imgUrl = landscape
                    ? api.buildImageUrl(
                        item.backdropItemId,
                        type: item.effectiveBackdropTag != null
                            ? 'Backdrop'
                            : 'Primary',
                        tag: item.effectiveBackdropTag ?? item.primaryImageTag,
                        maxWidth: 480,
                      )
                    : api.buildImageUrl(
                        item.id,
                        type: 'Primary',
                        tag: item.primaryImageTag,
                        maxWidth: 320,
                      );

                return SizedBox(
                  width: cardWidth,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FocusableCard(
                        onTap: () => context.push('/item/${item.id}'),
                        child: SizedBox(
                          width: cardWidth,
                          height: imageHeight,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              PosterImage(
                                imageUrl: imgUrl,
                                headers: api.authHeaders,
                              ),
                              if (item.progressFraction > 0)
                                Align(
                                  alignment: Alignment.bottomCenter,
                                  child: LinearProgressIndicator(
                                    value: item.progressFraction,
                                    minHeight: 4,
                                    backgroundColor: Colors.black54,
                                    valueColor: const AlwaysStoppedAnimation(
                                      KinoColors.accent,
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
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Text(
                        item.isEpisode
                            ? '${item.episodeCode} • ${item.name}'
                            : item.displaySubtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: KinoColors.mutedForeground,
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

class _OfflineFallback extends StatelessWidget {
  const _OfflineFallback({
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
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              size: 52,
              color: KinoColors.mutedForeground,
            ),
            const SizedBox(height: 14),
            Text(
              serverName == null ? 'Offline' : '$serverName Unreachable',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(
              message,
              style: const TextStyle(color: KinoColors.mutedForeground),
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
    );
  }
}
