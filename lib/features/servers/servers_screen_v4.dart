import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme_v4.dart';
import '../../core/api/ssl_trust_registry.dart';
import '../../core/models/server_profile.dart';
import '../../core/providers.dart';
import '../../core/services/update_checker_v4.dart';
import '../../shared/widgets/glass_components_v3.dart';
import '../../shared/widgets/update_dialog_v4.dart';

class ServersScreenV4 extends ConsumerWidget {
  const ServersScreenV4({super.key});

  void _showAboutAndLicense(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.play_circle_filled_rounded,
                color: VeloxColors.accent, size: 26),
            SizedBox(width: 10),
            Text('Velox'),
          ],
        ),
        content: const SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'เวอร์ชัน ${UpdateCheckerV4.currentVersionName} (รหัส ${UpdateCheckerV4.currentVersionCode})',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              SizedBox(height: 4),
              Text(
                'Package: com.velox.player',
                style: TextStyle(
                  color: VeloxColors.mutedForeground,
                  fontSize: 12,
                ),
              ),
              SizedBox(height: 14),
              Text(
                'MIT License\nCopyright © 2026 FGHIJKZ (Velox)',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
              SizedBox(height: 6),
              Text(
                'อนุญาตให้ใช้งาน คัดลอก แก้ไข และเผยแพร่ได้โดยอิสระภายใต้เงื่อนไข MIT License โดยแสดงข้อความลิขสิทธิ์และไลเซนส์นี้ประกอบ',
                style: TextStyle(
                  color: VeloxColors.mutedForeground,
                  fontSize: 12.5,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              showLicensePage(
                context: context,
                applicationName: 'Velox',
                applicationVersion:
                    'v${UpdateCheckerV4.currentVersionName} (${UpdateCheckerV4.currentVersionCode})',
                applicationLegalese: 'MIT License • Copyright © 2026 FGHIJKZ',
              );
            },
            child: const Text('Open-Source Licenses'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('ปิด'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final serversAsync = ref.watch(serversProvider);

    return Scaffold(
      backgroundColor: VeloxColors.background,
      appBar: AppBar(
        title: const Text('Servers'),
        actions: [
          IconButton(
            tooltip: 'เกี่ยวกับแอปและไลเซนส์',
            icon: const Icon(Icons.info_outline_rounded),
            onPressed: () => _showAboutAndLicense(context),
          ),
          IconButton(
            tooltip: 'เช็กอัปเดต (v${UpdateCheckerV4.currentVersionName})',
            icon: const Icon(Icons.system_update_rounded),
            onPressed: () async {
              final info = await ref
                  .read(appUpdateProviderV4.notifier)
                  .checkForUpdate();
              if (!context.mounted) return;
              if (info != null) {
                await showDialog<void>(
                  context: context,
                  builder: (_) => UpdateDialogV4(update: info),
                );
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'ใช้เวอร์ชันล่าสุดแล้ว (v${UpdateCheckerV4.currentVersionName})',
                    ),
                  ),
                );
              }
            },
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              onPressed: () => _openAddServerDialog(context),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add'),
            ),
          ),
        ],
      ),
      body: serversAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: VeloxColors.accent),
        ),
        error: (err, _) => Center(
          child: Text(
            'Failed to load servers: $err',
            style: const TextStyle(color: VeloxColors.destructive),
          ),
        ),
        data: (state) {
          if (state.servers.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: VeloxColors.surface,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: VeloxColors.glassBorder),
                      ),
                      child: const Icon(
                        Icons.dns_rounded,
                        size: 34,
                        color: VeloxColors.accent,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Connect to Emby or Jellyfin',
                      style: Theme.of(context).textTheme.headlineSmall,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Add one or more Emby / Jellyfin servers to stream in Direct Play or HLS.',
                      style: TextStyle(color: VeloxColors.mutedForeground),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 22),
                    FilledButton.icon(
                      autofocus: true,
                      onPressed: () => _openAddServerDialog(context),
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Add Your First Server'),
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
            itemCount: state.servers.length + 1,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              if (index == state.servers.length) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: TextButton.icon(
                      onPressed: () => _showAboutAndLicense(context),
                      icon: const Icon(
                        Icons.verified_user_outlined,
                        size: 15,
                        color: VeloxColors.mutedForeground,
                      ),
                      label: const Text(
                        'Velox v${UpdateCheckerV4.currentVersionName} (${UpdateCheckerV4.currentVersionCode}) • MIT License',
                        style: TextStyle(
                          color: VeloxColors.mutedForeground,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                );
              }
              final s = state.servers[index];
              final isActive = s.id == state.activeServer?.id;
              return Container(
                decoration: BoxDecoration(
                  color: VeloxColors.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: isActive
                        ? VeloxColors.accent.withValues(alpha: 0.75)
                        : VeloxColors.glassBorder,
                    width: isActive ? 1.5 : 1,
                  ),
                ),
                child: ListTile(
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  leading: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: s.serverType == ServerType.emby
                          ? const Color(0xFF14532D)
                          : const Color(0xFF1E1B4B),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(
                      Icons.dns_rounded,
                      color: s.serverType == ServerType.emby
                          ? const Color(0xFF4ADE80)
                          : const Color(0xFF818CF8),
                    ),
                  ),
                  title: Row(
                    children: [
                      Flexible(
                        child: Text(
                          s.name,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      PillTag(
                        label: s.serverType.label,
                        color: s.serverType == ServerType.emby
                            ? const Color(0xFF166534)
                            : const Color(0xFF312E81),
                      ),
                      if (isActive) ...[
                        const SizedBox(width: 6),
                        const PillTag(
                          label: 'Active',
                          color: VeloxColors.accent,
                        ),
                      ],
                    ],
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: Text(
                      '${s.username} • ${s.baseUrl}',
                      style: const TextStyle(
                        color: VeloxColors.mutedForeground,
                        fontSize: 12,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  trailing: IconButton(
                    tooltip: 'Remove server',
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: VeloxColors.mutedForeground,
                    ),
                    onPressed: () => _confirmDelete(context, ref, s),
                  ),
                  onTap: () async {
                    if (!isActive) {
                      await ref
                          .read(serversProvider.notifier)
                          .switchServer(s.id);
                    }
                    if (context.mounted) context.go('/home');
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    ServerProfile server,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove server?'),
        content: Text(
          'Remove "${server.name}" from your server list? Downloaded offline files will remain on your device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(serversProvider.notifier).deleteServer(server.id);
    }
  }

  Future<void> _openAddServerDialog(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (_) => const _AddServerDialogV4(),
    );
  }
}

class _AddServerDialogV4 extends ConsumerStatefulWidget {
  const _AddServerDialogV4();

  @override
  ConsumerState<_AddServerDialogV4> createState() => _AddServerDialogV4State();
}

class _AddServerDialogV4State extends ConsumerState<_AddServerDialogV4> {
  final _formKey = GlobalKey<FormState>();
  final _urlCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _userCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _allowInsecureSsl = false;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _urlCtrl.dispose();
    _nameCtrl.dispose();
    _userCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rawUrl = _urlCtrl.text.trim();
      if (_allowInsecureSsl) {
        SslTrustRegistry.addUrl(normalizeServerUrl(rawUrl));
      }
      await ref.read(serversProvider.notifier).addServer(
            rawUrl: rawUrl,
            username: _userCtrl.text.trim(),
            password: _passCtrl.text,
            customName: _nameCtrl.text.trim(),
            allowInsecureSsl: _allowInsecureSsl,
          );
      if (mounted) {
        Navigator.pop(context);
        context.go('/home');
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString().replaceFirst('Exception: ', '');
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add Emby / Jellyfin Server'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _urlCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Server URL',
                    hintText: 'https://media.example.com:8920',
                  ),
                  keyboardType: TextInputType.url,
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Enter server URL'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Display Name (optional)',
                    hintText: 'Auto-detected if empty',
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _userCtrl,
                  decoration: const InputDecoration(labelText: 'Username'),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Enter username' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _passCtrl,
                  decoration: const InputDecoration(labelText: 'Password'),
                  obscureText: true,
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Allow self-signed HTTPS certificate',
                    style: TextStyle(fontSize: 13),
                  ),
                  value: _allowInsecureSsl,
                  onChanged: (v) => setState(() => _allowInsecureSsl = v),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _error!,
                    style: const TextStyle(
                      color: VeloxColors.destructive,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _loading ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _loading ? null : _submit,
          child: _loading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('Connect'),
        ),
      ],
    );
  }
}
