import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme_v1_6_6.dart';
import '../../core/api/media_server_api_v1_7_0.dart';
import '../../core/i18n/app_strings_v1_4_4.dart';
import '../../core/models/media_item_v1_4_6.dart';
import '../../core/providers.dart';
import '../../shared/widgets/focusable_card.dart';
import '../../shared/widgets/glass_components_v3.dart';
import '../../shared/widgets/media_poster_card_v1_6_0.dart';
import '../../shared/widgets/poster_image.dart';
import '../../shared/widgets/tactile_press_v1_4_8.dart';

enum _LibSubTab { all, resume, recent, genres, favorites }

enum _LibViewStyle { poster, backdrop }

final libraryViewsProviderV170 = FutureProvider<List<MediaItem>>((ref) async {
  final api = await ref.watch(activeApiProvider.future);
  if (api == null) return const [];
  final views = await api.getViews();
  return views.where((v) {
    final ct = (v.collectionType ?? '').toLowerCase();
    return ct != 'music' && ct != 'books' && ct != 'playlists';
  }).toList();
});

class LibraryScreenV170 extends ConsumerStatefulWidget {
  const LibraryScreenV170({super.key, this.initialViewId, this.initialGenre});

  final String? initialViewId;
  final String? initialGenre;

  @override
  ConsumerState<LibraryScreenV170> createState() => _LibraryScreenV170State();
}

class _LibraryScreenV170State extends ConsumerState<LibraryScreenV170> {
  String? _selectedViewId;
  _LibSubTab _subTab = _LibSubTab.all;
  _LibViewStyle _viewStyle = _LibViewStyle.poster;
  String _sortBy = 'DateCreated';
  String _sortOrder = 'Descending';
  String? _selectedGenreId;
  String? _selectedGenreName;
  final Set<String> _filterGenreIds = {};
  final Map<String, String> _filterGenreNames = {};
  String? _selectedAudioLang;
  String? _selectedSubLang;
  String? _selectedAudioCodec;
  bool _only4k = false;
  bool _onlyHdr = false;
  bool _onlyUnplayed = false;

  @override
  void initState() {
    super.initState();
    _selectedViewId = widget.initialViewId;
    if (widget.initialGenre != null && widget.initialGenre!.trim().isNotEmpty) {
      _selectedGenreName = widget.initialGenre!.trim();
    }
  }

  @override
  void didUpdateWidget(covariant LibraryScreenV170 oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialViewId != null &&
        widget.initialViewId != oldWidget.initialViewId) {
      _selectedViewId = widget.initialViewId;
      _selectedGenreId = null;
      _selectedGenreName = null;
    }
    if (widget.initialGenre != null &&
        widget.initialGenre != oldWidget.initialGenre &&
        widget.initialGenre!.trim().isNotEmpty) {
      _selectedGenreId = null;
      _selectedGenreName = widget.initialGenre!.trim();
    }
  }

  String _sortLabel(AppStrings s) {
    switch (_sortBy) {
      case 'DateLastContentAdded,DateCreated':
        return s.sortUpdated;
      case 'PlayCount,CommunityRating':
        return s.sortPopular;
      case 'CommunityRating':
        return s.sortRating;
      case 'SortName':
        return s.sortTitle;
      case 'ProductionYear':
        return s.sortYear;
      case 'DatePlayed':
        return s.sortLastPlayed;
      case 'Random':
        return s.sortRandom;
      default:
        return s.sortRecent;
    }
  }

  void _openStyleSheet(AppStrings s) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: VeloxColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              s.viewStyleTitle,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              title: Text(s.stylePoster),
              trailing: _viewStyle == _LibViewStyle.poster
                  ? const Icon(Icons.check_rounded, color: VeloxColors.accent)
                  : null,
              onTap: () {
                setState(() => _viewStyle = _LibViewStyle.poster);
                Navigator.pop(ctx);
              },
            ),
            ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              title: Text(s.styleBackdrop),
              trailing: _viewStyle == _LibViewStyle.backdrop
                  ? const Icon(Icons.check_rounded, color: VeloxColors.accent)
                  : null,
              onTap: () {
                setState(() => _viewStyle = _LibViewStyle.backdrop);
                Navigator.pop(ctx);
              },
            ),
          ],
        ),
      ),
    );
  }

  static const _presetAudioLangs = <(String code, String th, String en)>[
    ('tha', 'ไทย', 'Thai'),
    ('eng', 'อังกฤษ', 'English'),
    ('zho', 'จีน', 'Chinese'),
    ('jpn', 'ญี่ปุ่น', 'Japanese'),
    ('kor', 'เกาหลี', 'Korean'),
  ];

  static const _presetAudioCodecs = <(String code, String label)>[
    ('aac', 'AAC'),
    ('ac3', 'AC3 / Dolby'),
    ('eac3', 'EAC3 / DD+'),
    ('truehd', 'TrueHD'),
    ('dts', 'DTS'),
    ('flac', 'FLAC'),
  ];

  String _audioLangLabel(String code, bool isThai) {
    final lc = code.toLowerCase();
    for (final p in _presetAudioLangs) {
      if (p.$1 == lc) return isThai ? p.$2 : p.$3;
    }
    return code.toUpperCase();
  }

  Future<void> _openAudioFilterSheet(
    MediaServerApi api,
    String parentId,
    AppStrings s,
  ) async {
    final res = await Future.wait<dynamic>([
      api.getLibraryAudioFilters(parentId: parentId),
      api.getGenres(parentId: parentId).catchError((_) => const <MediaItem>[]),
    ]);
    final serverFilters =
        res[0] as ({List<String> languages, List<String> codecs});
    final genresList = res[1] as List<MediaItem>;
    if (!mounted) return;
    final extraLangs = serverFilters.languages
        .where((l) => !_presetAudioLangs.any((p) => p.$1 == l))
        .take(12)
        .toList();

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: VeloxColors.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.graphic_eq_rounded,
                    color: VeloxColors.indigoGlow,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      s.isThai ? 'ตัวกรองคลังสื่อ' : 'Library Filters',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (_filterGenreIds.isNotEmpty || _selectedAudioLang != null ||
                      _selectedSubLang != null ||
                      _selectedAudioCodec != null ||
                      _only4k ||
                      _onlyHdr ||
                      _onlyUnplayed)
                    TextButton(
                      onPressed: () {
                        setState(() {
                          _filterGenreIds.clear();
                          _filterGenreNames.clear();
                          _selectedAudioLang = null;
                          _selectedSubLang = null;
                          _selectedAudioCodec = null;
                          _only4k = false;
                          _onlyHdr = false;
                          _onlyUnplayed = false;
                        });
                        Navigator.pop(ctx);
                      },
                      child: Text(s.isThai ? 'ล้างทั้งหมด' : 'Reset'),
                    ),
                ],
              ),
              if (genresList.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(
                  s.isThai ? 'แนวหนัง / ประเภท' : 'Genres',
                  style: const TextStyle(
                    color: VeloxColors.mutedForeground,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final g in genresList.take(24))
                      FilterChip(
                        label: Text(g.name),
                        selected: _filterGenreIds.contains(g.id),
                        onSelected: (sel) {
                          setState(() {
                            if (sel) {
                              _filterGenreIds.add(g.id);
                              _filterGenreNames[g.id] = g.name;
                            } else {
                              _filterGenreIds.remove(g.id);
                              _filterGenreNames.remove(g.id);
                            }
                          });
                          setModal(() {});
                        },
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 14),
              Text(
                s.isThai ? 'ภาษาเสียง' : 'Audio Language',
                style: const TextStyle(
                  color: VeloxColors.mutedForeground,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    label: Text(s.all),
                    selected: _selectedAudioLang == null,
                    onSelected: (_) {
                      setState(() => _selectedAudioLang = null);
                      setModal(() {});
                    },
                  ),
                  for (final p in _presetAudioLangs)
                    ChoiceChip(
                      label: Text(s.isThai ? p.$2 : p.$3),
                      selected: _selectedAudioLang == p.$1,
                      onSelected: (_) {
                        setState(() {
                          _selectedAudioLang =
                              _selectedAudioLang == p.$1 ? null : p.$1;
                        });
                        setModal(() {});
                      },
                    ),
                  for (final extra in extraLangs)
                    ChoiceChip(
                      label: Text(extra.toUpperCase()),
                      selected: _selectedAudioLang == extra,
                      onSelected: (_) {
                        setState(() {
                          _selectedAudioLang =
                              _selectedAudioLang == extra ? null : extra;
                        });
                        setModal(() {});
                      },
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                s.isThai ? 'ภาษาซับไตเติล' : 'Subtitle Language',
                style: const TextStyle(
                  color: VeloxColors.mutedForeground,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    label: Text(s.all),
                    selected: _selectedSubLang == null,
                    onSelected: (_) {
                      setState(() => _selectedSubLang = null);
                      setModal(() {});
                    },
                  ),
                  for (final p in _presetAudioLangs)
                    ChoiceChip(
                      label: Text(s.isThai ? p.$2 : p.$3),
                      selected: _selectedSubLang == p.$1,
                      onSelected: (_) {
                        setState(() {
                          _selectedSubLang =
                              _selectedSubLang == p.$1 ? null : p.$1;
                        });
                        setModal(() {});
                      },
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                s.isThai ? 'คุณภาพ & สถานะ' : 'Quality & Status',
                style: const TextStyle(
                  color: VeloxColors.mutedForeground,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilterChip(
                    label: const Text('4K UHD'),
                    selected: _only4k,
                    onSelected: (v) {
                      setState(() => _only4k = v);
                      setModal(() {});
                    },
                  ),
                  FilterChip(
                    label: const Text('HDR / DV'),
                    selected: _onlyHdr,
                    onSelected: (v) {
                      setState(() => _onlyHdr = v);
                      setModal(() {});
                    },
                  ),
                  FilterChip(
                    label: Text(s.isThai ? 'ยังไม่เคยดู' : 'Unplayed'),
                    selected: _onlyUnplayed,
                    onSelected: (v) {
                      setState(() => _onlyUnplayed = v);
                      setModal(() {});
                    },
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                s.isThai ? 'รูปแบบเสียง (Codec)' : 'Audio Codec',
                style: const TextStyle(
                  color: VeloxColors.mutedForeground,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    label: Text(s.all),
                    selected: _selectedAudioCodec == null,
                    onSelected: (_) {
                      setState(() => _selectedAudioCodec = null);
                      setModal(() {});
                    },
                  ),
                  for (final c in _presetAudioCodecs)
                    ChoiceChip(
                      label: Text(c.$2),
                      selected: _selectedAudioCodec == c.$1,
                      onSelected: (_) {
                        setState(() {
                          _selectedAudioCodec =
                              _selectedAudioCodec == c.$1 ? null : c.$1;
                        });
                        setModal(() {});
                      },
                    ),
                ],
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(s.isThai ? 'ตกลง' : 'Apply'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openSortSheet(AppStrings s) {
    final options = [
      ('DateCreated', 'Descending', s.sortRecent),
      ('DateLastContentAdded,DateCreated', 'Descending', s.sortUpdated),
      ('CommunityRating', 'Descending', s.sortRating),
      ('SortName', 'Ascending', s.sortTitle),
      ('ProductionYear', 'Descending', s.sortYear),
      ('PlayCount,CommunityRating', 'Descending', s.sortPopular),
      ('DatePlayed', 'Descending', s.sortLastPlayed),
      ('Random', 'Descending', s.sortRandom),
    ];

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: VeloxColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(12, 14, 12, 24),
        children: [
          for (final (sortVal, defaultOrder, label) in options)
            ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              title: Text(
                label,
                style: TextStyle(
                  fontWeight:
                      _sortBy == sortVal ? FontWeight.w800 : FontWeight.w500,
                  color: _sortBy == sortVal
                      ? VeloxColors.indigoGlow
                      : VeloxColors.foreground,
                ),
              ),
              trailing: _sortBy == sortVal
                  ? Icon(
                      _sortOrder == 'Ascending'
                          ? Icons.arrow_upward_rounded
                          : Icons.arrow_downward_rounded,
                      size: 18,
                      color: VeloxColors.accent,
                    )
                  : null,
              onTap: () {
                setState(() {
                  if (_sortBy == sortVal) {
                    _sortOrder = _sortOrder == 'Descending'
                        ? 'Ascending'
                        : 'Descending';
                  } else {
                    _sortBy = sortVal;
                    _sortOrder = defaultOrder;
                  }
                });
                Navigator.pop(ctx);
              },
            ),
        ],
      ),
    );
  }

  Future<void> _openRandom(
    MediaServerApi api,
    MediaItem selectedView,
  ) async {
    HapticFeedback.lightImpact();
    final ct = (selectedView.collectionType ?? '').toLowerCase();
    final types = ct == 'movies'
        ? 'Movie'
        : ct == 'tvshows'
            ? 'Series'
            : 'Movie,Series';
    final picked = await api.getRandomItem(
      parentId: selectedView.id,
      includeItemTypes: types,
    );
    if (picked != null && mounted) {
      await context.push('/item/${picked.id}', extra: picked.alternateItemIds);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProviderV144);
    final apiAsync = ref.watch(activeApiProvider);
    final viewsAsync = ref.watch(libraryViewsProviderV170);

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

              final subTabs = [
                (_LibSubTab.all, s.all),
                (_LibSubTab.resume, s.tabResume),
                (_LibSubTab.recent, s.tabRecent),
                (_LibSubTab.genres, s.tabGenres),
                (_LibSubTab.favorites, s.tabFavorites),
              ];

              return Column(
                children: [
                  // Library chips
                  SizedBox(
                    height: 38,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      itemCount: views.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (_, i) {
                        final v = views[i];
                        final selected = v.id == selectedId;
                        return TactilePress(
                          onTap: () => setState(() {
                            _selectedViewId = v.id;
                            _selectedGenreId = null;
                            _selectedGenreName = null;
                          }),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 7,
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
                  const SizedBox(height: 8),
                  // Sub-tabs row (All / Resume / Recent / Genres / Favorites)
                  SizedBox(
                    height: 36,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      itemCount: subTabs.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 18),
                      itemBuilder: (_, i) {
                        final (tab, label) = subTabs[i];
                        final active = _subTab == tab;
                        return TactilePress(
                          onTap: () => setState(() {
                            _subTab = tab;
                            if (tab != _LibSubTab.genres) {
                              _selectedGenreId = null;
                              _selectedGenreName = null;
                            }
                          }),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                label,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: active
                                      ? FontWeight.w800
                                      : FontWeight.w500,
                                  color: active
                                      ? VeloxColors.foreground
                                      : VeloxColors.mutedForeground,
                                ),
                              ),
                              const SizedBox(height: 5),
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                height: 2.5,
                                width: active ? 26 : 0,
                                decoration: BoxDecoration(
                                  color: VeloxColors.accent,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  if (_selectedGenreName != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 6, 14, 2),
                      child: Row(
                        children: [
                          InputChip(
                            label: Text(_selectedGenreName!),
                            onDeleted: () => setState(() {
                              _selectedGenreId = null;
                              _selectedGenreName = null;
                            }),
                          ),
                        ],
                      ),
                    ),
                  Expanded(
                    child: _subTab == _LibSubTab.genres &&
                            _selectedGenreId == null
                        ? _GenresGridV143(
                            api: api,
                            parentId: selectedView.id,
                            onSelectGenre: (id, name) => setState(() {
                              _selectedGenreId = id;
                              _selectedGenreName = name;
                            }),
                          )
                        : _PagedLibraryGridV161(
                            s: s,
                            api: api,
                            parentId: selectedView.id,
                            collectionType: selectedView.collectionType,
                            subTab: _subTab,
                            viewStyle: _viewStyle,
                            genreId: [
                              if (_selectedGenreId != null && _selectedGenreId!.isNotEmpty)
                                _selectedGenreId!,
                              ..._filterGenreIds,
                            ].join(','),
                            sortBy: _subTab == _LibSubTab.recent
                                ? 'DateCreated'
                                : _sortBy,
                            sortOrder: _subTab == _LibSubTab.recent
                                ? 'Descending'
                                : _sortOrder,
                            audioLang: _selectedAudioLang,
                            subLang: _selectedSubLang,
                            audioCodec: _selectedAudioCodec,
                            only4k: _only4k,
                            onlyHdr: _onlyHdr,
                            onlyUnplayed: _onlyUnplayed,
                            audioFilterSummary: [
                              for (final gid in _filterGenreIds)
                                if (_filterGenreNames[gid] != null)
                                  _filterGenreNames[gid]!,
                              if (_selectedAudioLang != null)
                                '${s.isThai ? 'เสียง' : 'Audio'} ${_audioLangLabel(_selectedAudioLang!, s.isThai)}',
                              if (_selectedSubLang != null)
                                '${s.isThai ? 'ซับ' : 'Sub'} ${_audioLangLabel(_selectedSubLang!, s.isThai)}',
                              if (_only4k) '4K',
                              if (_onlyHdr) 'HDR',
                              if (_onlyUnplayed) (s.isThai ? 'ยังไม่ดู' : 'Unplayed'),
                              if (_selectedAudioCodec != null)
                                _selectedAudioCodec!.toUpperCase(),
                            ].join(' · '),
                            onClearAudioFilter: () => setState(() {
                              _filterGenreIds.clear();
                              _filterGenreNames.clear();
                              _selectedAudioLang = null;
                              _selectedSubLang = null;
                              _selectedAudioCodec = null;
                              _only4k = false;
                              _onlyHdr = false;
                              _onlyUnplayed = false;
                            }),
                            sortLabel: _sortLabel(s),
                            onShuffle: () => _openRandom(api, selectedView),
                            onOpenStyle: () => _openStyleSheet(s),
                            onOpenFilter: () =>
                                _openAudioFilterSheet(api, selectedId, s),
                            onOpenSort: () => _openSortSheet(s),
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

class _GenresGridV143 extends StatefulWidget {
  const _GenresGridV143({
    required this.api,
    required this.parentId,
    required this.onSelectGenre,
  });

  final MediaServerApi api;
  final String parentId;
  final void Function(String id, String name) onSelectGenre;

  @override
  State<_GenresGridV143> createState() => _GenresGridV143State();
}

class _GenresGridV143State extends State<_GenresGridV143> {
  late Future<List<MediaItem>> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.api.getGenres(parentId: widget.parentId);
  }

  @override
  void didUpdateWidget(covariant _GenresGridV143 oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.parentId != widget.parentId) {
      _future = widget.api.getGenres(parentId: widget.parentId);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<MediaItem>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: VeloxColors.accent),
          );
        }
        final genres = snap.data ?? const [];
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 118),
          child: Wrap(
            spacing: 8,
            runSpacing: 10,
            children: [
              for (final g in genres)
                TactilePress(
                  onTap: () => widget.onSelectGenre(g.id, g.name),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: VeloxColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: VeloxColors.glassBorder),
                    ),
                    child: Text(
                      g.name,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _PagedLibraryGridV161 extends StatefulWidget {
  const _PagedLibraryGridV161({
    required this.s,
    required this.api,
    required this.parentId,
    this.collectionType,
    required this.subTab,
    required this.viewStyle,
    this.genreId,
    this.audioLang,
    this.subLang,
    this.audioCodec,
    this.only4k = false,
    this.onlyHdr = false,
    this.onlyUnplayed = false,
    required this.audioFilterSummary,
    required this.onClearAudioFilter,
    required this.sortBy,
    required this.sortOrder,
    required this.sortLabel,
    required this.onShuffle,
    required this.onOpenStyle,
    required this.onOpenFilter,
    required this.onOpenSort,
  });

  final AppStrings s;
  final MediaServerApi api;
  final String parentId;
  final String? collectionType;
  final _LibSubTab subTab;
  final _LibViewStyle viewStyle;
  final String? genreId;
  final String? audioLang;
  final String? subLang;
  final String? audioCodec;
  final bool only4k;
  final bool onlyHdr;
  final bool onlyUnplayed;
  final String audioFilterSummary;
  final VoidCallback onClearAudioFilter;
  final String sortBy;
  final String sortOrder;
  final String sortLabel;
  final VoidCallback onShuffle;
  final VoidCallback onOpenStyle;
  final VoidCallback onOpenFilter;
  final VoidCallback onOpenSort;

  @override
  State<_PagedLibraryGridV161> createState() => _PagedLibraryGridV161State();
}

class _PagedLibraryGridV161State extends State<_PagedLibraryGridV161> {
  static const _pageSize = 60;
  final _scrollCtrl = ScrollController();

  List<MediaItem> _items = const [];
  int _totalCount = 0;
  int _nextStartIndex = 0;
  bool _initialLoading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
    _resetAndLoad();
  }

  @override
  void dispose() {
    _scrollCtrl.removeListener(_onScroll);
    _scrollCtrl.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant _PagedLibraryGridV161 oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.parentId != widget.parentId ||
        oldWidget.subTab != widget.subTab ||
        oldWidget.genreId != widget.genreId ||
        oldWidget.audioLang != widget.audioLang ||
        oldWidget.subLang != widget.subLang ||
        oldWidget.audioCodec != widget.audioCodec ||
        oldWidget.only4k != widget.only4k ||
        oldWidget.onlyHdr != widget.onlyHdr ||
        oldWidget.onlyUnplayed != widget.onlyUnplayed ||
        oldWidget.sortBy != widget.sortBy ||
        oldWidget.sortOrder != widget.sortOrder ||
        oldWidget.api.server.id != widget.api.server.id) {
      _resetAndLoad();
    }
  }

  void _onScroll() {
    if (_loadingMore || !_hasMore) return;
    if (!_scrollCtrl.hasClients) return;
    final max = _scrollCtrl.position.maxScrollExtent;
    if (_scrollCtrl.position.pixels >= max - 500) {
      _loadNextPage();
    }
  }

  String? get _filters {
    switch (widget.subTab) {
      case _LibSubTab.resume:
        return 'IsResumable';
      case _LibSubTab.favorites:
        return 'IsFavorite';
      default:
        return null;
    }
  }

  String get _includeTypes {
    final ct = (widget.collectionType ?? '').toLowerCase();
    return ct == 'movies'
        ? 'Movie'
        : ct == 'tvshows'
            ? 'Series'
            : 'Movie,Series';
  }

  Future<void> _resetAndLoad() async {
    setState(() {
      _items = const [];
      _totalCount = 0;
      _nextStartIndex = 0;
      _hasMore = true;
      _initialLoading = true;
      _error = null;
    });
    await _loadNextPage();
  }

  Future<void> _loadNextPage() async {
    if (_loadingMore || !_hasMore) return;
    setState(() => _loadingMore = true);
    try {
      final page = await widget.api.getLibraryItemsPaged(
        parentId: widget.parentId,
        includeItemTypes: _includeTypes,
        filters: _filters,
        genreIds: widget.genreId,
        audioLanguages: widget.audioLang,
        audioCodecs: widget.audioCodec,
        subtitleLanguages: widget.subLang,
        only4k: widget.only4k,
        onlyHdr: widget.onlyHdr,
        onlyUnplayed: widget.onlyUnplayed,
        sortBy: widget.sortBy,
        sortOrder: widget.sortOrder,
        startIndex: _nextStartIndex,
        limit: _pageSize,
      );
      if (!mounted) return;
      final combined = deduplicateMediaItems([..._items, ...page.items]);
      setState(() {
        _items = combined;
        _totalCount = page.totalRecordCount;
        _nextStartIndex += _pageSize;
        _hasMore = page.items.isNotEmpty && _nextStartIndex < page.totalRecordCount;
        _initialLoading = false;
        _loadingMore = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _initialLoading = false;
        _loadingMore = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isBackdrop = widget.viewStyle == _LibViewStyle.backdrop;

    return Column(
      children: [
        // Yamby-style compact toolbar: "8404 รายการ | 🔀   ⊞  ≡ วันที่สร้าง ↓"
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
          child: Row(
            children: [
              Text(
                widget.s.itemsCount(_totalCount > 0 ? _totalCount : _items.length),
                style: const TextStyle(
                  fontSize: 12.5,
                  color: VeloxColors.mutedForeground,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 10),
              TactilePress(
                onTap: widget.onShuffle,
                child: Tooltip(
                  message: widget.s.shuffleTooltip,
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(
                      Icons.shuffle_rounded,
                      size: 19,
                      color: VeloxColors.foreground,
                    ),
                  ),
                ),
              ),
              const Spacer(),
              TactilePress(
                onTap: widget.onOpenStyle,
                child: Padding(
                  padding: const EdgeInsets.all(5),
                  child: Icon(
                    isBackdrop
                        ? Icons.view_agenda_outlined
                        : Icons.grid_view_rounded,
                    size: 19,
                    color: VeloxColors.foreground,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              TactilePress(
                onTap: widget.onOpenFilter,
                child: Padding(
                  padding: const EdgeInsets.all(5),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Icon(
                        widget.audioFilterSummary.isNotEmpty
                            ? Icons.filter_alt_rounded
                            : Icons.filter_alt_outlined,
                        size: 20,
                        color: widget.audioFilterSummary.isNotEmpty
                            ? VeloxColors.indigoGlow
                            : VeloxColors.foreground,
                      ),
                      if (widget.audioFilterSummary.isNotEmpty)
                        Positioned(
                          right: -1,
                          top: -1,
                          child: Container(
                            width: 7,
                            height: 7,
                            decoration: const BoxDecoration(
                              color: VeloxColors.accent,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              TactilePress(
                onTap: widget.onOpenSort,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.sort_rounded,
                      size: 18,
                      color: VeloxColors.foreground,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      widget.sortLabel,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      widget.sortOrder == 'Ascending'
                          ? Icons.arrow_upward_rounded
                          : Icons.arrow_downward_rounded,
                      size: 14,
                      color: VeloxColors.indigoGlow,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (widget.audioFilterSummary.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
            child: Align(
              alignment: Alignment.centerLeft,
              child: GestureDetector(
                onTap: widget.onClearAudioFilter,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: VeloxColors.accent.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: VeloxColors.accent.withValues(alpha: 0.55),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.graphic_eq_rounded,
                        size: 14,
                        color: VeloxColors.indigoGlow,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        widget.audioFilterSummary,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 5),
                      const Icon(
                        Icons.close_rounded,
                        size: 14,
                        color: VeloxColors.mutedForeground,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        Expanded(
          child: _initialLoading
              ? GridView.builder(
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 118),
                  gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: isBackdrop ? 210 : 132,
                    childAspectRatio: isBackdrop ? 1.25 : 0.55,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 14,
                  ),
                  itemCount: 12,
                  itemBuilder: (_, _) => const ShimmerBox(borderRadius: 13),
                )
              : _error != null && _items.isEmpty
                  ? Center(
                      child: Text(
                        _error!,
                        style: const TextStyle(
                          color: VeloxColors.mutedForeground,
                        ),
                      ),
                    )
                  : _items.isEmpty
                      ? Center(child: Text(widget.s.emptyLibrary))
                      : RefreshIndicator(
                          color: VeloxColors.accent,
                          onRefresh: _resetAndLoad,
                          child: GridView.builder(
                            controller: _scrollCtrl,
                            padding: const EdgeInsets.fromLTRB(14, 4, 14, 118),
                            gridDelegate:
                                SliverGridDelegateWithMaxCrossAxisExtent(
                              maxCrossAxisExtent: isBackdrop ? 210 : 132,
                              childAspectRatio: isBackdrop ? 1.22 : 0.55,
                              crossAxisSpacing: 10,
                              mainAxisSpacing: 14,
                            ),
                            itemCount: _items.length + (_loadingMore ? 2 : 0),
                            itemBuilder: (context, index) {
                              if (index >= _items.length) {
                                return const ShimmerBox(borderRadius: 13);
                              }
                              final item = _items[index];
                              if (isBackdrop) {
                                final bgUrl = widget.api.buildImageUrl(
                                  item.backdropItemId,
                                  type: item.effectiveBackdropTag != null
                                      ? 'Backdrop'
                                      : 'Primary',
                                  tag: item.effectiveBackdropTag ??
                                      item.primaryImageTag,
                                  maxWidth: 460,
                                );
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: FocusableCard(
                                        borderRadius: 13,
                                        onTap: () => context.push(
                                          '/item/${item.id}',
                                          extra: item.alternateItemIds,
                                        ),
                                        child: Stack(
                                          fit: StackFit.expand,
                                          children: [
                                            PosterImage(
                                              imageUrl: bgUrl,
                                              headers: widget.api.authHeaders,
                                            ),
                                            if (item.communityRating != null)
                                              Positioned(
                                                right: 6,
                                                bottom: 6,
                                                child: RatingPill(
                                                  rating: item.communityRating!,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 5),
                                    Text(
                                      item.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      item.yearOrTypeLabel,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: VeloxColors.mutedForeground,
                                      ),
                                    ),
                                  ],
                                );
                              }

                              final imgUrl = widget.api.buildImageUrl(
                                item.id,
                                type: 'Primary',
                                tag: item.primaryImageTag,
                                maxWidth: 320,
                              );
                              return MediaPosterCardV160(
                                item: item,
                                imageUrl: imgUrl,
                                headers: widget.api.authHeaders,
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
  }
}
