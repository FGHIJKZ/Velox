import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme_v1_6_6.dart';
import '../../core/api/seerr_api_v6.dart';
import '../../core/i18n/app_strings_v1_4_4.dart';
import '../../core/providers.dart';
import '../../shared/widgets/focusable_card.dart';
import '../../shared/widgets/glass_components_v3.dart';
import '../../shared/widgets/poster_image.dart';

class RequestsScreenV6 extends ConsumerStatefulWidget {
  const RequestsScreenV6({super.key});

  @override
  ConsumerState<RequestsScreenV6> createState() => _RequestsScreenV6State();
}

class _RequestsScreenV6State extends ConsumerState<RequestsScreenV6> {
  final _searchCtrl = TextEditingController();
  Timer? _debounce;

  SeerrEndpoint _endpoint = SeerrEndpoint.defaults.first;
  String? _cookie;
  String? _apiKey;
  int _tabIndex = 0; // 0 = Discover/Search, 1 = My Requests
  String _query = '';
  bool _loading = false;
  bool _authRequired = false;
  String? _error;
  List<SeerrMediaItem> _items = const [];
  List<SeerrRequestRecord> _requests = const [];
  final Set<String> _requestingKeys = {};

  String get _cookieStoreKey => 'seerr_cookie_${_endpoint.id}';
  String get _apiKeyStoreKey => 'seerr_apikey_${_endpoint.id}';
  bool get _isSignedIn =>
      (_cookie != null && _cookie!.isNotEmpty) ||
      (_apiKey != null && _apiKey!.isNotEmpty);

  SeerrApi get _api => SeerrApi(
        baseUrl: _endpoint.baseUrl,
        cookie: _cookie,
        apiKey: _apiKey,
      );

  @override
  void initState() {
    super.initState();
    _loadCredentialsAndData();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadCredentialsAndData() async {
    final store = ref.read(tokenStoreProvider);
    final savedCookie = await store.readToken(_cookieStoreKey);
    final savedKey = await store.readToken(_apiKeyStoreKey);
    if (!mounted) return;
    setState(() {
      _cookie = savedCookie;
      _apiKey = savedKey;
      _authRequired = !_isSignedIn;
    });
    if (_isSignedIn) {
      await _fetchData();
    } else {
      setState(() {
        _items = const [];
        _requests = const [];
        _error = null;
      });
    }
  }

  Future<void> _switchEndpoint(SeerrEndpoint ep) async {
    if (ep.id == _endpoint.id) return;
    setState(() {
      _endpoint = ep;
      _items = const [];
      _requests = const [];
      _error = null;
    });
    await _loadCredentialsAndData();
  }

  Future<void> _fetchData() async {
    if (!_isSignedIn) {
      setState(() => _authRequired = true);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _authRequired = false;
    });
    final s = ref.read(appStringsProviderV144);
    try {
      if (_tabIndex == 1) {
        final reqs = await _api.getRequests();
        if (!mounted) return;
        setState(() {
          _requests = reqs;
          _loading = false;
        });
      } else {
        final lang = s.isThai ? 'th' : 'en';
        final list = _query.trim().isEmpty
            ? await _api.getTrending(language: lang)
            : await _api.search(_query.trim(), language: lang);
        if (!mounted) return;
        setState(() {
          _items = list;
          _loading = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      final msg = e.toString();
      final isAuth = msg.contains('401') || msg.contains('403');
      setState(() {
        _loading = false;
        _authRequired = isAuth;
        _error = isAuth ? s.seerrLoginRequired : msg;
      });
    }
  }

  void _onQueryChanged(String val) {
    setState(() => _query = val);
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 380), () {
      if (_tabIndex == 0 && _isSignedIn) {
        _fetchData();
      }
    });
  }

  Future<void> _signOut() async {
    final store = ref.read(tokenStoreProvider);
    await store.deleteToken(_cookieStoreKey);
    await store.deleteToken(_apiKeyStoreKey);
    if (!mounted) return;
    setState(() {
      _cookie = null;
      _apiKey = null;
      _items = const [];
      _requests = const [];
      _authRequired = true;
    });
  }

  Future<void> _openSignInDialog() async {
    final s = ref.read(appStringsProviderV144);
    final activeServer = ref.read(serversProvider).valueOrNull?.activeServer;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => _SeerrSignInDialog(
        s: s,
        endpoint: _endpoint,
        initialUsername: activeServer?.username ?? '',
        onAuthenticated: ({String? cookie, String? apiKey}) async {
          final store = ref.read(tokenStoreProvider);
          if (cookie != null && cookie.isNotEmpty) {
            await store.writeToken(_cookieStoreKey, cookie);
            await store.deleteToken(_apiKeyStoreKey);
            _cookie = cookie;
            _apiKey = null;
          } else if (apiKey != null && apiKey.isNotEmpty) {
            await store.writeToken(_apiKeyStoreKey, apiKey);
            await store.deleteToken(_cookieStoreKey);
            _apiKey = apiKey;
            _cookie = null;
          }
        },
      ),
    );
    if (ok == true && mounted) {
      await _fetchData();
    }
  }

  Future<void> _requestMedia(SeerrMediaItem item) async {
    final s = ref.read(appStringsProviderV144);
    if (!_isSignedIn) {
      await _openSignInDialog();
      return;
    }
    final key = '${item.mediaType}_${item.id}';
    if (_requestingKeys.contains(key)) return;
    setState(() => _requestingKeys.add(key));
    try {
      await _api.requestMedia(
        mediaType: item.mediaType,
        mediaId: item.id,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${s.requestSuccess}: ${item.title}')),
      );
      await _fetchData();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e')),
      );
    } finally {
      if (mounted) setState(() => _requestingKeys.remove(key));
    }
  }

  (String label, Color color) _statusBadge(AppStrings s, int status) {
    switch (status) {
      case 5:
        return (s.statusAvailable, const Color(0xFF16A34A));
      case 4:
        return (s.statusPartial, const Color(0xFF0EA5E9));
      case 3:
        return (s.statusProcessing, const Color(0xFF2563EB));
      case 2:
        return (s.statusPending, const Color(0xFFD97706));
      default:
        return ('', Colors.transparent);
    }
  }

  void _showItemSheet(SeerrMediaItem item, AppStrings s) {
    final badge = _statusBadge(s, item.mediaStatus ?? 1);
    final canRequest = !item.isAvailable && !item.isPending;
    final isTv = item.mediaType == 'tv';
    final key = '${item.mediaType}_${item.id}';
    final busy = _requestingKeys.contains(key);

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: VeloxColors.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 92,
                  height: 138,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: PosterImage(imageUrl: item.posterUrl),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          PillTag(
                            label: isTv ? s.series : s.movies,
                            color: VeloxColors.elevated,
                          ),
                          if (item.releaseYear != null)
                            PillTag(
                              label: item.releaseYear!,
                              color: VeloxColors.elevated,
                            ),
                          if (item.voteAverage != null && item.voteAverage! > 0)
                            RatingPill(rating: item.voteAverage!),
                          if (badge.$1.isNotEmpty)
                            PillTag(label: badge.$1, color: badge.$2),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (item.overview != null && item.overview!.trim().isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(
                item.overview!,
                maxLines: 6,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: VeloxColors.mutedForeground,
                  fontSize: 13.5,
                  height: 1.5,
                ),
              ),
            ],
            const SizedBox(height: 18),
            if (canRequest)
              FilledButton.icon(
                onPressed: busy
                    ? null
                    : () {
                        Navigator.of(ctx).pop();
                        _requestMedia(item);
                      },
                icon: const Icon(Icons.add_circle_outline_rounded),
                label: Text('${s.requestBtn} (${_endpoint.name})'),
              )
            else
              OutlinedButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(badge.$1.isNotEmpty ? badge.$1 : s.close),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProviderV144);

    return Scaffold(
      backgroundColor: VeloxColors.background,
      appBar: AppBar(
        title: Text(s.requestsTitle),
        actions: [
          if (_isSignedIn)
            IconButton(
              tooltip: s.seerrSignOut,
              onPressed: _signOut,
              icon: const Icon(Icons.logout_rounded, size: 20),
            )
          else
            TextButton.icon(
              onPressed: _openSignInDialog,
              icon: const Icon(Icons.login_rounded, size: 18),
              label: Text(s.seerrSignIn),
            ),
          const SizedBox(width: 6),
        ],
      ),
      body: Column(
        children: [
          // Endpoint switcher (:5055 / :5056)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: Row(
              children: [
                for (var i = 0; i < SeerrEndpoint.defaults.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => _switchEndpoint(SeerrEndpoint.defaults[i]),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: _endpoint.id == SeerrEndpoint.defaults[i].id
                              ? VeloxColors.accent.withValues(alpha: 0.2)
                              : VeloxColors.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: _endpoint.id == SeerrEndpoint.defaults[i].id
                                ? VeloxColors.accent
                                : VeloxColors.glassBorder,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.dns_rounded,
                              size: 16,
                              color: _endpoint.id == SeerrEndpoint.defaults[i].id
                                  ? VeloxColors.accent
                                  : VeloxColors.mutedForeground,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                SeerrEndpoint.defaults[i].name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: _endpoint.id ==
                                          SeerrEndpoint.defaults[i].id
                                      ? VeloxColors.foreground
                                      : VeloxColors.mutedForeground,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),

          // Sub-tabs: Trending/Search vs My Requests
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                ChoiceChip(
                  selected: _tabIndex == 0,
                  label: Text(s.trending),
                  onSelected: (_) {
                    if (_tabIndex == 0) return;
                    setState(() => _tabIndex = 0);
                    if (_isSignedIn) _fetchData();
                  },
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  selected: _tabIndex == 1,
                  label: Text(s.myRequests),
                  onSelected: (_) {
                    if (_tabIndex == 1) return;
                    setState(() => _tabIndex = 1);
                    if (_isSignedIn) _fetchData();
                  },
                ),
              ],
            ),
          ),

          if (_tabIndex == 0) ...[
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _searchCtrl,
                onChanged: _onQueryChanged,
                decoration: InputDecoration(
                  hintText: s.searchRequestsHint,
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    color: VeloxColors.mutedForeground,
                  ),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: () {
                            _searchCtrl.clear();
                            _onQueryChanged('');
                          },
                        )
                      : null,
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),

          Expanded(
            child: _authRequired || !_isSignedIn
                ? _buildSignInPrompt(s)
                : _loading
                    ? const Center(
                        child:
                            CircularProgressIndicator(color: VeloxColors.accent),
                      )
                    : _error != null
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    _error!,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: VeloxColors.mutedForeground,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  FilledButton.icon(
                                    onPressed: _fetchData,
                                    icon: const Icon(Icons.refresh_rounded),
                                    label: Text(s.retry),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : _tabIndex == 1
                            ? _buildMyRequestsList(s)
                            : _buildDiscoverGrid(s),
          ),
        ],
      ),
    );
  }

  Widget _buildSignInPrompt(AppStrings s) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: GlassBox(
          borderRadius: 22,
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.movie_filter_rounded,
                size: 46,
                color: VeloxColors.accent,
              ),
              const SizedBox(height: 12),
              Text(
                '${s.seerrLoginTitle} (${_endpoint.name})',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                s.seerrLoginHint,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: VeloxColors.mutedForeground,
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: _openSignInDialog,
                icon: const Icon(Icons.login_rounded),
                label: Text(s.seerrSignIn),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDiscoverGrid(AppStrings s) {
    if (_items.isEmpty) {
      return Center(
        child: Text(
          s.noMatches,
          style: const TextStyle(color: VeloxColors.mutedForeground),
        ),
      );
    }
    return RefreshIndicator(
      color: VeloxColors.accent,
      onRefresh: _fetchData,
      child: GridView.builder(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 118),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 165,
          childAspectRatio: 0.50,
          crossAxisSpacing: 12,
          mainAxisSpacing: 14,
        ),
        itemCount: _items.length,
        itemBuilder: (context, index) {
          final item = _items[index];
          final badge = _statusBadge(s, item.mediaStatus ?? 1);
          final canRequest = !item.isAvailable && !item.isPending;
          final isTv = item.mediaType == 'tv';
          final key = '${item.mediaType}_${item.id}';
          final busy = _requestingKeys.contains(key);

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: FocusableCard(
                  borderRadius: 15,
                  onTap: () => _showItemSheet(item, s),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      PosterImage(imageUrl: item.posterUrl),
                      if (badge.$1.isNotEmpty)
                        Positioned(
                          top: 7,
                          left: 7,
                          child: PillTag(label: badge.$1, color: badge.$2),
                        ),
                      if (item.voteAverage != null && item.voteAverage! > 0)
                        Positioned(
                          top: 7,
                          right: 7,
                          child: RatingPill(rating: item.voteAverage!),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                item.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                item.releaseYear ?? (isTv ? s.series : s.movies),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11,
                  color: VeloxColors.mutedForeground,
                ),
              ),
              const SizedBox(height: 5),
              SizedBox(
                height: 30,
                child: canRequest
                    ? FilledButton(
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          textStyle: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        onPressed: busy ? null : () => _requestMedia(item),
                        child: busy
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(s.requestBtn),
                      )
                    : OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          textStyle: const TextStyle(fontSize: 11),
                        ),
                        onPressed: () => _showItemSheet(item, s),
                        child: Text(badge.$1),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildMyRequestsList(AppStrings s) {
    if (_requests.isEmpty) {
      return Center(
        child: Text(
          s.noRequestsYet,
          style: const TextStyle(color: VeloxColors.mutedForeground),
        ),
      );
    }
    return RefreshIndicator(
      color: VeloxColors.accent,
      onRefresh: _fetchData,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 118),
        itemCount: _requests.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (_, i) {
          final r = _requests[i];
          final (label, color) = switch (r.status) {
            2 => (s.statusProcessing, const Color(0xFF16A34A)),
            3 => (s.statusDeclined, VeloxColors.destructive),
            _ => (s.statusPending, const Color(0xFFD97706)),
          };
          return GlassBox(
            borderRadius: 16,
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Icon(
                  r.mediaType == 'tv'
                      ? Icons.live_tv_rounded
                      : Icons.movie_outlined,
                  color: VeloxColors.accent,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${r.mediaType == 'tv' ? s.series : s.movies} • TMDB #${r.tmdbId}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      if (r.requestedBy != null && r.requestedBy!.isNotEmpty)
                        Text(
                          r.requestedBy!,
                          style: const TextStyle(
                            color: VeloxColors.mutedForeground,
                            fontSize: 12,
                          ),
                        ),
                    ],
                  ),
                ),
                PillTag(label: label, color: color),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SeerrSignInDialog extends StatefulWidget {
  const _SeerrSignInDialog({
    required this.s,
    required this.endpoint,
    required this.initialUsername,
    required this.onAuthenticated,
  });

  final AppStrings s;
  final SeerrEndpoint endpoint;
  final String initialUsername;
  final Future<void> Function({String? cookie, String? apiKey}) onAuthenticated;

  @override
  State<_SeerrSignInDialog> createState() => _SeerrSignInDialogState();
}

class _SeerrSignInDialogState extends State<_SeerrSignInDialog> {
  late final TextEditingController _userCtrl;
  final _passCtrl = TextEditingController();
  final _apiKeyCtrl = TextEditingController();
  bool _useApiKey = false;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _userCtrl = TextEditingController(text: widget.initialUsername);
  }

  @override
  void dispose() {
    _userCtrl.dispose();
    _passCtrl.dispose();
    _apiKeyCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      if (_useApiKey) {
        final key = _apiKeyCtrl.text.trim();
        if (key.isEmpty) throw Exception('API Key required');
        // Verify key with a lightweight call
        await SeerrApi(baseUrl: widget.endpoint.baseUrl, apiKey: key)
            .getTrending();
        await widget.onAuthenticated(apiKey: key);
      } else {
        final cookie = await SeerrApi.signInWithMediaServer(
          baseUrl: widget.endpoint.baseUrl,
          username: _userCtrl.text.trim(),
          password: _passCtrl.text,
        );
        await widget.onAuthenticated(cookie: cookie);
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = '$e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    return AlertDialog(
      backgroundColor: VeloxColors.surface,
      title: Text('${s.seerrLoginTitle} (${widget.endpoint.name})'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: ChoiceChip(
                    selected: !_useApiKey,
                    label: Text(s.seerrAuthEmby),
                    onSelected: (_) => setState(() => _useApiKey = false),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ChoiceChip(
                    selected: _useApiKey,
                    label: Text(s.seerrAuthApiKey),
                    onSelected: (_) => setState(() => _useApiKey = true),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (!_useApiKey) ...[
              TextField(
                controller: _userCtrl,
                decoration: InputDecoration(labelText: s.usernameLabel),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _passCtrl,
                obscureText: true,
                decoration: InputDecoration(labelText: s.passwordLabel),
              ),
            ] else
              TextField(
                controller: _apiKeyCtrl,
                decoration: InputDecoration(labelText: s.seerrApiKeyLabel),
              ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: const TextStyle(
                  color: VeloxColors.destructive,
                  fontSize: 12.5,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(false),
          child: Text(s.cancel),
        ),
        FilledButton(
          onPressed: _submitting ? null : _submit,
          child: _submitting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(s.seerrSignIn),
        ),
      ],
    );
  }
}
