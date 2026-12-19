import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme_v4.dart';
import '../../core/i18n/app_strings_v5.dart';
import '../../core/models/media_item_v4.dart';
import '../../core/providers.dart';
import '../../shared/widgets/focusable_card.dart';
import '../../shared/widgets/glass_components_v3.dart';
import '../../shared/widgets/poster_image.dart';

class SearchScreenV5 extends ConsumerStatefulWidget {
  const SearchScreenV5({super.key});

  @override
  ConsumerState<SearchScreenV5> createState() => _SearchScreenV5State();
}

class _SearchScreenV5State extends ConsumerState<SearchScreenV5> {
  final _ctrl = TextEditingController();
  Timer? _debounce;
  List<MediaItem> _results = const [];
  String _typeFilter = 'All';
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => _runSearch(value));
  }

  Future<void> _runSearch(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      if (mounted) {
        setState(() {
          _results = const [];
          _loading = false;
          _error = null;
        });
      }
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final api = await ref.read(activeApiProvider.future);
      if (api == null) {
        setState(() {
          _error = 'No active server connected.';
          _loading = false;
        });
        return;
      }
      final items = await api.searchItems(trimmed);
      if (mounted) {
        setState(() {
          _results = items;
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

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProviderV5);
    final api = ref.watch(activeApiProvider).valueOrNull;

    final filtered = _typeFilter == 'All'
        ? _results
        : _results.where((r) => r.type == _typeFilter).toList();

    final filterOptions = [
      ('All', s.all),
      ('Movie', s.movies),
      ('Series', s.series),
      ('Episode', s.episodes),
    ];

    return Scaffold(
      backgroundColor: VeloxColors.background,
      appBar: AppBar(title: Text(s.navSearch)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: TextField(
              controller: _ctrl,
              onChanged: _onChanged,
              onSubmitted: _runSearch,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: s.searchHint,
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: VeloxColors.mutedForeground,
                ),
                suffixIcon: _ctrl.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded),
                        onPressed: () {
                          _ctrl.clear();
                          _runSearch('');
                        },
                      )
                    : null,
              ),
            ),
          ),
          if (_results.isNotEmpty)
            SizedBox(
              height: 38,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: filterOptions.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final (value, label) = filterOptions[i];
                  final selected = _typeFilter == value;
                  return GestureDetector(
                    onTap: () => setState(() => _typeFilter = value),
                    child: PillTag(
                      label: label,
                      color:
                          selected ? VeloxColors.accent : VeloxColors.surface,
                      textColor: selected
                          ? Colors.white
                          : VeloxColors.mutedForeground,
                    ),
                  );
                },
              ),
            ),
          if (_results.isNotEmpty) const SizedBox(height: 10),
          if (_loading)
            const Expanded(
              child: Center(
                child: CircularProgressIndicator(color: VeloxColors.accent),
              ),
            )
          else if (_error != null)
            Expanded(
              child: Center(
                child: Text(
                  _error!,
                  style: const TextStyle(color: VeloxColors.destructive),
                ),
              ),
            )
          else if (filtered.isEmpty)
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 68,
                        height: 68,
                        decoration: BoxDecoration(
                          color: VeloxColors.surface,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: VeloxColors.glassBorder),
                        ),
                        child: Icon(
                          Icons.search_rounded,
                          size: 34,
                          color: VeloxColors.mutedForeground
                              .withValues(alpha: 0.6),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        _ctrl.text.trim().isEmpty
                            ? s.searchPrompt
                            : s.noMatches,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: VeloxColors.mutedForeground,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 114),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 155,
                  childAspectRatio: 0.56,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 16,
                ),
                itemCount: filtered.length,
                itemBuilder: (context, index) {
                  final item = filtered[index];
                  final imgUrl = api?.buildImageUrl(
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
                                headers: api?.authHeaders,
                              ),
                              Positioned(
                                top: 7,
                                left: 7,
                                child: PillTag(
                                  label: item.type,
                                  color: Colors.black.withValues(alpha: 0.68),
                                ),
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
                        item.productionYear?.toString() ?? '',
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
              ),
            ),
        ],
      ),
    );
  }
}
