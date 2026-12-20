import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme_v1_6_6.dart';
import '../../core/api/media_server_api_v1_7_0.dart';
import '../../core/i18n/app_strings_v1_4_4.dart';
import '../../core/models/media_item_v1_4_6.dart';
import '../../core/providers.dart';
import '../../core/services/overview_translator_v6.dart';
import '../../shared/widgets/glass_components_v3.dart';
import '../../shared/widgets/media_poster_card_v1_6_0.dart';
import '../../shared/widgets/poster_image.dart';
import '../../shared/widgets/velox_loader_v1_6_0.dart';

class PersonScreenV164 extends ConsumerStatefulWidget {
  const PersonScreenV164({
    super.key,
    required this.personId,
    this.initialName,
  });

  final String personId;
  final String? initialName;

  @override
  ConsumerState<PersonScreenV164> createState() => _PersonScreenV164State();
}

class _PersonScreenV164State extends ConsumerState<PersonScreenV164> {
  final ScrollController _scrollCtrl = ScrollController();
  final ValueNotifier<double> _scrollOffset = ValueNotifier<double>(0.0);

  MediaItem? _person;
  List<MediaItem> _movies = const [];
  List<MediaItem> _series = const [];
  List<MediaItem> _episodes = const [];
  bool _loading = true;
  bool _expandBio = false;
  bool _isFavorite = false;
  String? _error;
  String? _translatedBio;
  bool _showOriginal = false;

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
    _load();
  }

  @override
  void dispose() {
    _scrollCtrl.removeListener(_onScroll);
    _scrollCtrl.dispose();
    _scrollOffset.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollCtrl.hasClients) {
      _scrollOffset.value = _scrollCtrl.offset.clamp(0.0, 600.0);
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = await ref.read(activeApiProvider.future);
      if (api == null) throw Exception('No active server');
      final results = await Future.wait<dynamic>([
        api.getPersonDetail(widget.personId),
        api.getPersonWorks(widget.personId),
      ]);
      final person = results[0] as MediaItem;
      final works = results[1]
          as ({
            List<MediaItem> movies,
            List<MediaItem> series,
            List<MediaItem> episodes,
          });
      if (!mounted) return;
      setState(() {
        _person = person;
        _isFavorite = person.isFavorite;
        _movies = works.movies;
        _series = works.series;
        _episodes = works.episodes;
        _loading = false;
      });
      _maybeTranslateBio(person);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = '$e';
          _loading = false;
        });
      }
    }
  }

  Future<void> _toggleFavorite() async {
    final person = _person;
    final api = ref.read(activeApiProvider).valueOrNull;
    if (person == null || api == null) return;
    final next = !_isFavorite;
    setState(() => _isFavorite = next);
    try {
      await api.setFavorite(person.id, next);
    } catch (_) {
      if (mounted) setState(() => _isFavorite = !next);
    }
  }

  Future<void> _maybeTranslateBio(MediaItem person) async {
    final bio = person.overview?.trim() ?? '';
    if (bio.isEmpty) return;
    if (!ref.read(autoTranslateOverviewProviderV144)) return;
    final targetLang = ref.read(appStringsProviderV144).targetLangCode;
    if (!OverviewTranslatorV6.needsTranslation(bio, targetLang: targetLang)) {
      return;
    }
    final translated = await ref
        .read(overviewTranslatorProviderV6)
        .translate(bio, targetLang: targetLang);
    if (mounted && translated != null && translated.isNotEmpty) {
      setState(() => _translatedBio = translated);
    }
  }

  void _openAllWorksSheet({
    required String title,
    required MediaServerApi api,
    required List<MediaItem> items,
  }) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: VeloxColors.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.85,
          minChildSize: 0.5,
          maxChildSize: 0.95,
          expand: false,
          builder: (_, scrollController) {
            return Column(
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 14, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '$title (${items.length})',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(sheetCtx).pop(),
                        icon: const Icon(
                          Icons.close_rounded,
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: GridView.builder(
                    controller: scrollController,
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 14,
                      childAspectRatio: 0.54,
                    ),
                    itemCount: items.length,
                    itemBuilder: (_, index) {
                      final item = items[index];
                      final imgUrl = api.buildImageUrl(
                        item.id,
                        type: 'Primary',
                        tag: item.primaryImageTag,
                        maxWidth: 320,
                      );
                      return MediaPosterCardV160(
                        width: 112,
                        posterHeight: 162,
                        item: item,
                        imageUrl: imgUrl,
                        headers: api.authHeaders,
                        onTap: () {
                          Navigator.of(sheetCtx).pop();
                          context.push(
                            '/item/${item.id}',
                            extra: item.alternateItemIds,
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProviderV144);
    final api = ref.watch(activeApiProvider).valueOrNull;

    if (_loading) {
      return Scaffold(
        backgroundColor: VeloxColors.background,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: Text(widget.initialName ?? ''),
        ),
        body: const Center(child: VeloxLoaderV160(size: 46)),
      );
    }
    if (_error != null || _person == null || api == null) {
      return Scaffold(
        backgroundColor: VeloxColors.background,
        appBar: AppBar(backgroundColor: Colors.transparent),
        body: Center(
          child: Text(
            _error ?? 'Unavailable',
            style: const TextStyle(color: VeloxColors.destructive),
          ),
        ),
      );
    }

    final person = _person!;
    final portraitUrl = person.primaryImageTag != null
        ? api.buildImageUrl(
            person.id,
            type: 'Primary',
            tag: person.primaryImageTag,
            maxWidth: 900,
          )
        : null;

    final rawBio = person.overview?.trim() ?? '';
    final showingTranslated = !_showOriginal && _translatedBio != null;
    final displayBio = showingTranslated ? _translatedBio! : rawBio;
    final hasAnyWorks =
        _movies.isNotEmpty || _series.isNotEmpty || _episodes.isNotEmpty;
    final viewAllLabel = s.isThai ? 'เพิ่มเติม' : 'More';
    final screenHeight = MediaQuery.sizeOf(context).height;
    final heroHeight = (screenHeight * 0.54).clamp(480.0, 560.0);
    final contentTop = (heroHeight * 0.50).clamp(242.0, 276.0);

    return Scaffold(
      backgroundColor: VeloxColors.background,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Layer 1: Yamby Full-Bleed Parallax Portrait Backdrop (full face, chin & shoulders)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: heroHeight,
            child: ValueListenableBuilder<double>(
              valueListenable: _scrollOffset,
              builder: (_, offset, child) {
                final fade = (1.0 - (offset / 360.0)).clamp(0.10, 1.0);
                return Transform.translate(
                  offset: Offset(0, -offset * 0.28),
                  child: Opacity(opacity: fade, child: child),
                );
              },
              child: Stack(
                fit: StackFit.expand,
                children: [
                  PosterImage(
                    imageUrl: portraitUrl,
                    headers: api.authHeaders,
                    fit: BoxFit.cover,
                    alignment: Alignment.center,
                    placeholderIcon: Icons.person_rounded,
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: [0.0, 0.52, 0.82, 1.0],
                        colors: [
                          Color(0x38000000),
                          Color(0x00000000),
                          Color(0xCC000000),
                          VeloxColors.background,
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Layer 2: Scrollable Content (Name + Year + Bio sit below the eyes like Yamby)
          SingleChildScrollView(
            controller: _scrollCtrl,
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, contentTop, 16, 48),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    person.name,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                      shadows: [
                        Shadow(color: Color(0xAA000000), blurRadius: 10),
                      ],
                    ),
                  ),
                  if (person.effectiveYear != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      '${person.effectiveYear}',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.82),
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        shadows: const [
                          Shadow(color: Color(0x99000000), blurRadius: 6),
                        ],
                      ),
                    ),
                  ],
                  if (rawBio.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    GestureDetector(
                      onTap: () => setState(() => _expandBio = !_expandBio),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            displayBio,
                            maxLines: _expandBio ? null : 3,
                            overflow: _expandBio
                                ? TextOverflow.visible
                                : TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(
                                  color: Colors.white.withValues(alpha: 0.90),
                                  height: 1.45,
                                  shadows: const [
                                    Shadow(
                                      color: Color(0x88000000),
                                      blurRadius: 6,
                                    ),
                                  ],
                                ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Text(
                                _expandBio ? s.showLess : s.readMore,
                                style: const TextStyle(
                                  color: VeloxColors.accent,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const Spacer(),
                              if (_translatedBio != null)
                                GestureDetector(
                                  onTap: () => setState(
                                    () => _showOriginal = !_showOriginal,
                                  ),
                                  child: PillTag(
                                    icon: Icons.translate_rounded,
                                    label: showingTranslated
                                        ? s.showOriginal
                                        : s.showTranslated,
                                    color: VeloxColors.surface
                                        .withValues(alpha: 0.85),
                                    textColor: VeloxColors.mutedForeground,
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  if (_movies.isNotEmpty)
                    _WorksCarouselV164(
                      title: s.movies,
                      viewAllLabel: viewAllLabel,
                      api: api,
                      items: _movies,
                      onViewAll: () => _openAllWorksSheet(
                        title: s.movies,
                        api: api,
                        items: _movies,
                      ),
                    ),
                  if (_series.isNotEmpty)
                    _WorksCarouselV164(
                      title: s.series,
                      viewAllLabel: viewAllLabel,
                      api: api,
                      items: _series,
                      onViewAll: () => _openAllWorksSheet(
                        title: s.series,
                        api: api,
                        items: _series,
                      ),
                    ),
                  if (_episodes.isNotEmpty)
                    _WorksCarouselV164(
                      title: s.episodes,
                      viewAllLabel: viewAllLabel,
                      api: api,
                      items: _episodes,
                      onViewAll: () => _openAllWorksSheet(
                        title: s.episodes,
                        api: api,
                        items: _episodes,
                      ),
                    ),
                  if (!hasAnyWorks)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 32),
                      child: Center(
                        child: Text(
                          s.noWorksFound,
                          style: const TextStyle(
                            color: VeloxColors.mutedForeground,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),

          // Layer 3: Pinned Floating Top Bar (transparent -> solid OLED black on scroll)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: ValueListenableBuilder<double>(
              valueListenable: _scrollOffset,
              builder: (_, offset, _) {
                final barOpacity = ((offset - 180.0) / 90.0).clamp(0.0, 1.0);
                return Container(
                  color: VeloxColors.background.withValues(alpha: barOpacity),
                  child: SafeArea(
                    bottom: false,
                    child: SizedBox(
                      height: 56,
                      child: Row(
                        children: [
                          IconButton(
                            onPressed: () => context.pop(),
                            icon: const Icon(
                              Icons.arrow_back_rounded,
                              color: Colors.white,
                            ),
                          ),
                          Expanded(
                            child: Opacity(
                              opacity: barOpacity,
                              child: Text(
                                person.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: _toggleFavorite,
                            tooltip: s.isThai ? 'รายการโปรด' : 'Favorite',
                            icon: Icon(
                              _isFavorite
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded,
                              color: _isFavorite
                                  ? const Color(0xFFFF5A7A)
                                  : Colors.white,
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
}

class _WorksCarouselV164 extends StatelessWidget {
  const _WorksCarouselV164({
    required this.title,
    required this.viewAllLabel,
    required this.api,
    required this.items,
    required this.onViewAll,
  });

  final String title;
  final String viewAllLabel;
  final MediaServerApi api;
  final List<MediaItem> items;
  final VoidCallback onViewAll;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
              InkWell(
                onTap: onViewAll,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 4,
                  ),
                  child: Text(
                    viewAllLabel,
                    style: const TextStyle(
                      color: VeloxColors.accent,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 214,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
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
                return MediaPosterCardV160(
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
