import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme_v7.dart';
import '../../core/api/media_server_api_v1_4_4.dart';
import '../../core/i18n/app_strings_v1_4_4.dart';
import '../../core/models/media_item_v1_4_1.dart';
import '../../core/providers.dart';
import '../../core/services/overview_translator_v6.dart';
import '../../shared/widgets/focusable_card.dart';
import '../../shared/widgets/glass_components_v3.dart';
import '../../shared/widgets/poster_image.dart';
import '../downloads/download_controller_v4.dart';
import '../favorites/favorites_screen_v1_4_1.dart';
import '../player/player_args.dart';

class _VersionEntry {
  const _VersionEntry({required this.item, required this.source});

  final MediaItem item;
  final MediaSource source;

  String get key => '${item.id}_${source.id}';

  String get label {
    final res = source.resolutionLabel;
    final size = source.sizeLabel;
    final parts = <String>[
      res,
      if (size.isNotEmpty) size,
      if (source.name.isNotEmpty &&
          !source.name.toLowerCase().contains(item.name.toLowerCase()) &&
          source.name.length <= 28)
        source.name,
    ];
    return parts.join(' • ');
  }
}

class DetailScreenV143 extends ConsumerStatefulWidget {
  const DetailScreenV143({
    super.key,
    required this.itemId,
    this.alternateItemIds = const [],
  });

  final String itemId;
  final List<String> alternateItemIds;

  @override
  ConsumerState<DetailScreenV143> createState() => _DetailScreenV143State();
}

class _DetailScreenV143State extends ConsumerState<DetailScreenV143> {
  MediaItem? _item;
  List<_VersionEntry> _versions = const [];
  int _selectedVersionIdx = 0;
  int? _selectedAudioIndex;
  int? _selectedSubtitleIndex;

  List<MediaItem> _seasons = const [];
  List<MediaItem> _episodes = const [];
  String? _selectedSeasonId;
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

      // Load duplicate versions in parallel if merged from lists
      final extraIds = widget.alternateItemIds
          .where((id) => id.isNotEmpty && id != item.id)
          .take(6)
          .toList();
      final extraItems = extraIds.isEmpty
          ? const <MediaItem>[]
          : (await Future.wait(
              extraIds.map(
                (id) => api.getItemDetail(id).then<MediaItem?>((v) => v).catchError((_) => null),
              ),
            ))
              .whereType<MediaItem>()
              .toList();

      final versions = <_VersionEntry>[];
      void collectSources(MediaItem target) {
        if (target.mediaSources.isEmpty && target.isPlayable) {
          versions.add(
            _VersionEntry(
              item: target,
              source: MediaSource(id: target.id, name: target.name),
            ),
          );
          return;
        }
        for (final src in target.mediaSources) {
          final entry = _VersionEntry(item: target, source: src);
          if (!versions.any((v) => v.key == entry.key)) {
            versions.add(entry);
          }
        }
      }

      collectSources(item);
      for (final extra in extraItems) {
        collectSources(extra);
      }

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
          _versions = versions;
          _selectedVersionIdx = 0;
          _syncDefaultTracks();
          _seasons = seasons;
          _episodes = episodes;
          _selectedSeasonId = seasonId;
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

  _VersionEntry? get _activeVersion =>
      _versions.isNotEmpty && _selectedVersionIdx < _versions.length
          ? _versions[_selectedVersionIdx]
          : null;

  void _syncDefaultTracks() {
    final src = _activeVersion?.source;
    if (src == null) {
      _selectedAudioIndex = null;
      _selectedSubtitleIndex = null;
      return;
    }
    final defaultAudio = src.audioStreams.where((a) => a.isDefault).firstOrNull ??
        src.audioStreams.firstOrNull;
    final defaultSub =
        src.subtitleStreams.where((s) => s.isDefault).firstOrNull ??
            src.subtitleStreams.firstOrNull;
    _selectedAudioIndex = defaultAudio?.index;
    _selectedSubtitleIndex = defaultSub?.index;
  }

  Future<void> _maybeAutoTranslateOverview(MediaItem item) async {
    final overview = item.overview;
    if (overview == null || overview.trim().isEmpty) return;
    final autoEnabled = ref.read(autoTranslateOverviewProviderV144);
    if (!autoEnabled) return;
    final targetLang = ref.read(appStringsProviderV144).targetLangCode;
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
    HapticFeedback.lightImpact();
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
      if (mounted) setState(() => _item = _item!.copyWith(played: !next));
    } finally {
      if (mounted) setState(() => _togglingState = false);
    }
  }

  Future<void> _toggleFavorite(MediaServerApi api, AppStrings s) async {
    if (_item == null || _togglingState) return;
    HapticFeedback.lightImpact();
    final next = !_item!.isFavorite;
    setState(() {
      _togglingState = true;
      _item = _item!.copyWith(isFavorite: next);
    });
    try {
      await api.setFavorite(_item!.id, next);
      ref.invalidate(favoritesProviderV141);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(next ? s.addedFavoriteMsg : s.removedFavoriteMsg),
          ),
        );
      }
    } catch (_) {
      if (mounted) setState(() => _item = _item!.copyWith(isFavorite: !next));
    } finally {
      if (mounted) setState(() => _togglingState = false);
    }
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

  void _playSelected({bool startFromBeginning = false}) {
    HapticFeedback.mediumImpact();
    final activeVer = _activeVersion;
    final targetItem = activeVer?.item ?? _item!;
    context.push(
      '/player',
      extra: PlayerArgs.online(
        item: targetItem,
        mediaSourceId: activeVer?.source.id,
        startFromBeginning: startFromBeginning,
        episodeQueue: _episodes,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProviderV144);
    final api = ref.watch(activeApiProvider).valueOrNull;

    if (_loading) {
      return const _DetailShimmerSkeletonV143();
    }
    if (_error != null || _item == null || api == null) {
      return Scaffold(
        backgroundColor: VeloxColors.background,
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
    final activeVer = _activeVersion;
    final source = activeVer?.source;
    final backdropUrl = api.buildImageUrl(
      item.backdropItemId,
      type: item.effectiveBackdropTag != null ? 'Backdrop' : 'Primary',
      tag: item.effectiveBackdropTag ?? item.primaryImageTag,
      maxWidth: 1280,
    );
    final logoUrl = item.logoImageTag != null
        ? api.buildImageUrl(
            item.id,
            type: 'Logo',
            tag: item.logoImageTag,
            maxWidth: 640,
          )
        : null;

    final audioTracks = source?.audioStreams ?? const <MediaStream>[];
    final subTracks = source?.subtitleStreams ?? const <MediaStream>[];
    final selectedAudio = audioTracks
            .where((a) => a.index == _selectedAudioIndex)
            .firstOrNull ??
        audioTracks.firstOrNull;
    final selectedSub = _selectedSubtitleIndex == -1
        ? null
        : (subTracks
                .where((st) => st.index == _selectedSubtitleIndex)
                .firstOrNull ??
            subTracks.firstOrNull);

    final remainMins = item.runtimeTicks != null &&
            item.runtimeTicks! > item.playbackPositionTicks &&
            item.playbackPositionTicks > 0
        ? ((item.runtimeTicks! - item.playbackPositionTicks) /
                (kTicksPerSecond * 60))
            .ceil()
        : 0;

    final rawOverview = item.overview?.trim() ?? '';
    final canTranslate = OverviewTranslatorV6.needsTranslation(
      rawOverview,
      targetLang: s.targetLangCode,
    );
    final showingTranslated = !_showOriginal &&
        _translatedOverview != null &&
        _translatedOverview!.isNotEmpty;
    final displayOverview =
        showingTranslated ? _translatedOverview! : rawOverview;

    return Scaffold(
      backgroundColor: VeloxColors.background,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 290,
            pinned: true,
            backgroundColor: VeloxColors.background,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            actions: [
              IconButton(
                tooltip: item.played ? s.watched : s.markWatched,
                icon: Icon(
                  item.played
                      ? Icons.check_circle_rounded
                      : Icons.check_circle_outline_rounded,
                  color: item.played
                      ? VeloxColors.emerald
                      : VeloxColors.foreground,
                ),
                onPressed: () => _togglePlayed(api, s),
              ),
              IconButton(
                tooltip: s.favorite,
                icon: Icon(
                  item.isFavorite
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  color: item.isFavorite
                      ? VeloxColors.accent
                      : VeloxColors.foreground,
                ),
                onPressed: () => _toggleFavorite(api, s),
              ),
              if (item.isPlayable)
                IconButton(
                  tooltip: s.download,
                  icon: const Icon(Icons.download_rounded),
                  onPressed: () => _triggerDownload(
                    api,
                    activeVer?.item ?? item,
                    s,
                    source: source,
                  ),
                ),
            ],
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
                          Color(0x99000000),
                          Color(0x33000000),
                          VeloxColors.background,
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 18,
                    right: 18,
                    bottom: 12,
                    child: logoUrl != null
                        ? Align(
                            alignment: Alignment.bottomLeft,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(
                                maxHeight: 74,
                                maxWidth: 260,
                              ),
                              child: CachedNetworkImage(
                                imageUrl: logoUrl,
                                httpHeaders: api.authHeaders,
                                fit: BoxFit.contain,
                                alignment: Alignment.bottomLeft,
                                errorWidget: (_, _, _) => _TitleText(item.name),
                              ),
                            ),
                          )
                        : _TitleText(item.name),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Metadata row (Rating, OfficialRating, Year, Runtime/Seasons)
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (item.communityRating != null)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.star_rounded,
                              size: 16,
                              color: VeloxColors.amber,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              item.communityRating!.toStringAsFixed(1),
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      if (item.officialRating != null &&
                          item.officialRating!.isNotEmpty)
                        PillTag(
                          label: item.officialRating!,
                          color: VeloxColors.elevated,
                        ),
                      if (item.effectiveYear != null)
                        Text(
                          '${item.effectiveYear}',
                          style: const TextStyle(
                            fontSize: 13,
                            color: VeloxColors.mutedForeground,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      if (item.runtimeTicks != null && item.runtimeTicks! > 0)
                        Text(
                          '${item.runtime.inMinutes} ${s.minUnit}',
                          style: const TextStyle(
                            fontSize: 13,
                            color: VeloxColors.mutedForeground,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      if (item.isSeries && _seasons.isNotEmpty)
                        PillTag(
                          label: s.seasonsCount(_seasons.length),
                          color: VeloxColors.elevated,
                        ),
                    ],
                  ),
                  if (item.genres.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final g in item.genres.take(5))
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: VeloxColors.accent.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(7),
                              border: Border.all(
                                color: VeloxColors.accent.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Text(
                              g,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: VeloxColors.indigoGlow,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],

                  // Pre-play Version / Audio / Subtitle Floating Popup selectors (Yamby-style)
                  if (source != null) ...[
                    const SizedBox(height: 14),
                    if (_versions.length > 1)
                      PopupMenuButton<int>(
                        offset: const Offset(0, 40),
                        color: VeloxColors.elevated,
                        onSelected: (idx) {
                          HapticFeedback.selectionClick();
                          setState(() {
                            _selectedVersionIdx = idx;
                            _syncDefaultTracks();
                          });
                        },
                        itemBuilder: (_) => [
                          for (var i = 0; i < _versions.length; i++)
                            PopupMenuItem<int>(
                              value: i,
                              child: Row(
                                children: [
                                  Icon(
                                    i == _selectedVersionIdx
                                        ? Icons.check_rounded
                                        : Icons.video_file_outlined,
                                    size: 16,
                                    color: i == _selectedVersionIdx
                                        ? VeloxColors.accent
                                        : VeloxColors.mutedForeground,
                                  ),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      _versions[i].label,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                        child: _SelectorPill(
                          icon: Icons.video_file_outlined,
                          label: activeVer!.label,
                          trailingBadge: s.versionsBadge(_versions.length),
                          showChevron: true,
                        ),
                      )
                    else
                      _SelectorPill(
                        icon: Icons.video_file_outlined,
                        label: activeVer!.label,
                      ),
                    if (audioTracks.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      PopupMenuButton<int>(
                        offset: const Offset(0, 40),
                        color: VeloxColors.elevated,
                        onSelected: (idx) {
                          HapticFeedback.selectionClick();
                          setState(() => _selectedAudioIndex = idx);
                        },
                        itemBuilder: (_) => [
                          for (final t in audioTracks)
                            PopupMenuItem<int>(
                              value: t.index,
                              child: Row(
                                children: [
                                  Icon(
                                    t.index == _selectedAudioIndex
                                        ? Icons.check_rounded
                                        : Icons.audiotrack_rounded,
                                    size: 16,
                                    color: t.index == _selectedAudioIndex
                                        ? VeloxColors.accent
                                        : VeloxColors.mutedForeground,
                                  ),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      t.label,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                        child: _SelectorPill(
                          icon: Icons.headphones_rounded,
                          label: selectedAudio?.label ?? s.audio,
                          showChevron: audioTracks.length > 1,
                        ),
                      ),
                    ],
                    if (subTracks.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      PopupMenuButton<int>(
                        offset: const Offset(0, 40),
                        color: VeloxColors.elevated,
                        onSelected: (idx) {
                          HapticFeedback.selectionClick();
                          setState(() => _selectedSubtitleIndex = idx);
                        },
                        itemBuilder: (_) => [
                          PopupMenuItem<int>(
                            value: -1,
                            child: Row(
                              children: [
                                Icon(
                                  _selectedSubtitleIndex == -1
                                      ? Icons.check_rounded
                                      : Icons.subtitles_off_outlined,
                                  size: 16,
                                  color: _selectedSubtitleIndex == -1
                                      ? VeloxColors.accent
                                      : VeloxColors.mutedForeground,
                                ),
                                const SizedBox(width: 8),
                                Text(s.subOff,
                                    style: const TextStyle(fontSize: 13)),
                              ],
                            ),
                          ),
                          for (final t in subTracks)
                            PopupMenuItem<int>(
                              value: t.index,
                              child: Row(
                                children: [
                                  Icon(
                                    t.index == _selectedSubtitleIndex
                                        ? Icons.check_rounded
                                        : Icons.subtitles_rounded,
                                    size: 16,
                                    color: t.index == _selectedSubtitleIndex
                                        ? VeloxColors.accent
                                        : VeloxColors.mutedForeground,
                                  ),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      t.label,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                        child: _SelectorPill(
                          icon: Icons.subtitles_outlined,
                          label: _selectedSubtitleIndex == -1
                              ? s.subOff
                              : (selectedSub?.label ?? s.subtitles),
                          showChevron: true,
                        ),
                      ),
                    ],
                  ],

                  // Primary Play CTA + Start Over / Options
                  if (item.isPlayable) ...[
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 46,
                            child: FilledButton.icon(
                              autofocus: true,
                              onPressed: () => _playSelected(),
                              icon: const Icon(Icons.play_arrow_rounded),
                              label: Text(
                                remainMins > 0
                                    ? '${s.resume} (${s.remainingMinutes(remainMins)})'
                                    : s.playNow,
                              ),
                            ),
                          ),
                        ),
                        if (item.playbackPositionTicks > 0) ...[
                          const SizedBox(width: 10),
                          SizedBox(
                            height: 46,
                            child: OutlinedButton(
                              onPressed: () =>
                                  _playSelected(startFromBeginning: true),
                              child: const Icon(Icons.replay_rounded, size: 20),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],

                  // Overview + Auto-translate toggle
                  if (rawOverview.isNotEmpty) ...[
                    const SizedBox(height: 16),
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
                                      .withValues(alpha: 0.88),
                                ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Text(
                                _expandOverview ? s.showLess : s.readMore,
                                style: const TextStyle(
                                  color: VeloxColors.indigoGlow,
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

                  // Seasons & Episodes
                  if (item.isSeries) ...[
                    const SizedBox(height: 22),
                    if (_seasons.isNotEmpty)
                      SizedBox(
                        height: 38,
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
                                duration: const Duration(milliseconds: 160),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 15,
                                  vertical: 8,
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
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    const SizedBox(height: 14),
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
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, i) {
                          final ep = _episodes[i];
                          final thumbUrl = api.buildImageUrl(
                            ep.id,
                            type: 'Primary',
                            tag: ep.primaryImageTag,
                            maxWidth: 420,
                          );
                          return FocusableCard(
                            borderRadius: 14,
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
                              padding: const EdgeInsets.all(9),
                              child: Row(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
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
                                          if (ep.played)
                                            const Positioned(
                                              top: 5,
                                              right: 5,
                                              child: Icon(
                                                Icons.check_circle_rounded,
                                                color: VeloxColors.emerald,
                                                size: 16,
                                              ),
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
                                                  VeloxColors.accent,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 11),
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
                                            fontSize: 13.5,
                                          ),
                                        ),
                                        if (ep.runtimeTicks != null &&
                                            ep.runtimeTicks! > 0)
                                          Text(
                                            '${ep.runtime.inMinutes} ${s.minUnit}',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: VeloxColors.mutedForeground,
                                            ),
                                          ),
                                        if (ep.overview != null &&
                                            ep.overview!.isNotEmpty) ...[
                                          const SizedBox(height: 3),
                                          Text(
                                            ep.overview!,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              color: VeloxColors.mutedForeground,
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
                                      size: 20,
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

                  // Cast & Crew
                  if (item.people.isNotEmpty) ...[
                    const SizedBox(height: 22),
                    Text(
                      s.castAndCrew,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 108,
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
                          return GestureDetector(
                            onTap: person.id.isNotEmpty
                                ? () => context.push(
                                      '/person/${person.id}',
                                      extra: person.name,
                                    )
                                : null,
                            child: SizedBox(
                              width: 74,
                              child: Column(
                                children: [
                                  ClipOval(
                                    child: SizedBox(
                                      width: 58,
                                      height: 58,
                                      child: PosterImage(
                                        imageUrl: pUrl,
                                        headers: api.authHeaders,
                                        placeholderIcon: Icons.person_rounded,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    person.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 11,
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

class _TitleText extends StatelessWidget {
  const _TitleText(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 26,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.6,
        height: 1.12,
        shadows: [
          Shadow(color: Colors.black87, blurRadius: 12),
        ],
      ),
    );
  }
}

class _SelectorPill extends StatelessWidget {
  const _SelectorPill({
    required this.icon,
    required this.label,
    this.trailingBadge,
    this.showChevron = false,
  });

  final IconData icon;
  final String label;
  final String? trailingBadge;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: VeloxColors.surface,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: VeloxColors.glassBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: VeloxColors.mutedForeground),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (trailingBadge != null) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: VeloxColors.accent.withValues(alpha: 0.22),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                trailingBadge!,
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: VeloxColors.indigoGlow,
                ),
              ),
            ),
          ],
          if (showChevron) ...[
            const SizedBox(width: 4),
            const Icon(
              Icons.chevron_right_rounded,
              size: 16,
              color: VeloxColors.mutedForeground,
            ),
          ],
        ],
      ),
    );
  }
}

class _DetailShimmerSkeletonV143 extends StatelessWidget {
  const _DetailShimmerSkeletonV143();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: VeloxColors.background,
      appBar: AppBar(),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
        children: const [
          ShimmerBox(height: 190, borderRadius: 18),
          SizedBox(height: 18),
          ShimmerBox(width: 220, height: 22, borderRadius: 8),
          SizedBox(height: 12),
          ShimmerBox(height: 46, borderRadius: 999),
          SizedBox(height: 16),
          ShimmerBox(height: 14, borderRadius: 6),
          SizedBox(height: 8),
          ShimmerBox(width: 240, height: 14, borderRadius: 6),
        ],
      ),
    );
  }
}
