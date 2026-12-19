import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme_v7.dart';
import '../../core/api/media_server_api_v7.dart';
import '../../core/i18n/app_strings_v7.dart';
import '../../core/models/media_item_v6.dart';
import '../../core/providers.dart';
import '../../core/services/overview_translator_v6.dart';
import '../../shared/widgets/focusable_card.dart';
import '../../shared/widgets/glass_components_v3.dart';
import '../../shared/widgets/poster_image.dart';
import '../downloads/download_controller_v4.dart';
import '../player/player_args.dart';

class DetailScreenV6 extends ConsumerStatefulWidget {
  const DetailScreenV6({super.key, required this.itemId});

  final String itemId;

  @override
  ConsumerState<DetailScreenV6> createState() => _DetailScreenV6State();
}

class _DetailScreenV6State extends ConsumerState<DetailScreenV6> {
  MediaItem? _item;
  List<MediaItem> _seasons = const [];
  List<MediaItem> _episodes = const [];
  String? _selectedSeasonId;
  String? _selectedSourceId;
  bool _loading = true;
  bool _loadingEpisodes = false;
  bool _togglingState = false;
  bool _expandOverview = false;
  String? _error;

  String? _translatedOverview;
  bool _translating = false;
  bool _showOriginal = false;

  @override
  void initState() {
    super.initState();
    _loadDetail();
  }

  Future<void> _loadDetail() async {
    setState(() {
      _loading = true;
      _error = null;
      _translatedOverview = null;
      _showOriginal = false;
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
        _maybeAutoTranslateOverview(item);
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

  Future<void> _maybeAutoTranslateOverview(MediaItem item) async {
    final overview = item.overview;
    if (overview == null || overview.trim().isEmpty) return;
    final autoEnabled = ref.read(autoTranslateOverviewProviderV7);
    if (!autoEnabled) return;
    final targetLang = ref.read(appStringsProviderV7).targetLangCode;
    if (!OverviewTranslatorV6.needsTranslation(overview,
        targetLang: targetLang)) {
      return;
    }
    await _translateOverviewNow(overview, targetLang);
  }

  Future<void> _translateOverviewNow(String overview, String targetLang) async {
    if (_translating) return;
    setState(() => _translating = true);
    final translated = await ref
        .read(overviewTranslatorProviderV6)
        .translate(overview, targetLang: targetLang);
    if (!mounted) return;
    setState(() {
      _translating = false;
      if (translated != null && translated.isNotEmpty) {
        _translatedOverview = translated;
        _showOriginal = false;
      }
    });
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

  Future<void> _togglePlayed(MediaServerApi api, AppStrings s) async {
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
            content: Text(next ? s.markedWatchedMsg : s.unmarkedWatchedMsg),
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

  Future<void> _toggleFavorite(MediaServerApi api, AppStrings s) async {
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
            content: Text(next ? s.addedFavoriteMsg : s.removedFavoriteMsg),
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
    MediaItem target,
    AppStrings s, {
    MediaSource? source,
  }) async {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(s.queuedDownload(target.name))),
    );
    await ref.read(downloadControllerProviderV4.notifier).enqueueDownload(
          api: api,
          item: target,
          selectedSource: source,
        );
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProviderV7);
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

    final rawOverview = item.overview?.trim() ?? '';
    final canTranslate = OverviewTranslatorV6.needsTranslation(
      rawOverview,
      targetLang: s.targetLangCode,
    );
    final showingTranslated =
        !_showOriginal && _translatedOverview != null && _translatedOverview!.isNotEmpty;
    final displayOverview = showingTranslated ? _translatedOverview! : rawOverview;

    return Scaffold(
      backgroundColor: VeloxColors.background,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 350,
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
                        stops: [0.0, 0.42, 1.0],
                        colors: [
                          Color(0x7707080C),
                          Color(0x5507080C),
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
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 36),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.65),
                              blurRadius: 24,
                              offset: const Offset(0, 12),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(18),
                          child: SizedBox(
                            width: 116,
                            height: 172,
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
                              style: Theme.of(context)
                                  .textTheme
                                  .headlineSmall
                                  ?.copyWith(fontSize: 23),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                if (item.communityRating != null)
                                  RatingPill(rating: item.communityRating!),
                                if (item.effectiveYear != null)
                                  PillTag(label: '${item.effectiveYear}'),
                                if (item.runtimeTicks != null &&
                                    item.runtimeTicks! > 0)
                                  PillTag(
                                    label:
                                        '${item.runtime.inMinutes} ${s.minUnit}',
                                  ),
                              ],
                            ),
                            if (item.genres.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                item.genres.take(4).join(' โ€ข '),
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
                    Text(
                      s.versionLabel,
                      style: const TextStyle(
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
                                '${ms.resolutionLabel}${ms.sizeLabel.isNotEmpty ? ' โ€ข ${ms.sizeLabel}' : ''}',
                            color: selected
                                ? VeloxColors.accent
                                : VeloxColors.elevated,
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 18),
                  ],

                  if (item.isPlayable) ...[
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: FilledButton.icon(
                        autofocus: true,
                        onPressed: () => context.push(
                          '/player',
                          extra: PlayerArgs.online(
                            item: item,
                            mediaSourceId: source?.id,
                            episodeQueue: _episodes,
                          ),
                        ),
                        icon: const Icon(Icons.play_arrow_rounded, size: 24),
                        label: Text(
                          item.playbackPositionTicks > 0
                              ? s.resume
                              : s.playNow,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      if (item.isPlayable && item.playbackPositionTicks > 0)
                        _CircleGlassAction(
                          icon: Icons.replay_rounded,
                          label: s.startOver,
                          onTap: () => context.push(
                            '/player',
                            extra: PlayerArgs.online(
                              item: item,
                              mediaSourceId: source?.id,
                              startFromBeginning: true,
                              episodeQueue: _episodes,
                            ),
                          ),
                        ),
                      if (item.isPlayable)
                        _CircleGlassAction(
                          icon: Icons.download_rounded,
                          label: s.download,
                          onTap: () =>
                              _triggerDownload(api, item, s, source: source),
                        ),
                      _CircleGlassAction(
                        icon: item.played
                            ? Icons.check_circle_rounded
                            : Icons.check_circle_outline_rounded,
                        label: item.played ? s.watched : s.markWatched,
                        iconColor: item.played
                            ? const Color(0xFF4ADE80)
                            : VeloxColors.foreground,
                        onTap: () => _togglePlayed(api, s),
                      ),
                      _CircleGlassAction(
                        icon: item.isFavorite
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        label: s.favorite,
                        iconColor: item.isFavorite
                            ? VeloxColors.accent
                            : VeloxColors.foreground,
                        onTap: () => _toggleFavorite(api, s),
                      ),
                    ],
                  ),

                  if (source != null) ...[
                    const SizedBox(height: 18),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: VeloxColors.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: VeloxColors.glassBorder),
                      ),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          PillTag(
                            icon: Icons.high_quality_rounded,
                            label: source.resolutionLabel,
                            color: VeloxColors.elevated,
                          ),
                          if (source.sizeLabel.isNotEmpty)
                            PillTag(
                              icon: Icons.sd_storage_outlined,
                              label: source.sizeLabel,
                              color: VeloxColors.elevated,
                            ),
                          PillTag(
                            icon: Icons.audiotrack_rounded,
                            label: '${source.audioStreams.length} ${s.audio}',
                            color: VeloxColors.elevated,
                          ),
                          PillTag(
                            icon: Icons.subtitles_rounded,
                            label:
                                '${source.subtitleStreams.length} ${s.subtitles}',
                            color: VeloxColors.elevated,
                          ),
                          if (item.chapters.isNotEmpty)
                            PillTag(
                              icon: Icons.bookmarks_outlined,
                              label: '${item.chapters.length} ${s.chapters}',
                              color: VeloxColors.elevated,
                            ),
                        ],
                      ),
                    ),
                  ],

                  if (rawOverview.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    GestureDetector(
                      onTap: () =>
                          setState(() => _expandOverview = !_expandOverview),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            displayOverview,
                            maxLines: _expandOverview ? null : 4,
                            overflow: _expandOverview
                                ? TextOverflow.visible
                                : TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(
                                  color: VeloxColors.foreground
                                      .withValues(alpha: 0.90),
                                ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Text(
                                _expandOverview ? s.showLess : s.readMore,
                                style: const TextStyle(
                                  color: VeloxColors.accent,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const Spacer(),
                              if (_translating)
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const SizedBox(
                                      width: 12,
                                      height: 12,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 1.8,
                                        color: VeloxColors.accent,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      s.translatingOverview,
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: VeloxColors.mutedForeground,
                                      ),
                                    ),
                                  ],
                                )
                              else if (canTranslate)
                                GestureDetector(
                                  onTap: () {
                                    if (_translatedOverview != null) {
                                      setState(
                                        () => _showOriginal = !_showOriginal,
                                      );
                                    } else {
                                      _translateOverviewNow(
                                        rawOverview,
                                        s.targetLangCode,
                                      );
                                    }
                                  },
                                  child: PillTag(
                                    icon: Icons.translate_rounded,
                                    label: showingTranslated
                                        ? s.showOriginal
                                        : s.showTranslated,
                                    color: VeloxColors.surface,
                                    textColor: VeloxColors.mutedForeground,
                                  ),
                                ),
                            ],
                          ),
                        ],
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
                            final season = _seasons[i];
                            final selected = season.id == _selectedSeasonId;
                            return GestureDetector(
                              onTap: () => _selectSeason(season.id),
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
                                  season.name,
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
                                      width: 136,
                                      height: 80,
                                      child: Stack(
                                        fit: StackFit.expand,
                                        children: [
                                          PosterImage(
                                            imageUrl: thumbUrl,
                                            headers: api.authHeaders,
                                          ),
                                          Center(
                                            child: Container(
                                              width: 34,
                                              height: 34,
                                              decoration: BoxDecoration(
                                                color: Colors.black
                                                    .withValues(alpha: 0.55),
                                                shape: BoxShape.circle,
                                              ),
                                              child: const Icon(
                                                Icons.play_arrow_rounded,
                                                color: Colors.white,
                                                size: 19,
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
                                          '${ep.episodeCode.isNotEmpty ? '${ep.episodeCode} โ€ข ' : ''}${ep.name}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 14,
                                          ),
                                        ),
                                        if (ep.runtimeTicks != null &&
                                            ep.runtimeTicks! > 0)
                                          Padding(
                                            padding:
                                                const EdgeInsets.only(top: 2),
                                            child: Text(
                                              '${ep.runtime.inMinutes} ${s.minUnit}',
                                              style: const TextStyle(
                                                fontSize: 11,
                                                color:
                                                    VeloxColors.mutedForeground,
                                              ),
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
                                    tooltip: s.download,
                                    icon: const Icon(
                                      Icons.download_rounded,
                                      color: VeloxColors.mutedForeground,
                                    ),
                                    onPressed: () =>
                                        _triggerDownload(api, ep, s),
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
                      s.castAndCrew,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 114,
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
                            width: 78,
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
                                      width: 62,
                                      height: 62,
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

class _CircleGlassAction extends StatelessWidget {
  const _CircleGlassAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.iconColor = VeloxColors.foreground,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: VeloxColors.surface,
              shape: BoxShape.circle,
              border: Border.all(color: VeloxColors.glassBorder),
            ),
            child: Icon(icon, color: iconColor, size: 22),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              color: VeloxColors.mutedForeground,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
