import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme_v1_6_6.dart';
import '../../core/i18n/app_strings_v1_4_4.dart';
import '../../core/models/media_item_v1_4_6.dart';
import '../../core/providers.dart';
import '../../shared/widgets/media_poster_card_v1_6_0.dart';

final favoritesProviderV141 = FutureProvider<List<MediaItem>>((ref) async {
  final api = await ref.watch(activeApiProvider.future);
  if (api == null) return const [];
  return api.getFavoriteItems(limit: 120);
});

class FavoritesScreenV141 extends ConsumerStatefulWidget {
  const FavoritesScreenV141({super.key});

  @override
  ConsumerState<FavoritesScreenV141> createState() =>
      _FavoritesScreenV141State();
}

class _FavoritesScreenV141State extends ConsumerState<FavoritesScreenV141> {
  String _filter = 'All';

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProviderV144);
    final api = ref.watch(activeApiProvider).valueOrNull;
    final favsAsync = ref.watch(favoritesProviderV141);

    final filters = [
      ('All', s.all),
      ('Movie', s.movies),
      ('Series', s.series),
      ('Episode', s.episodes),
    ];

    return Scaffold(
      backgroundColor: VeloxColors.background,
      appBar: AppBar(title: Text(s.favoritesTitle)),
      body: favsAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: VeloxColors.accent),
        ),
        error: (e, _) => Center(
          child: Text(
            '$e',
            style: const TextStyle(color: VeloxColors.mutedForeground),
          ),
        ),
        data: (items) {
          final filtered = _filter == 'All'
              ? items
              : items.where((it) => it.type == _filter).toList();

          return Column(
            children: [
              SizedBox(
                height: 40,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: filters.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (_, i) {
                    final (val, label) = filters[i];
                    return ChoiceChip(
                      selected: _filter == val,
                      label: Text(label),
                      onSelected: (_) => setState(() => _filter = val),
                    );
                  },
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(28),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.favorite_border_rounded,
                                size: 48,
                                color: VeloxColors.mutedForeground,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                s.noFavoritesYet,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: VeloxColors.mutedForeground,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : RefreshIndicator(
                        color: VeloxColors.accent,
                        onRefresh: () async {
                          ref.invalidate(favoritesProviderV141);
                          await ref.read(favoritesProviderV141.future);
                        },
                        child: GridView.builder(
                          padding: const EdgeInsets.fromLTRB(14, 4, 14, 32),
                          gridDelegate:
                              const SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 132,
                            childAspectRatio: 0.55,
                            crossAxisSpacing: 10,
                            mainAxisSpacing: 14,
                          ),
                          itemCount: filtered.length,
                          itemBuilder: (context, index) {
                            final item = filtered[index];
                            final imgUrl = api?.buildImageUrl(
                              item.id,
                              type: 'Primary',
                              tag: item.primaryImageTag,
                              maxWidth: 320,
                            );
                            return MediaPosterCardV160(
                              item: item,
                              imageUrl: imgUrl,
                              headers: api?.authHeaders,
                              onTap: () => context.push(
                                '/item/${item.id}',
                                extra: item.alternateItemIds,
                              ),
                            );
                          },
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}
