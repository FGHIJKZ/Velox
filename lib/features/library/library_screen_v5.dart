import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme_v4.dart';
import '../../core/api/media_server_api_v4.dart';
import '../../core/i18n/app_strings_v5.dart';
import '../../core/models/media_item_v4.dart';
import '../../core/providers.dart';
import '../../shared/widgets/focusable_card.dart';
import '../../shared/widgets/glass_components_v3.dart';
import '../../shared/widgets/poster_image.dart';

final libraryViewsProviderV5 = FutureProvider<List<MediaItem>>((ref) async {
  final api = await ref.watch(activeApiProvider.future);
  if (api == null) return const [];
  final views = await api.getViews();
  return views.where((v) {
    final ct = (v.collectionType ?? '').toLowerCase();
    return ct != 'music' && ct != 'books' && ct != 'playlists';
  }).toList();
});

class LibraryScreenV5 extends ConsumerStatefulWidget {
  const LibraryScreenV5({super.key});

  @override
  ConsumerState<LibraryScreenV5> createState() => _LibraryScreenV5State();
}

class _LibraryScreenV5State extends ConsumerState<LibraryScreenV5> {
  String? _selectedViewId;
  String _sortBy = 'DateCreated';
  String _sortOrder = 'Descending';

  String _sortLabel(AppStrings s) {
    switch (_sortBy) {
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
    final s = ref.watch(appStringsProviderV5);
    final apiAsync = ref.watch(activeApiProvider);
    final viewsAsync = ref.watch(libraryViewsProviderV5);

    return Scaffold(
      backgroundColor: VeloxColors.background,
      appBar: AppBar(
        title: Text(s.navLibrary),
        actions: [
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
                  value: const ('SortName', 'Ascending'),
                  child: Text(s.sortTitle),
                ),
                PopupMenuItem(
                  value: const ('CommunityRating', 'Descending'),
                  child: Text(s.sortRating),
                ),
                PopupMenuItem(
                  value: const ('ProductionYear', 'Descending'),
                  child: Text(s.sortYear),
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
                    height: 44,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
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
                              horizontal: 16,
                              vertical: 10,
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
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: _LibraryGridV5(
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

class _LibraryGridV5 extends StatefulWidget {
  const _LibraryGridV5({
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
  State<_LibraryGridV5> createState() => _LibraryGridV5State();
}

class _LibraryGridV5State extends State<_LibraryGridV5> {
  late Future<List<MediaItem>> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant _LibraryGridV5 oldWidget) {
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
      limit: 100,
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<MediaItem>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return GridView.builder(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 114),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 155,
              childAspectRatio: 0.58,
              crossAxisSpacing: 12,
              mainAxisSpacing: 16,
            ),
            itemCount: 12,
            itemBuilder: (_, _) => const ShimmerBox(borderRadius: 16),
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
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 114),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 155,
            childAspectRatio: 0.56,
            crossAxisSpacing: 12,
            mainAxisSpacing: 16,
          ),
          itemCount: items.length,
          itemBuilder: (context, index) {
            final item = items[index];
            final imgUrl = widget.api.buildImageUrl(
              item.id,
              type: 'Primary',
              tag: item.primaryImageTag,
              maxWidth: 340,
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: FocusableCard(
                    borderRadius: 16,
                    onTap: () => context.push('/item/${item.id}'),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        PosterImage(
                          imageUrl: imgUrl,
                          headers: widget.api.authHeaders,
                        ),
                        if (item.communityRating != null)
                          Positioned(
                            top: 7,
                            right: 7,
                            child: RatingPill(rating: item.communityRating!),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  item.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  item.productionYear?.toString() ?? item.type,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: VeloxColors.mutedForeground,
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
