import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/api/media_server_api_v2.dart';
import '../../core/models/media_item_v2.dart';
import '../../core/providers.dart';
import '../../shared/widgets/focusable_card.dart';
import '../../shared/widgets/poster_image.dart';
import '../downloads/download_controller.dart';
import '../player/player_args.dart';

class DetailScreen extends ConsumerStatefulWidget {
  const DetailScreen({super.key, required this.itemId});

  final String itemId;

  @override
  ConsumerState<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends ConsumerState<DetailScreen> {
  MediaItem? _item;
  List<MediaItem> _seasons = const [];
  List<MediaItem> _episodes = const [];
  String? _selectedSeasonId;
  String? _selectedSourceId;
  bool _loading = true;
  bool _loadingEpisodes = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadDetail();
  }

  Future<void> _loadDetail() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = await ref.read(activeApiProvider.future);
      if (api == null) throw Exception('No active server');
      final item = await api.getItemDetail(widget.itemId);
      List<MediaItem> seasons = const [];
      List<MediaItem> episodes = const [];
      String? seasonId;

      if (item.isSeries) {
        seasons = await api.getSeasons(item.id);
        if (seasons.isNotEmpty) {
          seasonId = seasons.first.id;
          episodes = await api.getEpisodes(item.id, seasonId: seasonId);
        } else {
          episodes = await api.getEpisodes(item.id);
        }
      } else if (item.isEpisode && item.seriesId != null) {
        episodes = await api.getEpisodes(
          item.seriesId!,
          seasonId: item.seasonId,
        );
      }

      if (mounted) {
        setState(() {
          _item = item;
          _seasons = seasons;
          _episodes = episodes;
          _selectedSeasonId = seasonId;
          _selectedSourceId =
              item.mediaSources.isNotEmpty ? item.mediaSources.first.id : null;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  Future<void> _selectSeason(String seasonId) async {
    if (_item == null) return;
    setState(() {
      _selectedSeasonId = seasonId;
      _loadingEpisodes = true;
    });
    try {
      final api = await ref.read(activeApiProvider.future);
      if (api == null) return;
      final eps = await api.getEpisodes(_item!.id, seasonId: seasonId);
      if (mounted) {
        setState(() {
          _episodes = eps;
          _loadingEpisodes = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingEpisodes = false);
    }
  }

  MediaSource? get _activeSource {
    final sources = _item?.mediaSources ?? const <MediaSource>[];
    if (sources.isEmpty) return null;
    return sources.where((s) => s.id == _selectedSourceId).firstOrNull ??
        sources.first;
  }

  Future<void> _triggerDownload(MediaServerApi api, MediaItem target,
      {MediaSource? source}) async {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Queued "${target.name}" for offline download'),
        backgroundColor: KinoColors.elevated,
      ),
    );
    await ref.read(downloadControllerProvider.notifier).enqueueDownload(
          api: api,
          item: target,
          selectedSource: source,
        );
  }

  @override
  Widget build(BuildContext context) {
    final api = ref.watch(activeApiProvider).valueOrNull;

    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    if (_error != null || _item == null || api == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: Text(
            _error ?? 'Item unavailable',
            style: const TextStyle(color: KinoColors.destructive),
          ),
        ),
      );
    }

    final item = _item!;
    final source = _activeSource;
    final backdropUrl = api.buildImageUrl(
      item.backdropItemId,
      type: item.effectiveBackdropTag != null ? 'Backdrop' : 'Primary',
      tag: item.effectiveBackdropTag ?? item.primaryImageTag,
      maxWidth: 1280,
    );
    final posterUrl = api.buildImageUrl(
      item.id,
      type: 'Primary',
      tag: item.primaryImageTag,
      maxWidth: 400,
    );

    return Scaffold(
      backgroundColor: KinoColors.background,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 280,
            pinned: true,
            backgroundColor: KinoColors.background,
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  PosterImage(imageUrl: backdropUrl, headers: api.authHeaders),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0x55000000),
                          Color(0x88000000),
                          KinoColors.background,
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: SizedBox(
                          width: 108,
                          height: 162,
                          child: PosterImage(
                            imageUrl: posterUrl,
                            headers: api.authHeaders,
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.name,
                              style: Theme.of(context)
                                  .textTheme
                                  .headlineSmall
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 6),
                            if (item.displaySubtitle.isNotEmpty)
                              Text(
                                item.displaySubtitle,
                                style: const TextStyle(
                                  color: KinoColors.mutedForeground,
                                  fontSize: 13,
                                ),
                              ),
                            if (item.genres.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: item.genres
                                    .take(4)
                                    .map(
                                      (g) => Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: KinoColors.elevated,
                                          borderRadius:
                                              BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          g,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: KinoColors.mutedForeground,
                                          ),
                                        ),
                                      ),
                                    )
                                    .toList(),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Multi-version selector when >1 MediaSource exists
                  if (item.mediaSources.length > 1) ...[
                    const Text(
                      'Version',
                      style: TextStyle(
                        fontSize: 12,
                        color: KinoColors.mutedForeground,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: item.mediaSources.map((ms) {
                        final selected = ms.id == source?.id;
                        return ChoiceChip(
                          label: Text(
                            '${ms.resolutionLabel}${ms.sizeLabel.isNotEmpty ? ' • ${ms.sizeLabel}' : ''}',
                          ),
                          selected: selected,
                          selectedColor: KinoColors.accent,
                          onSelected: (_) =>
                              setState(() => _selectedSourceId = ms.id),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // Action buttons
                  if (item.isPlayable)
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        FilledButton.icon(
                          autofocus: true,
                          onPressed: () => context.push(
                            '/player',
                            extra: PlayerArgs.online(
                              item: item,
                              mediaSourceId: source?.id,
                              episodeQueue: _episodes,
                            ),
                          ),
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: Text(
                            item.playbackPositionTicks > 0 ? 'Resume' : 'Play',
                          ),
                        ),
                        if (item.playbackPositionTicks > 0)
                          OutlinedButton.icon(
                            onPressed: () => context.push(
                              '/player',
                              extra: PlayerArgs.online(
                                item: item,
                                mediaSourceId: source?.id,
                                startFromBeginning: true,
                                episodeQueue: _episodes,
                              ),
                            ),
                            icon: const Icon(Icons.replay_rounded, size: 18),
                            label: const Text('Start Over'),
                          ),
                        OutlinedButton.icon(
                          onPressed: () =>
                              _triggerDownload(api, item, source: source),
                          icon: const Icon(Icons.download_rounded, size: 18),
                          label: const Text('Download'),
                        ),
                      ],
                    ),

                  // Media Info strip
                  if (source != null) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: KinoColors.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white12),
                      ),
                      child: Wrap(
                        spacing: 16,
                        runSpacing: 8,
                        children: [
                          _InfoTag(
                            icon: Icons.high_quality_rounded,
                            label: source.resolutionLabel,
                          ),
                          if (source.sizeLabel.isNotEmpty)
                            _InfoTag(
                              icon: Icons.sd_storage_outlined,
                              label: source.sizeLabel,
                            ),
                          _InfoTag(
                            icon: Icons.audiotrack_rounded,
                            label: '${source.audioStreams.length} Audio',
                          ),
                          _InfoTag(
                            icon: Icons.subtitles_rounded,
                            label: '${source.subtitleStreams.length} Subtitles',
                          ),
                        ],
                      ),
                    ),
                  ],

                  if (item.overview != null && item.overview!.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    Text(
                      item.overview!,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: KinoColors.foreground.withValues(alpha: 0.9),
                          ),
                    ),
                  ],

                  // Series Seasons & Episodes
                  if (item.isSeries) ...[
                    const SizedBox(height: 24),
                    if (_seasons.isNotEmpty)
                      SizedBox(
                        height: 44,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: _seasons.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 8),
                          itemBuilder: (_, i) {
                            final s = _seasons[i];
                            return ChoiceChip(
                              label: Text(s.name),
                              selected: s.id == _selectedSeasonId,
                              selectedColor: KinoColors.accent,
                              onSelected: (_) => _selectSeason(s.id),
                            );
                          },
                        ),
                      ),
                    const SizedBox(height: 14),
                    if (_loadingEpisodes)
                      const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: CircularProgressIndicator(),
                        ),
                      )
                    else
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _episodes.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, i) {
                          final ep = _episodes[i];
                          final thumbUrl = api.buildImageUrl(
                            ep.id,
                            type: 'Primary',
                            tag: ep.primaryImageTag,
                            maxWidth: 400,
                          );
                          return FocusableCard(
                            onTap: () => context.push(
                              '/player',
                              extra: PlayerArgs.online(
                                item: ep,
                                episodeQueue: _episodes,
                              ),
                            ),
                            child: Container(
                              color: KinoColors.surface,
                              padding: const EdgeInsets.all(10),
                              child: Row(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: SizedBox(
                                      width: 128,
                                      height: 74,
                                      child: Stack(
                                        fit: StackFit.expand,
                                        children: [
                                          PosterImage(
                                            imageUrl: thumbUrl,
                                            headers: api.authHeaders,
                                          ),
                                          if (ep.progressFraction > 0)
                                            Align(
                                              alignment: Alignment.bottomCenter,
                                              child: LinearProgressIndicator(
                                                value: ep.progressFraction,
                                                minHeight: 3,
                                                backgroundColor: Colors.black54,
                                                valueColor:
                                                    const AlwaysStoppedAnimation(
                                                  KinoColors.accent,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${ep.episodeCode.isNotEmpty ? '${ep.episodeCode} • ' : ''}${ep.name}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 14,
                                          ),
                                        ),
                                        if (ep.overview != null &&
                                            ep.overview!.isNotEmpty) ...[
                                          const SizedBox(height: 4),
                                          Text(
                                            ep.overview!,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: KinoColors.mutedForeground,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Download episode',
                                    icon: const Icon(
                                      Icons.download_outlined,
                                      color: KinoColors.mutedForeground,
                                    ),
                                    onPressed: () => _triggerDownload(api, ep),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                  ],

                  // Cast
                  if (item.people.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    Text(
                      'Cast & Crew',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 104,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: item.people.take(15).length,
                        separatorBuilder: (_, _) => const SizedBox(width: 12),
                        itemBuilder: (_, i) {
                          final person = item.people[i];
                          final pUrl = person.primaryImageTag != null
                              ? api.buildImageUrl(
                                  person.id,
                                  type: 'Primary',
                                  tag: person.primaryImageTag,
                                  maxWidth: 160,
                                )
                              : null;
                          return SizedBox(
                            width: 72,
                            child: Column(
                              children: [
                                ClipOval(
                                  child: SizedBox(
                                    width: 56,
                                    height: 56,
                                    child: PosterImage(
                                      imageUrl: pUrl,
                                      headers: api.authHeaders,
                                      placeholderIcon: Icons.person_rounded,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  person.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(fontSize: 11),
                                ),
                                if (person.role != null &&
                                    person.role!.isNotEmpty)
                                  Text(
                                    person.role!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 10,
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
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoTag extends StatelessWidget {
  const _InfoTag({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: KinoColors.accent),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
        ),
      ],
    );
  }
}
