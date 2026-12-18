import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/api/ssl_trust_registry.dart';
import '../../core/models/server_profile.dart';
import '../../core/providers.dart';
import '../../core/services/update_checker_v2.dart';
import '../../shared/widgets/update_dialog_v2.dart';

class ServersScreen extends ConsumerWidget {
  const ServersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final serversAsync = ref.watch(serversProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Servers'),
        actions: [
          IconButton(
            tooltip: 'เช็กอัปเดต (v${UpdateCheckerV2.currentVersionName})',
            icon: const Icon(Icons.system_update_rounded),
            onPressed: () async {
              final info = await ref
                  .read(appUpdateProviderV2.notifier)
                  .checkForUpdate();
              if (!context.mounted) return;
              if (info != null) {
                await showDialog<void>(
                  context: context,
                  builder: (_) => UpdateDialogV2(update: info),
                );
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'ใช้เวอร์ชันล่าสุดแล้ว (v${UpdateCheckerV2.currentVersionName})',
                    ),
                    backgroundColor: KinoColors.elevated,
                  ),
                );
              }
            },
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              onPressed: () => _openAddServerDialog(context, ref),
              icon: const Icon(Icons.add_rounded, size: 20),
              label: const Text('Add Server'),
            ),
          ),
        ],
      ),
      body: serversAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: Text(
            'Failed to load servers: $err',
            style: const TextStyle(color: KinoColors.destructive),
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
                        color: KinoColors.primaryTint,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: KinoColors.border),
                      ),
                      child: const Icon(
                        Icons.dns_rounded,
                        size: 36,
                        color: KinoColors.accent,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Connect to Emby or Jellyfin',
                      style: Theme.of(context).textTheme.headlineSmall,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Add one or more Emby / Jellyfin servers to stream in Direct Play or HLS.',
                      style: TextStyle(color: KinoColors.mutedForeground),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      autofocus: true,
                      onPressed: () => _openAddServerDialog(context, ref),
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Add Your First Server'),
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: state.servers.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final s = state.servers[index];
              final isActive = s.id == state.activeServer?.id;
              return Container(
                decoration: BoxDecoration(
                  color: KinoColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isActive ? KinoColors.accent : Colors.white12,
                    width: isActive ? 1.5 : 1,
                  ),
                ),
                child: ListTile(
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  leading: CircleAvatar(
                    backgroundColor: s.serverType == ServerType.emby
                        ? const Color(0xFF14532D)
                        : KinoColors.secondaryTint,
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
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _Badge(
                        label: s.serverType.label,
                        color: s.serverType == ServerType.emby
                            ? const Color(0xFF166534)
                            : KinoColors.secondaryTint,
                      ),
                      if (isActive) ...[
                        const SizedBox(width: 6),
                        const _Badge(
                          label: 'Active',
                          color: KinoColors.accent,
                        ),
                      ],
                    ],
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      '${s.username} • ${s.baseUrl}${s.allowInsecureSsl ? ' (Self-signed SSL)' : ''}',
                      style: const TextStyle(
                        color: KinoColors.mutedForeground,
                        fontSize: 12,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (!isActive)
                        OutlinedButton(
                          onPressed: () async {
                            await ref
                                .read(serversProvider.notifier)
                                .switchServer(s.id);
                            if (context.mounted) context.go('/home');
                          },
                          child: const Text('Use'),
                        ),
                      IconButton(
                        tooltip: 'Remove server',
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          color: KinoColors.mutedForeground,
                        ),
                        onPressed: () => _confirmDelete(context, ref, s),
                      ),
                    ],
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
        backgroundColor: KinoColors.surface,
        title: const Text('Remove server?'),
        content: Text(
          'Remove "${server.name}" from your server list? Any offline files already downloaded will stay on your device.',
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

  Future<void> _openAddServerDialog(BuildContext context, WidgetRef ref) async {
    await showDialog<void>(
      context: context,
      builder: (_) => const _AddServerDialog(),
    );
  }
}

class _AddServerDialog extends ConsumerStatefulWidget {
  const _AddServerDialog();

  @override
  ConsumerState<_AddServerDialog> createState() => _AddServerDialogState();
}

class _AddServerDialogState extends ConsumerState<_AddServerDialog> {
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
      backgroundColor: KinoColors.surface,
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
                    hintText: 'http://192.168.1.10:8096 or https://media.example.com',
                  ),
                  keyboardType: TextInputType.url,
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Enter server URL' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Display Name (optional)',
                    hintText: 'Auto-detected from server if empty',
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
                  subtitle: const Text(
                    'Enable only for private homelab servers without public CA certs.',
                    style: TextStyle(
                      fontSize: 11,
                      color: KinoColors.mutedForeground,
                    ),
                  ),
                  value: _allowInsecureSsl,
                  onChanged: (v) => setState(() => _allowInsecureSsl = v),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _error!,
                    style: const TextStyle(
                      color: KinoColors.destructive,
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

class _Badge extends StatelessWidget {
  const _Badge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
