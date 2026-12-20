import 'dart:ui';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme_v1_6_6.dart';
import '../../core/api/media_server_api_v1_7_0.dart';
import '../../core/i18n/app_strings_v1_4_4.dart';
import '../../core/models/media_item_v1_4_6.dart';
import '../../core/providers.dart';
import '../../core/services/app_settings_v1_7_0.dart';
import '../../core/services/player_prefs_v1_4_8.dart';
import '../../core/services/overview_translator_v6.dart';
import '../../shared/widgets/focusable_card.dart';
import '../../shared/widgets/glass_components_v3.dart';
import '../../shared/widgets/media_poster_card_v1_6_0.dart';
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

class _DetailCacheEntryV161 {
  const _DetailCacheEntryV161({
    required this.item,
    required this.versions,
    required this.seasons,
    required this.episodes,
    required this.similar,
    this.selectedSeasonId,
    this.parentSeriesLogoId,
    this.parentSeriesLogoTag,
  });

  final MediaItem item;
  final List<_VersionEntry> versions;
  final List<MediaItem> seasons;
  final List<MediaItem> episodes;
  final List<MediaItem> similar;
  final String? selectedSeasonId;
  final String? parentSeriesLogoId;
  final String? parentSeriesLogoTag;
}

final Map<String, _DetailCacheEntryV161> _detailRamCacheV161 = {};

class DetailScreenV170 extends ConsumerStatefulWidget {
  const DetailScreenV170({
    super.key,
    required this.itemId,
    this.alternateItemIds = const [],
  });

  final String itemId;
  final List<String> alternateItemIds;

  @override
  ConsumerState<DetailScreenV170> createState() => _DetailScreenV170State();
}

class _DetailScreenV170State extends ConsumerState<DetailScreenV170> {
  MediaItem? _item;
  List<_VersionEntry> _versions = const [];
  int _selectedVersionIdx = 0;
  int? _selectedAudioIndex;
  int? _selectedSubtitleIndex;

  List<MediaItem> _seasons = const [];
  List<MediaItem> _episodes = const [];
  List<MediaItem> _similar = const [];
  String? _selectedSeasonId;
  String? _parentSeriesLogoId;
  String? _parentSeriesLogoTag;
  bool _loading = true;
  bool _loadingEpisodes = false;
  bool _togglingState = false;
  bool _expandOverview = false;
  String? _error;

  final ScrollController _scrollCtrl = ScrollController();
  final ValueNotifier<double> _scrollOffset = ValueNotifier<double>(0.0);

  String? _translatedOverview;
  bool _translating = false;
  bool _showOriginal = false;

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(() {
      if (_scrollCtrl.hasClients) {
        _scrollOffset.value = _scrollCtrl.offset.clamp(0.0, 420.0);
      }
    });
    final cached = _detailRamCacheV161[widget.itemId];
    if (cached != null) {
      _item = cached.item;
      _versions = cached.versions;
      _seasons = cached.seasons;
      _episodes = cached.episodes;
      _similar = cached.similar;
      _selectedSeasonId = cached.selectedSeasonId;
      _parentSeriesLogoId = cached.parentSeriesLogoId;
      _parentSeriesLogoTag = cached.parentSeriesLogoTag;
      _loading = false;
      _syncDefaultTracks();
    }
    _loadDetail(silent: cached != null);
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    _scrollOffset.dispose();
    super.dispose();
  }

  Future<void> _loadDetail({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
        _translatedOverview = null;
        _showOriginal = false;
      });
    }
    try {
      final api = await ref.read(activeApiProvider.future);
      if (api == null) throw Exception('No active server');
      final item = await api.getItemDetail(widget.itemId);

      // Auto-discover ALL duplicate/alternate versions on server via TMDB/IMDb + fetch Similar items in parallel
      final parallelRes = await Future.wait<dynamic>([
        api.findAlternateVersions(item),
        api.getSimilarItems(item.id, limit: 14),
      ]);
      final discoveredIds = parallelRes[0] as List<String>;
      final similarItems = parallelRes[1] as List<MediaItem>;

      final mergedAltIds = <String>{
        ...widget.alternateItemIds,
        ...discoveredIds,
      }.where((id) => id.isNotEmpty && id != item.id).take(8).toList();
      final extraIds = mergedAltIds;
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
        seasonId = item.seasonId;
        final epFutures = await Future.wait<dynamic>([
          api.getSeasons(item.seriesId!).catchError((_) => const <MediaItem>[]),
          api.getEpisodes(item.seriesId!, seasonId: item.seasonId),
          api.getItemDetail(item.seriesId!).then<MediaItem?>((v) => v).catchError((_) => null),
        ]);
        seasons = epFutures[0] as List<MediaItem>;
        episodes = epFutures[1] as List<MediaItem>;
        final parentSeries = epFutures[2] as MediaItem?;
        if (parentSeries != null && parentSeries.logoImageTag != null) {
          _parentSeriesLogoId = parentSeries.id;
          _parentSeriesLogoTag = parentSeries.logoImageTag;
        }
        if ((seasonId == null || seasonId.isEmpty) && seasons.isNotEmpty) {
          seasonId = seasons.first.id;
        }
      }

      if (_detailRamCacheV161.length >= 40) {
        _detailRamCacheV161.remove(_detailRamCacheV161.keys.first);
      }
      _detailRamCacheV161[widget.itemId] = _DetailCacheEntryV161(
        item: item,
        versions: versions,
        seasons: seasons,
        episodes: episodes,
        similar: similarItems,
        selectedSeasonId: seasonId,
        parentSeriesLogoId: _parentSeriesLogoId,
        parentSeriesLogoTag: _parentSeriesLogoTag,
      );

      if (mounted) {
        setState(() {
          _item = item;
          _versions = versions;
          _selectedVersionIdx = 0;
          _syncDefaultTracks();
          _seasons = seasons;
          _episodes = episodes;
          _similar = similarItems;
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
    final prefs = ref.read(playerPrefsProviderV148);
    _selectedAudioIndex = PlayerPrefsNotifierV148.pickBestAudioIndex(
      src.audioStreams,
      prefs.preferredAudioLang,
    );
    _selectedSubtitleIndex = PlayerPrefsNotifierV148.pickBestSubtitleIndex(
      src.subtitleStreams,
      prefs.preferredSubLang,
    );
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

  void _playSelected({
    bool startFromBeginning = false,
    PlayerEngine? engine,
  }) {
    final chosenEngine = engine ?? ref.read(appSettingsProviderV170).defaultEngine;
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
        engine: chosenEngine,
      ),
    );
  }

  Future<void> _playExternal(MediaServerApi api) async {
    final activeVer = _activeVersion;
    final target = activeVer?.item ?? _item;
    if (target == null) return;
    final src = activeVer?.source ??
        (target.mediaSources.isNotEmpty
            ? target.mediaSources.first
            : MediaSource(id: target.id, name: target.name));
    final url = api.buildDirectStreamUrl(target.id, src.id);
    await ref
        .read(platformBridgeProvider)
        .openExternalVideo(url, title: target.name);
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
    final effectiveLogoId =
        item.logoImageTag != null ? item.id : _parentSeriesLogoId;
    final effectiveLogoTag = item.logoImageTag ?? _parentSeriesLogoTag;
    final logoUrl = effectiveLogoId != null && effectiveLogoTag != null
        ? api.buildImageUrl(
            effectiveLogoId,
            type: 'Logo',
            tag: effectiveLogoTag,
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
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Layer 1: Full-bleed Parallax Backdrop (shifts slowly and fades gently on scroll)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 390,
            child: ValueListenableBuilder<double>(
              valueListenable: _scrollOffset,
              builder: (_, offset, child) {
                final fade = (1.0 - (offset / 280.0)).clamp(0.18, 1.0);
                return Transform.translate(
                  offset: Offset(0, -offset * 0.32),
                  child: Opacity(opacity: fade, child: child),
                );
              },
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Consumer(
                    builder: (_, cRef, _) {
                      final blur = cRef.watch(
                        appSettingsProviderV170.select((s) => s.detailBackdropBlur),
                      );
                      final img = PosterImage(
                        imageUrl: backdropUrl,
                        headers: api.authHeaders,
                      );
                      if (blur <= 0.1) return img;
                      return ImageFiltered(
                        imageFilter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
                        child: img,
                      );
                    },
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: [0.0, 0.42, 0.78, 1.0],
                        colors: [
                          Color(0x99000000),
                          Color(0x28000000),
                          Color(0xD8000000),
                          VeloxColors.background,
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Layer 2: Scrollable Content (Logo scrolls WITH content — NEVER sliced in half!)
          SingleChildScrollView(
            controller: _scrollCtrl,
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 210, 18, 44),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (logoUrl != null)
                    ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxHeight: 78,
                        maxWidth: 268,
                      ),
                      child: CachedNetworkImage(
                        imageUrl: logoUrl,
                        httpHeaders: api.authHeaders,
                        fit: BoxFit.contain,
                        alignment: Alignment.bottomLeft,
                        errorWidget: (_, _, _) => _TitleText(
                          item.isEpisode && item.seriesName != null
                              ? item.seriesName!
                              : item.name,
                        ),
                      ),
                    )
                  else
                    _TitleText(
                      item.isEpisode && item.seriesName != null
                          ? item.seriesName!
                          : item.name,
                    ),
                  if (item.isEpisode) ...[
                    const SizedBox(height: 6),
                    Text(
                      item.episodeCode.isNotEmpty
                          ? '${item.episodeCode} : ${item.name}'
                          : item.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        shadows: [
                          Shadow(color: Colors.black87, blurRadius: 8),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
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
                          InkWell(
                            borderRadius: BorderRadius.circular(7),
                            onTap: () => context.go(
                              '/library?genre=${Uri.encodeComponent(g)}',
                            ),
                            child: Container(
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
                          icon: Icons.videocam_rounded,
                          label: activeVer!.label,
                          trailingBadge: s.versionsBadge(_versions.length),
                          showChevron: true,
                        ),
                      )
                    else
                      _SelectorPill(
                        icon: Icons.videocam_rounded,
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
                          final picked = audioTracks
                              .where((a) => a.index == idx)
                              .firstOrNull;
                          if (picked != null) {
                            ref
                                .read(playerPrefsProviderV148.notifier)
                                .setAudioLang(
                                  picked.language,
                                  fallbackTitle:
                                      '${picked.title ?? ''} ${picked.displayTitle ?? ''}',
                                );
                          }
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
                                        ? VeloxColors.indigoGlow
                                        : VeloxColors.mutedForeground,
                                  ),
                                  const SizedBox(width: 10),
                                  Flexible(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          t.label,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            fontWeight:
                                                t.index == _selectedAudioIndex
                                                    ? FontWeight.w700
                                                    : FontWeight.w500,
                                            color: t.index == _selectedAudioIndex
                                                ? VeloxColors.indigoGlow
                                                : Colors.white,
                                          ),
                                        ),
                                        if ((t.title ?? t.language ?? '')
                                            .isNotEmpty)
                                          Text(
                                            (t.title != null &&
                                                    t.title!.isNotEmpty)
                                                ? t.title!
                                                : (t.language ?? ''),
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              color:
                                                  VeloxColors.mutedForeground,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                        child: _SelectorPill(
                          icon: Icons.music_note_rounded,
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
                          if (idx == -1) {
                            ref
                                .read(playerPrefsProviderV148.notifier)
                                .setSubLang('off');
                          } else {
                            final picked = subTracks
                                .where((st) => st.index == idx)
                                .firstOrNull;
                            if (picked != null) {
                              ref
                                  .read(playerPrefsProviderV148.notifier)
                                  .setSubLang(
                                    picked.language,
                                    fallbackTitle:
                                        '${picked.title ?? ''} ${picked.displayTitle ?? ''}',
                                  );
                            }
                          }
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
                                      ? VeloxColors.indigoGlow
                                      : VeloxColors.mutedForeground,
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  s.subOff,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    color: _selectedSubtitleIndex == -1
                                        ? VeloxColors.indigoGlow
                                        : Colors.white,
                                  ),
                                ),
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
                                        ? VeloxColors.indigoGlow
                                        : VeloxColors.mutedForeground,
                                  ),
                                  const SizedBox(width: 10),
                                  Flexible(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          t.label,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            fontWeight:
                                                t.index == _selectedSubtitleIndex
                                                    ? FontWeight.w700
                                                    : FontWeight.w500,
                                            color:
                                                t.index == _selectedSubtitleIndex
                                                    ? VeloxColors.indigoGlow
                                                    : Colors.white,
                                          ),
                                        ),
                                        if ((t.title ?? t.language ?? '')
                                            .isNotEmpty)
                                          Text(
                                            (t.title != null &&
                                                    t.title!.isNotEmpty)
                                                ? t.title!
                                                : (t.language ?? ''),
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              color:
                                                  VeloxColors.mutedForeground,
                                            ),
                                          ),
                                      ],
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

                  // Yamby-style Compact Left-Aligned Split-Progress Play/Resume Button + Engine Dropdown (▾)
                  if (item.isPlayable || (item.isSeries && _episodes.isNotEmpty)) ...[
                    const SizedBox(height: 16),
                    Builder(
                      builder: (_) {
                        final playTarget = item.isPlayable
                            ? item
                            : (_episodes.where((e) => e.playbackPositionTicks > 0 && !e.played).firstOrNull ??
                                _episodes.where((e) => !e.played).firstOrNull ??
                                _episodes.first);
                        final isResume = playTarget.playbackPositionTicks > 0 &&
                            playTarget.runtimeTicks != null &&
                            playTarget.runtimeTicks! > playTarget.playbackPositionTicks;
                        final remSec = isResume
                            ? ((playTarget.runtimeTicks! - playTarget.playbackPositionTicks) / kTicksPerSecond).round().clamp(1, 86400)
                            : 0;
                        final remM = remSec ~/ 60;
                        final remS = remSec % 60;
                        final btnLabel = isResume
                            ? (s.isThai
                                ? 'เล่นต่อ (เหลือ: $remMน. $remSวิ.)'
                                : 'Resume (${remM}m ${remS}s left)')
                            : (s.isThai ? 'เล่น' : 'Play');

                        void launchTarget({bool restart = false, PlayerEngine? eng}) {
                          if (item.isPlayable) {
                            _playSelected(startFromBeginning: restart, engine: eng);
                          } else {
                            final chosen = eng ?? ref.read(appSettingsProviderV170).defaultEngine;
                            context.push(
                              '/player',
                              extra: PlayerArgs.online(
                                item: playTarget,
                                startFromBeginning: restart,
                                episodeQueue: _episodes,
                                engine: chosen,
                              ),
                            );
                          }
                        }

                        return Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ConstrainedBox(
                              constraints: BoxConstraints(
                                minWidth: isResume ? 228 : 130,
                                maxWidth: isResume ? 268 : 165,
                              ),
                              child: _SplitProgressPlayButtonV1411(
                                progress: isResume ? playTarget.progressFraction : 1.0,
                                isResume: isResume,
                                label: btnLabel,
                                onTap: () => launchTarget(),
                                onLongPress: () {
                                  final cfg = ref.read(appSettingsProviderV170);
                                  if (!cfg.holdPlayAltEngine) return;
                                  final alt = cfg.defaultEngine == PlayerEngine.mpv
                                      ? PlayerEngine.exo
                                      : PlayerEngine.mpv;
                                  launchTarget(eng: alt);
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                        PopupMenuButton<String>(
                          tooltip: s.isThai ? 'ตัวเลือกการเล่น' : 'Playback Options',
                          offset: const Offset(0, 50),
                          color: const Color(0xF51A1E2B),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: const BorderSide(color: VeloxColors.glassBorder),
                          ),
                          onSelected: (action) {
                            HapticFeedback.selectionClick();
                            switch (action) {
                              case 'restart':
                                _playSelected(startFromBeginning: true);
                              case 'exo':
                                _playSelected(engine: PlayerEngine.exo);
                              case 'mpv':
                                _playSelected(engine: PlayerEngine.mpv);
                              case 'external':
                                _playExternal(api);
                            }
                          },
                          itemBuilder: (_) => [
                            if (item.playbackPositionTicks > 0)
                              PopupMenuItem<String>(
                                value: 'restart',
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.play_arrow_outlined,
                                      size: 20,
                                      color: Colors.white,
                                    ),
                                    const SizedBox(width: 12),
                                    Text(
                                      s.isThai
                                          ? 'เล่นตั้งแต่เริ่มต้น'
                                          : 'Start from beginning',
                                    ),
                                  ],
                                ),
                              ),
                            PopupMenuItem<String>(
                              value: 'exo',
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.android_rounded,
                                    size: 20,
                                    color: Color(0xFF4ADE80),
                                  ),
                                  const SizedBox(width: 12),
                                  Text(
                                    s.isThai
                                        ? 'เล่นด้วย ExoPlayer'
                                        : 'Play with ExoPlayer',
                                  ),
                                ],
                              ),
                            ),
                            PopupMenuItem<String>(
                              value: 'mpv',
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.play_circle_outline_rounded,
                                    size: 20,
                                    color: Color(0xFF93C5FD),
                                  ),
                                  const SizedBox(width: 12),
                                  Text(
                                    s.isThai
                                        ? 'เล่นด้วย MPV'
                                        : 'Play with MPV',
                                  ),
                                ],
                              ),
                            ),
                            PopupMenuItem<String>(
                              value: 'external',
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.open_in_new_rounded,
                                    size: 19,
                                    color: VeloxColors.mutedForeground,
                                  ),
                                  const SizedBox(width: 12),
                                  Text(
                                    s.isThai
                                        ? 'เล่นด้วยแอปภายนอก'
                                        : 'External Player',
                                  ),
                                ],
                              ),
                            ),
                          ],
                          child: Container(
                            width: 48,
                            height: 46,
                            decoration: BoxDecoration(
                              color: const Color(0xFF93C5FD),
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: const Icon(
                              Icons.keyboard_arrow_down_rounded,
                              color: Color(0xFF0F172A),
                              size: 24,
                            ),
                          ),
                        ),
                      ],
                    );
                      },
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

                  // Seasons & Episodes (Yamby horizontal 16:9 carousel + < # > controls)
                  if (item.isSeries || (item.isEpisode && _episodes.isNotEmpty)) ...[
                    const SizedBox(height: 22),
                    _buildYambyEpisodesSection(api, s),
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

                  // External Links (IMDb / TMDB / TheTVDB / Trakt)
                  _buildExternalLinksSection(item, s),

                  // Similar / Recommended items carousel
                  _buildSimilarSection(api, s),

                  // Media Info (Yamby horizontal stream spec cards)
                  _buildMediaInfoSection(item, source, s),
                ],
              ),
            ),
          ),

          // Layer 3: Pinned Transparent-to-Dark Top Bar
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: ValueListenableBuilder<double>(
              valueListenable: _scrollOffset,
              builder: (_, offset, _) {
                final barAlpha = ((offset - 110.0) / 90.0).clamp(0.0, 1.0);
                final titleAlpha = ((offset - 190.0) / 70.0).clamp(0.0, 1.0);
                return Container(
                  color: VeloxColors.background.withValues(alpha: barAlpha),
                  child: SafeArea(
                    bottom: false,
                    child: SizedBox(
                      height: 54,
                      child: Row(
                        children: [
                          const SizedBox(width: 4),
                          IconButton(
                            icon: const Icon(Icons.arrow_back_rounded),
                            onPressed: () => Navigator.of(context).maybePop(),
                          ),
                          Expanded(
                            child: Opacity(
                              opacity: titleAlpha,
                              child: Text(
                                item.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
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
                          const SizedBox(width: 4),
                        ],
                      ),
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

  Widget _buildYambyEpisodesSection(MediaServerApi api, AppStrings s) {
    final currentIdx = _seasons.indexWhere((se) => se.id == _selectedSeasonId);
    final safeIdx = currentIdx >= 0 ? currentIdx : 0;
    final currentSeason = _seasons.isNotEmpty ? _seasons[safeIdx] : null;
    final seasonNum = currentSeason?.indexNumber ?? (safeIdx + 1);
    final headerLabel = s.isThai
        ? 'ตอนจากซีซั่น $seasonNum'
        : (currentSeason?.name ?? 'Season $seasonNum Episodes');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                headerLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ),
            if (_seasons.isNotEmpty)
              Container(
                decoration: BoxDecoration(
                  color: VeloxColors.surface,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: VeloxColors.glassBorder),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      constraints:
                          const BoxConstraints(minWidth: 32, minHeight: 30),
                      padding: EdgeInsets.zero,
                      onPressed: safeIdx > 0
                          ? () => _selectSeason(_seasons[safeIdx - 1].id)
                          : null,
                      icon: Icon(
                        Icons.chevron_left_rounded,
                        size: 18,
                        color: safeIdx > 0
                            ? Colors.white
                            : VeloxColors.mutedForeground.withValues(alpha: 0.35),
                      ),
                    ),
                    PopupMenuButton<String>(
                      tooltip: s.isThai ? 'เลือกซีซั่น' : 'Select Season',
                      color: const Color(0xF5141824),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: const BorderSide(color: VeloxColors.glassBorder),
                      ),
                      onSelected: _selectSeason,
                      itemBuilder: (_) => [
                        for (final se in _seasons)
                          PopupMenuItem<String>(
                            value: se.id,
                            child: Row(
                              children: [
                                Icon(
                                  se.id == _selectedSeasonId
                                      ? Icons.check_rounded
                                      : Icons.video_library_outlined,
                                  size: 16,
                                  color: se.id == _selectedSeasonId
                                      ? VeloxColors.indigoGlow
                                      : VeloxColors.mutedForeground,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  se.name,
                                  style: TextStyle(
                                    color: se.id == _selectedSeasonId
                                        ? VeloxColors.indigoGlow
                                        : Colors.white,
                                    fontWeight: se.id == _selectedSeasonId
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                      child: const Padding(
                        padding:
                            EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        child: Text(
                          '#',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      constraints:
                          const BoxConstraints(minWidth: 32, minHeight: 30),
                      padding: EdgeInsets.zero,
                      onPressed: safeIdx < _seasons.length - 1
                          ? () => _selectSeason(_seasons[safeIdx + 1].id)
                          : null,
                      icon: Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: safeIdx < _seasons.length - 1
                            ? Colors.white
                            : VeloxColors.mutedForeground.withValues(alpha: 0.35),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (_loadingEpisodes)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(color: VeloxColors.accent),
            ),
          )
        else
          SizedBox(
            height: 174,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _episodes.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, i) {
                final ep = _episodes[i];
                final thumbUrl = api.buildImageUrl(
                  ep.id,
                  type: 'Primary',
                  tag: ep.primaryImageTag,
                  maxWidth: 480,
                );
                final durLabel = _formatDurationShort(ep.runtime, s.isThai);
                final epTitle = ep.episodeCode.isNotEmpty
                    ? '${ep.episodeCode} : ${ep.name}'
                    : ep.name;
                return SizedBox(
                  width: 218,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FocusableCard(
                        borderRadius: 12,
                        onTap: () {
                          if (ep.id == _item?.id) return;
                          context.push('/item/${ep.id}');
                        },
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: SizedBox(
                            width: 218,
                            height: 124,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                PosterImage(
                                  imageUrl: thumbUrl,
                                  headers: api.authHeaders,
                                ),
                                if (durLabel.isNotEmpty)
                                  Positioned(
                                    left: 7,
                                    bottom: 7,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xCC1E3A5F),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        durLabel,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                Positioned(
                                  right: 5,
                                  top: 5,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (ep.played)
                                        Container(
                                          padding: const EdgeInsets.all(3),
                                          decoration: const BoxDecoration(
                                            color: Colors.black54,
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Icon(
                                            Icons.check_circle,
                                            color: Color(0xFF22C55E),
                                            size: 16,
                                          ),
                                        ),
                                      const SizedBox(width: 4),
                                      GestureDetector(
                                        onTap: () => _triggerDownload(api, ep, s),
                                        child: Container(
                                          padding: const EdgeInsets.all(5),
                                          decoration: const BoxDecoration(
                                            color: Colors.black54,
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Icon(
                                            Icons.download_outlined,
                                            color: Colors.white,
                                            size: 14,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (ep.progressFraction > 0.01 && !ep.played)
                                  Positioned(
                                    left: 0,
                                    right: 0,
                                    bottom: 0,
                                    child: LinearProgressIndicator(
                                      value: ep.progressFraction,
                                      minHeight: 3,
                                      backgroundColor: Colors.black54,
                                      valueColor: const AlwaysStoppedAnimation(
                                        VeloxColors.accent,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        epTitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: ep.id == _item?.id
                              ? VeloxColors.indigoGlow
                              : VeloxColors.foreground,
                          fontWeight: ep.id == _item?.id
                              ? FontWeight.w800
                              : FontWeight.w600,
                          fontSize: 12.5,
                          height: 1.25,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  Widget _buildExternalLinksSection(MediaItem item, AppStrings s) {
    final links = <({String label, String url})>[];
    String? findId(String key) {
      for (final e in item.providerIds.entries) {
        if (e.key.toLowerCase() == key.toLowerCase() &&
            e.value.trim().isNotEmpty) {
          return e.value.trim();
        }
      }
      return null;
    }

    final imdb = findId('imdb');
    if (imdb != null) {
      links.add((label: 'IMDb', url: 'https://www.imdb.com/title/$imdb/'));
    }
    final tmdb = findId('tmdb');
    if (tmdb != null) {
      final path = item.isSeries ? 'tv' : 'movie';
      links.add((label: 'TMDB', url: 'https://www.themoviedb.org/$path/$tmdb'));
    }
    final tvdb = findId('tvdb');
    if (tvdb != null) {
      links.add((
        label: 'TheTVDB',
        url: 'https://thetvdb.com/dereferrer/series/$tvdb',
      ));
    }
    final trakt = findId('trakt');
    if (trakt != null) {
      links.add((label: 'Trakt', url: 'https://trakt.tv/search/trakt/$trakt'));
    } else if (imdb != null) {
      links.add((label: 'Trakt', url: 'https://trakt.tv/search/imdb/$imdb'));
    }

    if (links.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 22),
        Text(
          s.isThai ? 'ลิงก์' : 'Links',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          children: [
            for (final link in links)
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () =>
                    ref.read(platformBridgeProvider).openExternalUrl(link.url),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  decoration: BoxDecoration(
                    color: VeloxColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: VeloxColors.glassBorder),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.link_rounded,
                        size: 16,
                        color: VeloxColors.mutedForeground,
                      ),
                      const SizedBox(width: 7),
                      Text(
                        link.label,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildSimilarSection(MediaServerApi api, AppStrings s) {
    if (_similar.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 24),
        Text(
          s.isThai ? 'แนะนำ' : 'Recommended',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 210,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _similar.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, i) {
              final sim = _similar[i];
              final imgUrl = api.buildImageUrl(
                sim.id,
                type: 'Primary',
                tag: sim.primaryImageTag,
                maxWidth: 320,
              );
              return MediaPosterCardV160(
                width: 112,
                posterHeight: 162,
                item: sim,
                imageUrl: imgUrl,
                headers: api.authHeaders,
                onTap: () => context.push(
                  '/item/${sim.id}',
                  extra: sim.alternateItemIds,
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildMediaInfoSection(
    MediaItem item,
    MediaSource? selectedSource,
    AppStrings s,
  ) {
    MediaItem infoItem = item;
    MediaSource? source = selectedSource;
    if (source == null && item.isSeries && _episodes.isNotEmpty) {
      final epWithSource = _episodes.firstWhere(
        (e) => e.mediaSources.isNotEmpty,
        orElse: () => _episodes.first,
      );
      if (epWithSource.mediaSources.isNotEmpty) {
        infoItem = epWithSource;
        source = epWithSource.mediaSources.first;
      }
    }
    if (source == null || source.streams.isEmpty) {
      return const SizedBox.shrink();
    }

    final fileTitle = source.name.trim().isNotEmpty
        ? source.name.trim()
        : infoItem.name;
    final containerStr = (source.container ?? '').toUpperCase();
    final sizeStr = source.sizeLabel;
    final addedStr = _formatDateAdded(infoItem.dateCreated);
    final metaParts = <String>[
      if (containerStr.isNotEmpty) containerStr,
      if (sizeStr.isNotEmpty) sizeStr,
      if (addedStr.isNotEmpty)
        '${s.isThai ? 'เพิ่มแล้ว' : 'Added'}: $addedStr',
    ];

    final streams = source.streams
        .where((st) =>
            st.type == 'Video' || st.type == 'Audio' || st.type == 'Subtitle')
        .toList();
    if (streams.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 24),
        Text(
          s.mediaInfo,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
        const SizedBox(height: 10),
        Text(
          fileTitle,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: 13.5,
          ),
        ),
        if (metaParts.isNotEmpty) ...[
          const SizedBox(height: 3),
          Text(
            metaParts.join('  '),
            style: const TextStyle(
              color: VeloxColors.mutedForeground,
              fontSize: 12,
            ),
          ),
        ],
        const SizedBox(height: 12),
        SizedBox(
          height: 236,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: streams.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (_, i) => _MediaStreamSpecCard(
              stream: streams[i],
              isThai: s.isThai,
            ),
          ),
        ),
      ],
    );
  }

  String _formatDurationShort(Duration? d, bool isThai) {
    if (d == null || d.inSeconds <= 0) return '';
    final mins = d.inMinutes;
    final secs = d.inSeconds.remainder(60);
    if (isThai) return '$minsน. $secsวิ.';
    return '${mins}m ${secs}s';
  }

  String _formatDateAdded(String? iso) {
    if (iso == null || iso.isEmpty) return '';
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return '';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${dt.year}/${two(dt.month)}/${two(dt.day)} ${two(dt.hour)}:${two(dt.minute)}';
  }
}

class _MediaStreamSpecCard extends StatelessWidget {
  const _MediaStreamSpecCard({
    required this.stream,
    required this.isThai,
  });

  final MediaStream stream;
  final bool isThai;

  @override
  Widget build(BuildContext context) {
    final icon = switch (stream.type) {
      'Video' => Icons.videocam_outlined,
      'Audio' => Icons.music_note_rounded,
      _ => Icons.subtitles_outlined,
    };

    final rows = <String>[
      '${isThai ? 'ประเภท' : 'Type'}: ${stream.type}',
      '${isThai ? 'ดัชนี' : 'Index'}: ${stream.index}',
      if (stream.displayTitle != null && stream.displayTitle!.isNotEmpty)
        '${isThai ? 'ชื่อที่แสดง' : 'Display'}: ${stream.displayTitle}',
      if (stream.type != 'Video' &&
          stream.title != null &&
          stream.title!.isNotEmpty)
        '${isThai ? 'ชื่อเรื่อง' : 'Title'}: ${stream.title}',
      if (stream.type != 'Video' &&
          stream.language != null &&
          stream.language!.isNotEmpty)
        '${isThai ? 'ภาษา' : 'Language'}: ${stream.language}',
      if (stream.codec != null && stream.codec!.isNotEmpty)
        '${isThai ? 'ตัวแปลงสัญญาณ' : 'Codec'}: ${stream.codec}',
      if (stream.width != null && stream.height != null)
        '${isThai ? 'ความละเอียด' : 'Resolution'}: ${stream.width}x${stream.height}',
      if (stream.averageFrameRate != null)
        '${isThai ? 'อัตราเฟรมเฉลี่ย' : 'Frame rate'}: ${stream.averageFrameRate!.toStringAsFixed(1)}',
      if (stream.videoRange != null && stream.videoRange!.isNotEmpty)
        '${isThai ? 'ช่วงวิดีโอ' : 'Video range'}: ${stream.videoRange}',
      if (stream.profile != null && stream.profile!.isNotEmpty)
        '${isThai ? 'โปรไฟล์' : 'Profile'}: ${stream.profile}',
      if (stream.bitRate != null && stream.bitRate! > 0)
        '${isThai ? 'บิตเรต' : 'Bitrate'}: ${_formatBitrate(stream.bitRate!)}',
      if (stream.bitDepth != null)
        '${isThai ? 'ความลึกของบิต' : 'Bit depth'}: ${stream.bitDepth}',
      if (stream.pixelFormat != null && stream.pixelFormat!.isNotEmpty)
        '${isThai ? 'รูปแบบพิกเซล' : 'Pixel format'}: ${stream.pixelFormat}',
      if (stream.type != 'Video') ...[
        '${isThai ? 'เป็นค่าเริ่มต้น' : 'Default'}: ${stream.isDefault}',
        '${isThai ? 'ถูกบังคับ' : 'Forced'}: ${stream.isForced}',
        '${isThai ? 'เป็นภายนอก' : 'External'}: ${stream.isExternal}',
      ],
    ];

    return Container(
      width: 224,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: VeloxColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: VeloxColors.glassBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: VeloxColors.mutedForeground),
          const SizedBox(height: 8),
          Expanded(
            child: SingleChildScrollView(
              child: Text(
                rows.join('\n'),
                style: const TextStyle(
                  color: VeloxColors.foreground,
                  fontSize: 11.5,
                  height: 1.42,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatBitrate(int bps) {
    if (bps >= 1000000) {
      return '${(bps / 1000000).toStringAsFixed(2)} Mbps';
    }
    return '${(bps / 1000).round()} kbps';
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


class _SplitProgressPlayButtonV1411 extends StatelessWidget {
  const _SplitProgressPlayButtonV1411({
    required this.progress,
    required this.isResume,
    required this.label,
    required this.onTap,
    this.onLongPress,
  });

  final double progress;
  final bool isResume;
  final String label;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final fillRatio = isResume ? progress.clamp(0.08, 0.96) : 1.0;

    Widget buildContent(Color color) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isResume ? Icons.play_arrow_rounded : Icons.play_arrow_rounded,
                size: 22,
                color: color,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: color,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(13),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        onLongPress: onLongPress == null
            ? null
            : () {
                HapticFeedback.mediumImpact();
                onLongPress!();
              },
        child: SizedBox(
          height: 46,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Unfilled dark right portion
              const DecoratedBox(
                decoration: BoxDecoration(color: Color(0xFF282D3B)),
              ),
              buildContent(Colors.white),
              // Filled sky-blue left portion with dark high-contrast text
              FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: fillRatio,
                child: const DecoratedBox(
                  decoration: BoxDecoration(color: Color(0xFF93C5FD)),
                ),
              ),
              ClipRect(
                clipper: _LeftFractionClipper(fillRatio),
                child: buildContent(const Color(0xFF0F172A)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LeftFractionClipper extends CustomClipper<Rect> {
  const _LeftFractionClipper(this.fraction);

  final double fraction;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTWH(0, 0, size.width * fraction.clamp(0.0, 1.0), size.height);

  @override
  bool shouldReclip(covariant _LeftFractionClipper old) =>
      old.fraction != fraction;
}
