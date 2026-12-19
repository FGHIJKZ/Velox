import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme_v7.dart';
import '../../core/api/media_server_api_v1_4_1.dart';
import '../../core/i18n/app_strings_v1_4_1.dart';
import '../../core/models/media_item_v1_4_1.dart';
import '../../core/providers.dart';
import '../../shared/widgets/glass_components_v3.dart';
import '../../shared/widgets/media_poster_card_v1_4_1.dart';

final libraryViewsProviderV141 = FutureProvider<List<MediaItem>>((ref) async {
  final api = await ref.watch(activeApiProvider.future);
  if (api == null) return const [];
  final views = await api.getViews();
  return views.where((v) {
    final ct = (v.collectionType ?? '').toLowerCase();
    return ct != 'music' && ct != 'books' && ct != 'playlists';
  }).toList();
});

class LibraryScreenV141 extends ConsumerStatefulWidget {
  const LibraryScreenV141({super.key, this.initialViewId});

  final String? initialViewId;

  @override
  ConsumerState<LibraryScreenV141> createState() =>
      _LibraryScreenV141State();
}

class _LibraryScreenV141State extends ConsumerState<LibraryScreenV141> {
  String? _selectedViewId;
  String _sortBy = 'DateCreated';
  String _sortOrder = 'Descending';

  @override
  void initState() {
    super.initState();
    _selectedViewId = widget.initialViewId;
  }

  @override
  void didUpdateWidget(covariant LibraryScreenV141 oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialViewId != null &&
        widget.initialViewId != oldWidget.initialViewId) {
      _selectedViewId = widget.initialViewId;
    }
  }

  String _sortLabel(AppStrings s) {
    switch (_sortBy) {
      case 'PlayCount,CommunityRating':
        return s.sortPopular;
      case 'SortName':
        return s.sortTitle;
      case 'CommunityRating':
        return s.sortRating;
      case 'ProductionYear':
        return s.sortYear;
      default:
        return s.sortRecent;
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProviderV141);
    final apiAsync = ref.watch(activeApiProvider);
    final viewsAsync = ref.watch(libraryViewsProviderV141);

    return Scaffold(
      backgroundColor: VeloxColors.background,
      appBar: AppBar(
        title: Text(s.navLibrary),
        actions: [
          IconButton(
            tooltip: s.favoritesTitle,
            icon: const Icon(Icons.favorite_outline_rounded, size: 22),
            onPressed: () => context.push('/favorites'),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: PopupMenuButton<(String, String)>(
              tooltip: _sortLabel(s),
              onSelected: (choice) {
                setState(() {
                  _sortBy = choice.$1;
                  _sortOrder = choice.$2;
                });
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: const ('DateCreated', 'Descending'),
                  child: Text(s.sortRecent),
                ),
                PopupMenuItem(
                  value: const ('PlayCount,CommunityRating', 'Descending'),
                  child: Text(s.sortPopular),
                ),
                PopupMenuItem(
                  value: const ('CommunityRating', 'Descending'),
                  child: Text(s.sortRating),
                ),
                PopupMenuItem(
                  value: const ('ProductionYear', 'Descending'),
                  child: Text(s.sortYear),
                ),
                PopupMenuItem(
                  value: const ('SortName', 'Ascending'),
                  child: Text(s.sortTitle),
                ),
              ],
              child: PillTag(
                icon: Icons.sort_rounded,
                label: _sortLabel(s),
                color: VeloxColors.surface,
              ),
            ),
          ),
        ],
      ),
      body: apiAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: VeloxColors.accent),
        ),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (api) {
          if (api == null) {
            return Center(
              child: FilledButton(
                onPressed: () => context.go('/servers'),
                child: Text(s.connectServerCta),
              ),
            );
          }

          return viewsAsync.when(
            loading: () => const Center(
              child: CircularProgressIndicator(color: VeloxColors.accent),
            ),
            error: (e, _) => Center(
              child: Text(
                '$e',
                style: const TextStyle(color: VeloxColors.mutedForeground),
              ),
            ),
            data: (views) {
              if (views.isEmpty) {
                return Center(child: Text(s.noLibraries));
              }
              final selectedId = _selectedViewId != null &&
                      views.any((v) => v.id == _selectedViewId)
                  ? _selectedViewId!
                  : views.first.id;
              final selectedView = views.firstWhere((v) => v.id == selectedId);

              return Column(
                children: [
                  SizedBox(
                    height: 40,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      itemCount: views.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (_, i) {
                        final v = views[i];
                        final selected = v.id == selectedId;
                        return GestureDetector(
                          onTap: () => setState(() => _selectedViewId = v.id),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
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
                              v.name,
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
                  const SizedBox(height: 10),
                  Expanded(
                    child: _LibraryGridV141(
                      s: s,
                      api: api,
                      parentId: selectedView.id,
                      collectionType: selectedView.collectionType,
                      sortBy: _sortBy,
                      sortOrder: _sortOrder,
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _LibraryGridV141 extends StatefulWidget {
  const _LibraryGridV141({
    required this.s,
    required this.api,
    required this.parentId,
    this.collectionType,
    required this.sortBy,
    required this.sortOrder,
  });

  final AppStrings s;
  final MediaServerApi api;
  final String parentId;
  final String? collectionType;
  final String sortBy;
  final String sortOrder;

  @override
  State<_LibraryGridV141> createState() => _LibraryGridV141State();
}

class _LibraryGridV141State extends State<_LibraryGridV141> {
  late Future<List<MediaItem>> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant _LibraryGridV141 oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.parentId != widget.parentId ||
        oldWidget.sortBy != widget.sortBy ||
        oldWidget.sortOrder != widget.sortOrder ||
        oldWidget.api.server.id != widget.api.server.id) {
      _load();
    }
  }

  void _load() {
    final ct = (widget.collectionType ?? '').toLowerCase();
    final includeTypes = ct == 'movies'
        ? 'Movie'
        : ct == 'tvshows'
            ? 'Series'
            : 'Movie,Series';
    _future = widget.api.getLibraryItems(
      parentId: widget.parentId,
      includeItemTypes: includeTypes,
      sortBy: widget.sortBy,
      sortOrder: widget.sortOrder,
      limit: 120,
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<MediaItem>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return GridView.builder(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 118),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 132,
              childAspectRatio: 0.55,
              crossAxisSpacing: 10,
              mainAxisSpacing: 14,
            ),
            itemCount: 12,
            itemBuilder: (_, _) => const ShimmerBox(borderRadius: 13),
          );
        }
        if (snap.hasError) {
          return Center(
            child: Text(
              '${snap.error}',
              style: const TextStyle(color: VeloxColors.mutedForeground),
            ),
          );
        }
        final items = snap.data ?? const [];
        if (items.isEmpty) {
          return Center(child: Text(widget.s.emptyLibrary));
        }
        return GridView.builder(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 118),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 132,
            childAspectRatio: 0.55,
            crossAxisSpacing: 10,
            mainAxisSpacing: 14,
          ),
          itemCount: items.length,
          itemBuilder: (context, index) {
            final item = items[index];
            final imgUrl = widget.api.buildImageUrl(
              item.id,
              type: 'Primary',
              tag: item.primaryImageTag,
              maxWidth: 320,
            );
            return MediaPosterCardV141(
              item: item,
              imageUrl: imgUrl,
              headers: widget.api.authHeaders,
              onTap: () => context.push(
                '/item/${item.id}',
                extra: item.alternateItemIds,
              ),
            );
          },
        );
      },
    );
  }
}
