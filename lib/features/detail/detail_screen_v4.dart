import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme_v4.dart';
import '../../core/api/media_server_api_v4.dart';
import '../../core/models/media_item_v4.dart';
import '../../core/providers.dart';
import '../../shared/widgets/focusable_card.dart';
import '../../shared/widgets/glass_components_v3.dart';
import '../../shared/widgets/poster_image.dart';
import '../downloads/download_controller_v4.dart';
import '../player/player_args.dart';

class DetailScreenV4 extends ConsumerStatefulWidget {
  const DetailScreenV4({super.key, required this.itemId});

  final String itemId;

  @override
  ConsumerState<DetailScreenV4> createState() => _DetailScreenV4State();
}

class _DetailScreenV4State extends ConsumerState<DetailScreenV4> {
  MediaItem? _item;
  List<MediaItem> _seasons = const [];
  List<MediaItem> _episodes = const [];
  String? _selectedSeasonId;
  String? _selectedSourceId;
  bool _loading = true;
  bool _loadingEpisodes = false;
  bool _togglingState = false;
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

  Future<void> _togglePlayed(MediaServerApi api) async {
    if (_item == null || _togglingState) return;
    final next = !_item!.played;
    setState(() {
      _togglingState = true;
      _item = _item!.copyWith(
        played: next,
        playbackPositionTicks: next ? 0 : _item!.playbackPositionTicks,
      );
    });
    try {
      await api.setPlayed(_item!.id, next);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              next ? 'ทำเครื่องหมายว่าดูแล้ว' : 'ยกเลิกสถานะดูแล้ว',
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _item = _item!.copyWith(played: !next));
      }
    } finally {
      if (mounted) setState(() => _togglingState = false);
    }
  }

  Future<void> _toggleFavorite(MediaServerApi api) async {
    if (_item == null || _togglingState) return;
    final next = !_item!.isFavorite;
    setState(() {
      _togglingState = true;
      _item = _item!.copyWith(isFavorite: next);
    });
    try {
      await api.setFavorite(_item!.id, next);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              next ? 'เพิ่มในรายการโปรดแล้ว' : 'นำออกจากรายการโปรดแล้ว',
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _item = _item!.copyWith(isFavorite: !next));
      }
    } finally {
      if (mounted) setState(() => _togglingState = false);
    }
  }

  MediaSource? get _activeSource {
    final sources = _item?.mediaSources ?? const <MediaSource>[];
    if (sources.isEmpty) return null;
    return sources.where((s) => s.id == _selectedSourceId).firstOrNull ??
        sources.first;
  }

  Future<void> _triggerDownload(
    MediaServerApi api,
    MediaItem target, {
    MediaSource? source,
  }) async {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('เพิ่ม "${target.name}" เข้าคิวดาวน์โหลดแล้ว')),
    );
    await ref.read(downloadControllerProviderV4.notifier).enqueueDownload(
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
        backgroundColor: VeloxColors.background,
        body: Center(
          child: CircularProgressIndicator(color: VeloxColors.accent),
        ),
      );
    }
    if (_error != null || _item == null || api == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: Text(
            _error ?? 'Item unavailable',
            style: const TextStyle(color: VeloxColors.destructive),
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
      maxWidth: 420,
    );

    return Scaffold(
      backgroundColor: VeloxColors.background,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 330,
            pinned: true,
            backgroundColor: VeloxColors.background,
            leading: Padding(
              padding: const EdgeInsets.all(8),
              child: GestureDetector(
                onTap: () => Navigator.of(context).maybePop(),
                child: const GlassBox(
                  borderRadius: 999,
                  child: Icon(Icons.arrow_back_rounded, size: 22),
                ),
              ),
            ),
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
                        stops: [0.0, 0.45, 1.0],
                        colors: [
                          Color(0x6607080C),
                          Color(0x6607080C),
                          VeloxColors.background,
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
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.55),
                              blurRadius: 20,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: SizedBox(
                            width: 112,
                            height: 166,
                            child: PosterImage(
                              imageUrl: posterUrl,
                              headers: api.authHeaders,
                            ),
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
                              style: Theme.of(context).textTheme.headlineSmall,
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                if (item.communityRating != null)
                                  RatingPill(rating: item.communityRating!),
                                if (item.productionYear != null)
                                  PillTag(label: '${item.productionYear}'),
                                if (item.runtimeTicks != null &&
                                    item.runtimeTicks! > 0)
                                  PillTag(
                                    label: '${item.runtime.inMinutes} min',
                                  ),
                              ],
                            ),
                            if (item.genres.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                item.genres.take(4).join(' • '),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: VeloxColors.mutedForeground,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),

                  if (item.mediaSources.length > 1) ...[
                    const Text(
                      'VERSION',
                      style: TextStyle(
                        fontSize: 11,
                        letterSpacing: 1.0,
                        fontWeight: FontWeight.w700,
                        color: VeloxColors.mutedForeground,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: item.mediaSources.map((ms) {
                        final selected = ms.id == source?.id;
                        return GestureDetector(
                          onTap: () =>
                              setState(() => _selectedSourceId = ms.id),
                          child: PillTag(
                            label:
                                '${ms.resolutionLabel}${ms.sizeLabel.isNotEmpty ? ' • ${ms.sizeLabel}' : ''}',
                            color: selected
                                ? VeloxColors.accent
                                : VeloxColors.elevated,
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 18),
                  ],

                  // Primary Actions + Watched & Favorite toggles (#5)
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      if (item.isPlayable)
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
                            item.playbackPositionTicks > 0
                                ? 'Resume'
                                : 'Play Now',
                          ),
                        ),
                      if (item.isPlayable && item.playbackPositionTicks > 0)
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
                      if (item.isPlayable)
                        OutlinedButton.icon(
                          onPressed: () =>
                              _triggerDownload(api, item, source: source),
                          icon: const Icon(Icons.download_rounded, size: 18),
                          label: const Text('Download'),
                        ),
                      OutlinedButton.icon(
                        onPressed: () => _togglePlayed(api),
                        icon: Icon(
                          item.played
                              ? Icons.check_circle_rounded
                              : Icons.check_circle_outline_rounded,
                          size: 18,
                          color: item.played
                              ? const Color(0xFF4ADE80)
                              : VeloxColors.foreground,
                        ),
                        label: Text(item.played ? 'ดูแล้ว' : 'ทำเครื่องหมายดูแล้ว'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _toggleFavorite(api),
                        icon: Icon(
                          item.isFavorite
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          size: 18,
                          color: item.isFavorite
                              ? VeloxColors.accent
                              : VeloxColors.foreground,
                        ),
                        label: Text(item.isFavorite ? 'โปรดแล้ว' : 'รายการโปรด'),
                      ),
                    ],
                  ),

                  if (source != null) ...[
                    const SizedBox(height: 18),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        PillTag(
                          icon: Icons.high_quality_rounded,
                          label: source.resolutionLabel,
                          color: VeloxColors.surface,
                        ),
                        if (source.sizeLabel.isNotEmpty)
                          PillTag(
                            icon: Icons.sd_storage_outlined,
                            label: source.sizeLabel,
                            color: VeloxColors.surface,
                          ),
                        PillTag(
                          icon: Icons.audiotrack_rounded,
                          label: '${source.audioStreams.length} Audio',
                          color: VeloxColors.surface,
                        ),
                        PillTag(
                          icon: Icons.subtitles_rounded,
                          label: '${source.subtitleStreams.length} Subs',
                          color: VeloxColors.surface,
                        ),
                        if (item.chapters.isNotEmpty)
                          PillTag(
                            icon: Icons.bookmarks_outlined,
                            label: '${item.chapters.length} Chapters',
                            color: VeloxColors.surface,
                          ),
                      ],
                    ),
                  ],

                  if (item.overview != null && item.overview!.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    Text(
                      item.overview!,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: VeloxColors.foreground
                                .withValues(alpha: 0.88),
                          ),
                    ),
                  ],

                  if (item.isSeries) ...[
                    const SizedBox(height: 26),
                    if (_seasons.isNotEmpty)
                      SizedBox(
                        height: 40,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: _seasons.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 8),
                          itemBuilder: (_, i) {
                            final s = _seasons[i];
                            final selected = s.id == _selectedSeasonId;
                            return GestureDetector(
                              onTap: () => _selectSeason(s.id),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 9,
                                ),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? VeloxColors.accent
                                      : VeloxColors.surface,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: selected
                                        ? VeloxColors.accent
                                        : VeloxColors.glassBorder,
                                  ),
                                ),
                                child: Text(
                                  s.name,
                                  style: TextStyle(
                                    color: selected
                                        ? Colors.white
                                        : VeloxColors.mutedForeground,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    const SizedBox(height: 16),
                    if (_loadingEpisodes)
                      const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: CircularProgressIndicator(
                            color: VeloxColors.accent,
                          ),
                        ),
                      )
                    else
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _episodes.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, i) {
                          final ep = _episodes[i];
                          final thumbUrl = api.buildImageUrl(
                            ep.id,
                            type: 'Primary',
                            tag: ep.primaryImageTag,
                            maxWidth: 420,
                          );
                          return FocusableCard(
                            borderRadius: 16,
                            onTap: () => context.push(
                              '/player',
                              extra: PlayerArgs.online(
                                item: ep,
                                episodeQueue: _episodes,
                              ),
                            ),
                            child: Container(
                              decoration: BoxDecoration(
                                color: VeloxColors.surface,
                                border:
                                    Border.all(color: VeloxColors.glassBorder),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              padding: const EdgeInsets.all(10),
                              child: Row(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: SizedBox(
                                      width: 134,
                                      height: 78,
                                      child: Stack(
                                        fit: StackFit.expand,
                                        children: [
                                          PosterImage(
                                            imageUrl: thumbUrl,
                                            headers: api.authHeaders,
                                          ),
                                          Center(
                                            child: Container(
                                              width: 32,
                                              height: 32,
                                              decoration: BoxDecoration(
                                                color: Colors.black
                                                    .withValues(alpha: 0.55),
                                                shape: BoxShape.circle,
                                              ),
                                              child: const Icon(
                                                Icons.play_arrow_rounded,
                                                color: Colors.white,
                                                size: 18,
                                              ),
                                            ),
                                          ),
                                          if (ep.played)
                                            const Positioned(
                                              top: 6,
                                              right: 6,
                                              child: Icon(
                                                Icons.check_circle_rounded,
                                                color: Color(0xFF4ADE80),
                                                size: 18,
                                              ),
                                            ),
                                          if (ep.progressFraction > 0)
                                            Align(
                                              alignment: Alignment.bottomCenter,
                                              child: LinearProgressIndicator(
                                                value: ep.progressFraction,
                                                minHeight: 3.5,
                                                backgroundColor: Colors.black54,
                                                valueColor:
                                                    const AlwaysStoppedAnimation(
                                                  VeloxColors.accent,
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
                                            fontWeight: FontWeight.w700,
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
                                              color:
                                                  VeloxColors.mutedForeground,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Download episode',
                                    icon: const Icon(
                                      Icons.download_rounded,
                                      color: VeloxColors.mutedForeground,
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

                  if (item.people.isNotEmpty) ...[
                    const SizedBox(height: 26),
                    Text(
                      'Cast & Crew',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 112,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: item.people.take(15).length,
                        separatorBuilder: (_, _) => const SizedBox(width: 14),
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
                            width: 76,
                            child: Column(
                              children: [
                                Container(
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: VeloxColors.glassBorder,
                                      width: 1.5,
                                    ),
                                  ),
                                  child: ClipOval(
                                    child: SizedBox(
                                      width: 60,
                                      height: 60,
                                      child: PosterImage(
                                        imageUrl: pUrl,
                                        headers: api.authHeaders,
                                        placeholderIcon: Icons.person_rounded,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  person.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                  ),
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
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
