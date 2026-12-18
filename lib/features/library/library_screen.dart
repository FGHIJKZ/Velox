import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/api/media_server_api_v2.dart';
import '../../core/models/media_item_v2.dart';
import '../../core/providers.dart';
import '../../shared/widgets/focusable_card.dart';
import '../../shared/widgets/poster_image.dart';

final libraryViewsProvider = FutureProvider<List<MediaItem>>((ref) async {
  final api = await ref.watch(activeApiProvider.future);
  if (api == null) return const [];
  final views = await api.getViews();
  return views.where((v) {
    final ct = (v.collectionType ?? '').toLowerCase();
    return ct != 'music' && ct != 'books' && ct != 'playlists';
  }).toList();
});

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  String? _selectedViewId;
  String _sortBy = 'DateCreated';
  String _sortOrder = 'Descending';

  @override
  Widget build(BuildContext context) {
    final apiAsync = ref.watch(activeApiProvider);
    final viewsAsync = ref.watch(libraryViewsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Library'),
        actions: [
          PopupMenuButton<(String, String)>(
            tooltip: 'Sort order',
            icon: const Icon(Icons.sort_rounded),
            onSelected: (choice) {
              setState(() {
                _sortBy = choice.$1;
                _sortOrder = choice.$2;
              });
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: ('DateCreated', 'Descending'),
                child: Text('Recently Added'),
              ),
              PopupMenuItem(
                value: ('SortName', 'Ascending'),
                child: Text('Title (A-Z)'),
              ),
              PopupMenuItem(
                value: ('CommunityRating', 'Descending'),
                child: Text('Highest Rated'),
              ),
              PopupMenuItem(
                value: ('ProductionYear', 'Descending'),
                child: Text('Release Year'),
              ),
            ],
          ),
        ],
      ),
      body: apiAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (api) {
          if (api == null) {
            return Center(
              child: FilledButton(
                onPressed: () => context.go('/servers'),
                child: const Text('Connect a Server'),
              ),
            );
          }

          return viewsAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(
              child: Text(
                'Unable to load libraries: $e',
                style: const TextStyle(color: KinoColors.mutedForeground),
              ),
            ),
            data: (views) {
              if (views.isEmpty) {
                return const Center(child: Text('No media libraries found.'));
              }
              final selectedId = _selectedViewId != null &&
                      views.any((v) => v.id == _selectedViewId)
                  ? _selectedViewId!
                  : views.first.id;
              final selectedView = views.firstWhere((v) => v.id == selectedId);

              return Column(
                children: [
                  SizedBox(
                    height: 48,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: views.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (_, i) {
                        final v = views[i];
                        final selected = v.id == selectedId;
                        return ChoiceChip(
                          label: Text(v.name),
                          selected: selected,
                          selectedColor: KinoColors.accent,
                          onSelected: (_) =>
                              setState(() => _selectedViewId = v.id),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: _LibraryGrid(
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

class _LibraryGrid extends StatefulWidget {
  const _LibraryGrid({
    required this.api,
    required this.parentId,
    this.collectionType,
    required this.sortBy,
    required this.sortOrder,
  });

  final MediaServerApi api;
  final String parentId;
  final String? collectionType;
  final String sortBy;
  final String sortOrder;

  @override
  State<_LibraryGrid> createState() => _LibraryGridState();
}

class _LibraryGridState extends State<_LibraryGrid> {
  late Future<List<MediaItem>> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant _LibraryGrid oldWidget) {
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
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return Center(
            child: Text(
              'Failed to load items: ${snap.error}',
              style: const TextStyle(color: KinoColors.mutedForeground),
            ),
          );
        }
        final items = snap.data ?? const [];
        if (items.isEmpty) {
          return const Center(child: Text('Library is empty.'));
        }
        return GridView.builder(
          padding: const EdgeInsets.all(16),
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
              maxWidth: 320,
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: FocusableCard(
                    onTap: () => context.push('/item/${item.id}'),
                    child: PosterImage(
                      imageUrl: imgUrl,
                      headers: widget.api.authHeaders,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  item.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  item.displaySubtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: KinoColors.mutedForeground,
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
