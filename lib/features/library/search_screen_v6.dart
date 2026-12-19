import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme_v7.dart';
import '../../core/api/media_server_api_v7.dart';
import '../../core/i18n/app_strings_v7.dart';
import '../../core/models/media_item_v6.dart';
import '../../core/providers.dart';
import '../../shared/widgets/focusable_card.dart';
import '../../shared/widgets/glass_components_v3.dart';
import '../../shared/widgets/poster_image.dart';

class _ServerHit {
  const _ServerHit({required this.api, required this.item});

  final MediaServerApi api;
  final MediaItem item;
}

class _CrossServerGroup {
  _CrossServerGroup({required this.primary, required this.hits});

  final _ServerHit primary;
  final List<_ServerHit> hits;

  MediaItem get item => primary.item;
  MediaServerApi get api => primary.api;
}

class SearchScreenV6 extends ConsumerStatefulWidget {
  const SearchScreenV6({super.key});

  @override
  ConsumerState<SearchScreenV6> createState() => _SearchScreenV6State();
}

class _SearchScreenV6State extends ConsumerState<SearchScreenV6> {
  final _ctrl = TextEditingController();
  Timer? _debounce;
  List<_CrossServerGroup> _groups = const [];
  List<String> _history = const [];
  String _typeFilter = 'All';
  bool _searchAllServers = true;
  bool _loading = false;
  int _searchingServerCount = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    try {
      final list = await ref.read(appDatabaseProvider).getSearchHistory();
      if (mounted) setState(() => _history = list);
    } catch (_) {}
  }

  Future<void> _saveHistory(String query) async {
    try {
      await ref.read(appDatabaseProvider).addSearchHistory(query);
      await _loadHistory();
    } catch (_) {}
  }

  Future<void> _deleteHistoryItem(String query) async {
    try {
      await ref.read(appDatabaseProvider).deleteSearchHistoryItem(query);
      await _loadHistory();
    } catch (_) {}
  }

  Future<void> _clearHistory() async {
    try {
      await ref.read(appDatabaseProvider).clearSearchHistory();
      if (mounted) setState(() => _history = const []);
    } catch (_) {}
  }

  void _onChanged(String value) {
    setState(() {}); // refresh clear icon
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 380), () {
      _runSearch(value, recordHistory: false);
    });
  }

  Future<void> _runSearch(String query, {bool recordHistory = true}) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      if (mounted) {
        setState(() {
          _groups = const [];
          _loading = false;
          _error = null;
        });
      }
      return;
    }

    if (recordHistory) {
      unawaited(_saveHistory(trimmed));
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final apis = _searchAllServers
          ? await ref.read(allServerApisProviderV6.future)
          : [?await ref.read(activeApiProvider.future)];

      if (apis.isEmpty) {
        if (mounted) {
          setState(() {
            _error = 'No active server connected.';
            _loading = false;
          });
        }
        return;
      }

      if (mounted) setState(() => _searchingServerCount = apis.length);

      final perServerHits = await Future.wait(
        apis.map((api) async {
          try {
            final items = await api.searchItems(trimmed);
            return items.map((it) => _ServerHit(api: api, item: it)).toList();
          } catch (_) {
            return <_ServerHit>[];
          }
        }),
      );

      final grouped = <String, List<_ServerHit>>{};
      for (final serverList in perServerHits) {
        for (final hit in serverList) {
          final normTitle = hit.item.name.trim().toLowerCase();
          final yearKey = hit.item.effectiveYear?.toString() ?? '';
          final key = '$normTitle|$yearKey|${hit.item.type}';
          final bucket = grouped.putIfAbsent(key, () => []);
          if (!bucket.any((b) => b.api.server.id == hit.api.server.id)) {
            bucket.add(hit);
          }
        }
      }

      final groups = grouped.values
          .map((hits) => _CrossServerGroup(primary: hits.first, hits: hits))
          .toList()
        ..sort((a, b) => b.hits.length.compareTo(a.hits.length));

      if (mounted) {
        setState(() {
          _groups = groups;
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

  Future<void> _openHit(_ServerHit hit) async {
    final activeId = ref.read(serversProvider).valueOrNull?.activeServer?.id;
    if (hit.api.server.id != activeId) {
      await ref.read(serversProvider.notifier).switchServer(hit.api.server.id);
    }
    if (mounted) {
      unawaited(context.push('/item/${hit.item.id}'));
    }
  }

  Future<void> _onGroupTap(_CrossServerGroup group, AppStrings s) async {
    if (_ctrl.text.trim().isNotEmpty) {
      unawaited(_saveHistory(_ctrl.text.trim()));
    }
    if (group.hits.length == 1) {
      await _openHit(group.hits.first);
      return;
    }

    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: VeloxColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              group.item.name,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              s.chooseServerToOpen,
              style: const TextStyle(
                fontSize: 12.5,
                color: VeloxColors.mutedForeground,
              ),
            ),
            const SizedBox(height: 12),
            for (final hit in group.hits)
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                leading: const Icon(Icons.dns_rounded, color: VeloxColors.accent),
                title: Text(
                  hit.api.server.name,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  '${hit.api.server.serverType.label} โ€ข ${hit.item.yearOrTypeLabel}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: VeloxColors.mutedForeground,
                  ),
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _openHit(hit);
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProviderV7);
    final serverCount =
        ref.watch(serversProvider).valueOrNull?.servers.length ?? 0;

    final filtered = _typeFilter == 'All'
        ? _groups
        : _groups.where((g) => g.item.type == _typeFilter).toList();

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
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              controller: _ctrl,
              onChanged: _onChanged,
              onSubmitted: (v) => _runSearch(v, recordHistory: true),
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
                          _runSearch('', recordHistory: false);
                        },
                      )
                    : null,
              ),
            ),
          ),

          // Cross-server scope toggle (when >1 server exists)
          if (serverCount > 1)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Row(
                children: [
                  ChoiceChip(
                    selected: _searchAllServers,
                    label: Text('${s.allServers} ($serverCount)'),
                    onSelected: (_) {
                      if (_searchAllServers) return;
                      setState(() => _searchAllServers = true);
                      if (_ctrl.text.trim().isNotEmpty) {
                        _runSearch(_ctrl.text, recordHistory: false);
                      }
                    },
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    selected: !_searchAllServers,
                    label: Text(s.activeServerOnly),
                    onSelected: (_) {
                      if (!_searchAllServers) return;
                      setState(() => _searchAllServers = false);
                      if (_ctrl.text.trim().isNotEmpty) {
                        _runSearch(_ctrl.text, recordHistory: false);
                      }
                    },
                  ),
                ],
              ),
            ),

          if (_groups.isNotEmpty) ...[
            SizedBox(
              height: 36,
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
            const SizedBox(height: 10),
          ],

          if (_loading)
            Expanded(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircularProgressIndicator(color: VeloxColors.accent),
                    if (_searchingServerCount > 1) ...[
                      const SizedBox(height: 12),
                      Text(
                        s.searchingAcrossServers(_searchingServerCount),
                        style: const TextStyle(
                          color: VeloxColors.mutedForeground,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ],
                ),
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
          else if (_ctrl.text.trim().isEmpty)
            Expanded(child: _buildEmptyWithHistory(s))
          else if (filtered.isEmpty)
            Expanded(
              child: Center(
                child: Text(
                  s.noMatches,
                  style: const TextStyle(color: VeloxColors.mutedForeground),
                ),
              ),
            )
          else
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 118),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 162,
                  childAspectRatio: 0.51,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 16,
                ),
                itemCount: filtered.length,
                itemBuilder: (context, index) {
                  final group = filtered[index];
                  final item = group.item;
                  final imgUrl = group.api.buildImageUrl(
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
                          onTap: () => _onGroupTap(group, s),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              PosterImage(
                                imageUrl: imgUrl,
                                headers: group.api.authHeaders,
                              ),
                              Positioned(
                                top: 7,
                                left: 7,
                                child: PillTag(
                                  label: group.hits.length > 1
                                      ? s.availableOnServers(group.hits.length)
                                      : group.api.server.name,
                                  color: group.hits.length > 1
                                      ? VeloxColors.accent
                                      : Colors.black.withValues(alpha: 0.72),
                                ),
                              ),
                              if (item.communityRating != null)
                                Positioned(
                                  top: 7,
                                  right: 7,
                                  child:
                                      RatingPill(rating: item.communityRating!),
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
                        item.yearOrTypeLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: VeloxColors.mutedForeground,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        children: [
                          for (final hit in group.hits.take(2))
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: VeloxColors.elevated,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                hit.api.server.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: VeloxColors.mutedForeground,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          if (group.hits.length > 2)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: VeloxColors.accent.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '+${group.hits.length - 2}',
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: VeloxColors.accent,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                        ],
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

  Widget _buildEmptyWithHistory(AppStrings s) {
    if (_history.isEmpty) {
      return Center(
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
                  color: VeloxColors.mutedForeground.withValues(alpha: 0.6),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                s.searchPrompt,
                textAlign: TextAlign.center,
                style: const TextStyle(color: VeloxColors.mutedForeground),
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 118),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              s.searchHistory,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: VeloxColors.mutedForeground,
              ),
            ),
            TextButton(
              onPressed: _clearHistory,
              child: Text(s.clearHistory),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final q in _history)
              InputChip(
                backgroundColor: VeloxColors.surface,
                side: const BorderSide(color: VeloxColors.glassBorder),
                avatar: const Icon(
                  Icons.history_rounded,
                  size: 16,
                  color: VeloxColors.mutedForeground,
                ),
                label: Text(q),
                onPressed: () {
                  _ctrl.text = q;
                  _ctrl.selection = TextSelection.fromPosition(
                    TextPosition(offset: q.length),
                  );
                  _runSearch(q, recordHistory: true);
                },
                onDeleted: () => _deleteHistoryItem(q),
              ),
          ],
        ),
      ],
    );
  }
}
