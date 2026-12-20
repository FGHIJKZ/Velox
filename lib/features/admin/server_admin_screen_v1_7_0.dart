import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme_v1_6_6.dart';
import '../../core/i18n/app_strings_v1_4_4.dart';
import '../../core/models/server_profile.dart';
import '../../core/providers.dart';
import '../../shared/widgets/velox_loader_v1_6_0.dart';

/// Server Admin & Multi-URL (LAN/WAN) Management Screen inspired by Yamby's
/// `RouteAdmin` & `AltUrl` features.
class ServerAdminScreenV170 extends ConsumerStatefulWidget {
  const ServerAdminScreenV170({super.key});

  @override
  ConsumerState<ServerAdminScreenV170> createState() =>
      _ServerAdminScreenV170State();
}

class _ServerAdminScreenV170State extends ConsumerState<ServerAdminScreenV170> {
  static const _kAltUrlsPrefix = 'velox_alt_urls_';

  bool _loading = true;
  bool _refreshingLib = false;
  List<Map<String, dynamic>> _sessions = const [];
  List<String> _altUrls = const [];
  String? _error;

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
      final server = ref.read(serversProvider).valueOrNull?.activeServer;
      if (api == null || server == null) {
        throw Exception('No active server');
      }
      final sessions = await api.getActiveSessions();
      final altRaw = await ref
          .read(appDatabaseProvider)
          .getSetting('$_kAltUrlsPrefix${server.id}');
      final alts = <String>[];
      if (altRaw != null && altRaw.isNotEmpty) {
        final decoded = jsonDecode(altRaw);
        if (decoded is List) {
          for (final item in decoded) {
            final u = item.toString().trim();
            if (u.isNotEmpty) alts.add(u);
          }
        }
      }
      if (!mounted) return;
      setState(() {
        _sessions = sessions;
        _altUrls = alts;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = '$e';
          _loading = false;
        });
      }
    }
  }

  Future<void> _saveAltUrls(String serverId, List<String> urls) async {
    await ref
        .read(appDatabaseProvider)
        .setSetting('$_kAltUrlsPrefix$serverId', jsonEncode(urls));
    if (mounted) setState(() => _altUrls = urls);
  }

  Future<void> _addAltUrl(AppStrings s, ServerProfile server) async {
    final ctrl = TextEditingController();
    final added = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.isThai ? 'เพิ่ม URL สำรอง (LAN / WAN)' : 'Add Alternate URL'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: InputDecoration(
            hintText: 'http://192.168.1.10:8096',
            labelText: s.isThai ? 'ที่อยู่เซิร์ฟเวอร์สำรอง' : 'Server URL',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
            child: Text(s.isThai ? 'บันทึก' : 'Save'),
          ),
        ],
      ),
    );
    if (added == null || added.isEmpty) return;
    final norm = normalizeServerUrl(added);
    if (norm.isEmpty || norm == server.baseUrl || _altUrls.contains(norm)) {
      return;
    }
    await _saveAltUrls(server.id, [..._altUrls, norm]);
  }

  Future<void> _switchToUrl(
    AppStrings s,
    ServerProfile server,
    String targetUrl,
  ) async {
    final oldBase = server.baseUrl;
    final nextAlts = _altUrls.where((u) => u != targetUrl).toList();
    if (!nextAlts.contains(oldBase)) nextAlts.insert(0, oldBase);

    final updated = server.copyWith(baseUrl: targetUrl);
    await ref.read(appDatabaseProvider).upsertServer(updated);
    await _saveAltUrls(server.id, nextAlts);
    ref.invalidate(serversProvider);
    ref.invalidate(activeApiProvider);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          s.isThai ? 'สลับเส้นทางไปยัง $targetUrl แล้ว' : 'Switched to $targetUrl',
        ),
      ),
    );
    await _load();
  }

  Future<void> _triggerLibraryScan(AppStrings s) async {
    final api = await ref.read(activeApiProvider.future);
    if (api == null) return;
    setState(() => _refreshingLib = true);
    final ok = await api.triggerLibraryRefresh();
    if (!mounted) return;
    setState(() => _refreshingLib = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? (s.isThai
                  ? 'สั่งสแกนคลังสื่อบนเซิร์ฟเวอร์แล้ว'
                  : 'Library scan triggered')
              : (s.isThai
                  ? 'ไม่สามารถสั่งสแกนได้ (ต้องใช้บัญชีแอดมิน)'
                  : 'Scan failed (Admin role required)'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProviderV144);
    final server = ref.watch(serversProvider).valueOrNull?.activeServer;

    return Scaffold(
      backgroundColor: VeloxColors.background,
      appBar: AppBar(
        backgroundColor: VeloxColors.background,
        title: Text(
          s.isThai ? 'จัดการเซิร์ฟเวอร์ & เส้นทางสำรอง' : 'Server Admin & Multi-URL',
          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: VeloxLoaderV160(size: 44))
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
              children: [
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      _error!,
                      style: const TextStyle(color: VeloxColors.destructive),
                    ),
                  ),
                if (server != null) ...[
                  _SectionHeader(
                    title: s.isThai
                        ? 'เส้นทางเชื่อมต่อ (Multi-Line URL)'
                        : 'Connection Routes (Multi-Line URL)',
                    trailing: TextButton.icon(
                      onPressed: () => _addAltUrl(s, server),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: Text(s.isThai ? 'เพิ่ม URL' : 'Add URL'),
                    ),
                  ),
                  _RouteCard(
                    url: server.baseUrl,
                    subtitle: s.isThai ? 'กำลังใช้งานอยู่ (หลัก)' : 'Active (Primary)',
                    isActive: true,
                  ),
                  for (final u in _altUrls)
                    _RouteCard(
                      url: u,
                      subtitle: s.isThai ? 'แตะเพื่อสลับเส้นทางนี้' : 'Tap to switch',
                      isActive: false,
                      onTap: () => _switchToUrl(s, server, u),
                      onDelete: () => _saveAltUrls(
                        server.id,
                        _altUrls.where((x) => x != u).toList(),
                      ),
                    ),
                  const SizedBox(height: 18),
                  _SectionHeader(
                    title: s.isThai ? 'คำสั่งผู้ดูแลเซิร์ฟเวอร์' : 'Admin Actions',
                  ),
                  Container(
                    decoration: BoxDecoration(
                      color: VeloxColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: VeloxColors.glassBorder),
                    ),
                    child: ListTile(
                      leading: const Icon(
                        Icons.sync_rounded,
                        color: VeloxColors.accent,
                      ),
                      title: Text(
                        s.isThai ? 'สแกนคลังสื่อทั้งหมด' : 'Scan All Libraries',
                      ),
                      subtitle: Text(
                        s.isThai
                            ? 'สั่งให้ ${server.serverType.label} ค้นหาหนังและซีรีส์ใหม่ทันที'
                            : 'Tell ${server.serverType.label} to scan for new media',
                        style: const TextStyle(
                          color: VeloxColors.mutedForeground,
                          fontSize: 12.5,
                        ),
                      ),
                      trailing: _refreshingLib
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.chevron_right_rounded),
                      onTap: _refreshingLib ? null : () => _triggerLibraryScan(s),
                    ),
                  ),
                  const SizedBox(height: 22),
                  _SectionHeader(
                    title: s.isThai
                        ? 'กำลังรับชมอยู่ (${_sessions.length})'
                        : 'Active Sessions (${_sessions.length})',
                  ),
                  if (_sessions.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: VeloxColors.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: VeloxColors.glassBorder),
                      ),
                      child: Text(
                        s.isThai
                            ? 'ไม่มีอุปกรณ์ที่กำลังสตรีมอยู่ (หรือบัญชีนี้ไม่มีสิทธิ์แอดมิน)'
                            : 'No active streams (or admin permission required)',
                        style: const TextStyle(
                          color: VeloxColors.mutedForeground,
                          fontSize: 13,
                        ),
                      ),
                    )
                  else
                    for (final sess in _sessions) _SessionCard(session: sess),
                ],
              ],
            ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: Color(0xFF93C5FD),
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class _RouteCard extends StatelessWidget {
  const _RouteCard({
    required this.url,
    required this.subtitle,
    required this.isActive,
    this.onTap,
    this.onDelete,
  });

  final String url;
  final String subtitle;
  final bool isActive;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: VeloxColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isActive ? VeloxColors.accent : VeloxColors.glassBorder,
        ),
      ),
      child: ListTile(
        onTap: onTap,
        leading: Icon(
          isActive ? Icons.check_circle_rounded : Icons.dns_outlined,
          color: isActive ? VeloxColors.emerald : VeloxColors.mutedForeground,
        ),
        title: Text(
          url,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          subtitle,
          style: const TextStyle(
            color: VeloxColors.mutedForeground,
            fontSize: 12,
          ),
        ),
        trailing: onDelete != null
            ? IconButton(
                onPressed: onDelete,
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  color: VeloxColors.mutedForeground,
                  size: 20,
                ),
              )
            : null,
      ),
    );
  }
}

class _SessionCard extends StatelessWidget {
  const _SessionCard({required this.session});

  final Map<String, dynamic> session;

  @override
  Widget build(BuildContext context) {
    final user = (session['UserName'] ?? 'User').toString();
    final device = (session['DeviceName'] ?? session['Client'] ?? '').toString();
    final nowPlaying = session['NowPlayingItem'] as Map<String, dynamic>?;
    final title = nowPlaying != null
        ? (nowPlaying['SeriesName'] != null
            ? '${nowPlaying['SeriesName']} • ${nowPlaying['Name']}'
            : (nowPlaying['Name'] ?? '').toString())
        : 'Idle';
    final playState = session['PlayState'] as Map<String, dynamic>?;
    final playMethod = (playState?['PlayMethod'] ?? '').toString();

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: VeloxColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: VeloxColors.glassBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.person_rounded, size: 16, color: VeloxColors.accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '$user • $device',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
              ),
              if (playMethod.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: playMethod == 'DirectPlay'
                        ? VeloxColors.emerald.withValues(alpha: 0.18)
                        : VeloxColors.amber.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    playMethod,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: playMethod == 'DirectPlay'
                          ? VeloxColors.emerald
                          : VeloxColors.amber,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: VeloxColors.mutedForeground,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}
