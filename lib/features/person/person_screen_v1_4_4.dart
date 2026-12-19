import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme_v7.dart';
import '../../core/api/media_server_api_v1_4_7.dart';
import '../../core/i18n/app_strings_v1_4_4.dart';
import '../../core/models/media_item_v1_4_6.dart';
import '../../core/providers.dart';
import '../../core/services/overview_translator_v6.dart';
import '../../shared/widgets/glass_components_v3.dart';
import '../../shared/widgets/media_poster_card_v1_4_7.dart';
import '../../shared/widgets/poster_image.dart';

class PersonScreenV144 extends ConsumerStatefulWidget {
  const PersonScreenV144({
    super.key,
    required this.personId,
    this.initialName,
  });

  final String personId;
  final String? initialName;

  @override
  ConsumerState<PersonScreenV144> createState() => _PersonScreenV144State();
}

class _PersonScreenV144State extends ConsumerState<PersonScreenV144> {
  MediaItem? _person;
  List<MediaItem> _works = const [];
  bool _loading = true;
  bool _expandBio = false;
  String? _error;
  String? _translatedBio;
  bool _showOriginal = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = await ref.read(activeApiProvider.future);
      if (api == null) throw Exception('No active server');
      final results = await Future.wait([
        api.getPersonDetail(widget.personId),
        api.getPersonItems(widget.personId),
      ]);
      final person = results[0] as MediaItem;
      final works = results[1] as List<MediaItem>;
      if (!mounted) return;
      setState(() {
        _person = person;
        _works = works;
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

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProviderV144);
    final api = ref.watch(activeApiProvider).valueOrNull;

    if (_loading) {
      return Scaffold(
        backgroundColor: VeloxColors.background,
        appBar: AppBar(title: Text(widget.initialName ?? '')),
        body: const Center(
          child: CircularProgressIndicator(color: VeloxColors.accent),
        ),
      );
    }
    if (_error != null || _person == null || api == null) {
      return Scaffold(
        backgroundColor: VeloxColors.background,
        appBar: AppBar(),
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
            maxWidth: 720,
          )
        : null;

    final movies = _works.where((w) => w.type == 'Movie').toList();
    final series = _works.where((w) => w.type == 'Series').toList();
    final episodes = _works.where((w) => w.type == 'Episode').toList();

    final rawBio = person.overview?.trim() ?? '';
    final showingTranslated = !_showOriginal && _translatedBio != null;
    final displayBio = showingTranslated ? _translatedBio! : rawBio;

    return Scaffold(
      backgroundColor: VeloxColors.background,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 280,
            pinned: true,
            backgroundColor: VeloxColors.background,
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  PosterImage(
                    imageUrl: portraitUrl,
                    headers: api.authHeaders,
                    placeholderIcon: Icons.person_rounded,
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: [0.0, 0.5, 1.0],
                        colors: [
                          Color(0x88000000),
                          Color(0x22000000),
                          VeloxColors.background,
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 18,
                    right: 18,
                    bottom: 12,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          person.name,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                          ),
                        ),
                        if (person.effectiveYear != null)
                          Text(
                            '${person.effectiveYear}',
                            style: const TextStyle(
                              color: VeloxColors.mutedForeground,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (rawBio.isNotEmpty) ...[
                    GestureDetector(
                      onTap: () => setState(() => _expandBio = !_expandBio),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            displayBio,
                            maxLines: _expandBio ? null : 4,
                            overflow: _expandBio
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
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Text(
                                _expandBio ? s.showLess : s.readMore,
                                style: const TextStyle(
                                  color: VeloxColors.indigoGlow,
                                  fontSize: 12,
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
                                    color: VeloxColors.surface,
                                    textColor: VeloxColors.mutedForeground,
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],
                  if (movies.isNotEmpty)
                    _WorksCarousel(
                      title: s.movies,
                      api: api,
                      items: movies,
                    ),
                  if (series.isNotEmpty)
                    _WorksCarousel(
                      title: s.series,
                      api: api,
                      items: series,
                    ),
                  if (episodes.isNotEmpty)
                    _WorksCarousel(
                      title: s.episodes,
                      api: api,
                      items: episodes,
                    ),
                  if (_works.isEmpty)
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
        ],
      ),
    );
  }
}

class _WorksCarousel extends StatelessWidget {
  const _WorksCarousel({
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
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 10),
          SizedBox(
            height: 212,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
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
                return MediaPosterCardV147(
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
