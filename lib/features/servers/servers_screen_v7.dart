import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme_v7.dart';
import '../../core/api/ssl_trust_registry.dart';
import '../../core/i18n/app_strings_v7.dart';
import '../../core/models/server_profile.dart';
import '../../core/providers.dart';
import '../../core/services/update_checker_v7.dart';
import '../../shared/widgets/glass_components_v3.dart';
import '../../shared/widgets/update_dialog_v7.dart';

class ServersScreenV7 extends ConsumerWidget {
  const ServersScreenV7({super.key});

  void _showLanguageDialog(BuildContext context, WidgetRef ref, AppStrings s) {
    final current = ref.read(appLanguageProviderV7);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.chooseLanguage),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final lang in AppLanguage.values)
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                leading: Icon(
                  lang == current
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_off_rounded,
                  color: lang == current
                      ? VeloxColors.accent
                      : VeloxColors.mutedForeground,
                ),
                title: Text(lang.displayName),
                onTap: () async {
                  await ref
                      .read(appLanguageProviderV7.notifier)
                      .setLanguage(lang);
                  if (ctx.mounted) Navigator.pop(ctx);
                },
              ),
          ],
        ),
      ),
    );
  }

  void _showAboutAndLicense(BuildContext context, AppStrings s) {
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
                'v${UpdateCheckerV7.currentVersionName} (${UpdateCheckerV7.currentVersionCode})',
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
                'MIT License\nCopyright ยฉ 2026 FGHIJKZ (Velox)',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
              SizedBox(height: 6),
              Text(
                'เธญเธเธธเธเธฒเธ•เนเธซเนเนเธเนเธเธฒเธ เธเธฑเธ”เธฅเธญเธ เนเธเนเนเธ เนเธฅเธฐเน€เธเธขเนเธเธฃเนเนเธ”เนเนเธ”เธขเธญเธดเธชเธฃเธฐเธ เธฒเธขเนเธ•เนเน€เธเธทเนเธญเธเนเธ MIT License',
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
                    'v${UpdateCheckerV7.currentVersionName} (${UpdateCheckerV7.currentVersionCode})',
                applicationLegalese: 'MIT License โ€ข Copyright ยฉ 2026 FGHIJKZ',
              );
            },
            child: const Text('Open-Source Licenses'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(s.close),
          ),
        ],
      ),
    );
  }

  Future<void> _checkUpdate(
    BuildContext context,
    WidgetRef ref,
    AppStrings s,
  ) async {
    final info = await ref.read(appUpdateProviderV7.notifier).checkForUpdate();
    if (!context.mounted) return;
    if (info != null) {
      await showDialog<void>(
        context: context,
        builder: (_) => UpdateDialogV7(update: info),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${s.upToDatePrefix} (v${UpdateCheckerV7.currentVersionName})',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(appStringsProviderV7);
    final currentLang = ref.watch(appLanguageProviderV7);
    final autoTranslate = ref.watch(autoTranslateOverviewProviderV7);
    final serversAsync = ref.watch(serversProvider);

    return Scaffold(
      backgroundColor: VeloxColors.background,
      appBar: AppBar(
        title: Text(s.navServers),
        actions: [
          IconButton(
            tooltip: s.languageTitle,
            icon: const Icon(Icons.language_rounded),
            onPressed: () => _showLanguageDialog(context, ref, s),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              onPressed: () => _openAddServerDialog(context),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(s.addServer),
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
            'Error: $err',
            style: const TextStyle(color: VeloxColors.destructive),
          ),
        ),
        data: (state) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 118),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
                child: Text(
                  s.myServers,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: VeloxColors.mutedForeground,
                  ),
                ),
              ),
              if (state.servers.isEmpty)
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: VeloxColors.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: VeloxColors.glassBorder),
                  ),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.dns_rounded,
                        size: 38,
                        color: VeloxColors.accent,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        s.connectEmbyJellyfin,
                        style: Theme.of(context).textTheme.titleMedium,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        autofocus: true,
                        onPressed: () => _openAddServerDialog(context),
                        icon: const Icon(Icons.add_rounded),
                        label: Text(s.addFirstServer),
                      ),
                    ],
                  ),
                )
              else
                for (final srv in state.servers) ...[
                  _ServerCardV6(
                    s: s,
                    server: srv,
                    isActive: srv.id == state.activeServer?.id,
                    onTap: () async {
                      if (srv.id != state.activeServer?.id) {
                        await ref
                            .read(serversProvider.notifier)
                            .switchServer(srv.id);
                      }
                      if (context.mounted) context.go('/home');
                    },
                    onDelete: () => _confirmDelete(context, ref, s, srv),
                  ),
                  const SizedBox(height: 10),
                ],
              const SizedBox(height: 18),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
                child: Text(
                  s.appSettings,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: VeloxColors.mutedForeground,
                  ),
                ),
              ),
              Container(
                decoration: BoxDecoration(
                  color: VeloxColors.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: VeloxColors.glassBorder),
                ),
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(
                        Icons.download_done_rounded,
                        color: Color(0xFF38BDF8),
                      ),
                      title: Text(s.navDownloads),
                      subtitle: Text(
                        s.openDownloads,
                        style: const TextStyle(
                          color: VeloxColors.mutedForeground,
                          fontSize: 12,
                        ),
                      ),
                      trailing: const Icon(
                        Icons.chevron_right_rounded,
                        color: VeloxColors.mutedForeground,
                      ),
                      onTap: () => context.push('/downloads'),
                    ),
                    const Divider(height: 1, indent: 56),
                    ListTile(
                      leading: const Icon(
                        Icons.language_rounded,
                        color: VeloxColors.accent,
                      ),
                      title: Text(s.languageTitle),
                      subtitle: Text(
                        currentLang.displayName,
                        style: const TextStyle(
                          color: VeloxColors.mutedForeground,
                          fontSize: 12,
                        ),
                      ),
                      trailing: const Icon(
                        Icons.chevron_right_rounded,
                        color: VeloxColors.mutedForeground,
                      ),
                      onTap: () => _showLanguageDialog(context, ref, s),
                    ),
                    const Divider(height: 1, indent: 56),
                    SwitchListTile(
                      secondary: const Icon(
                        Icons.translate_rounded,
                        color: Color(0xFFA78BFA),
                      ),
                      title: Text(s.autoTranslateTitle),
                      subtitle: Text(
                        s.autoTranslateSubtitle,
                        style: const TextStyle(
                          color: VeloxColors.mutedForeground,
                          fontSize: 12,
                        ),
                      ),
                      value: autoTranslate,
                      onChanged: (v) => ref
                          .read(autoTranslateOverviewProviderV7.notifier)
                          .setEnabled(v),
                    ),
                    const Divider(height: 1, indent: 56),
                    ListTile(
                      leading: const Icon(
                        Icons.system_update_rounded,
                        color: VeloxColors.indigoGlow,
                      ),
                      title: Text(s.checkUpdateTitle),
                      subtitle: const Text(
                        'Velox v${UpdateCheckerV7.currentVersionName} (${UpdateCheckerV7.currentVersionCode})',
                        style: TextStyle(
                          color: VeloxColors.mutedForeground,
                          fontSize: 12,
                        ),
                      ),
                      trailing: const Icon(
                        Icons.chevron_right_rounded,
                        color: VeloxColors.mutedForeground,
                      ),
                      onTap: () => _checkUpdate(context, ref, s),
                    ),
                    const Divider(height: 1, indent: 56),
                    ListTile(
                      leading: const Icon(
                        Icons.verified_user_outlined,
                        color: Color(0xFF4ADE80),
                      ),
                      title: Text(s.aboutAndLicense),
                      subtitle: const Text(
                        'MIT License โ€ข com.velox.player',
                        style: TextStyle(
                          color: VeloxColors.mutedForeground,
                          fontSize: 12,
                        ),
                      ),
                      trailing: const Icon(
                        Icons.chevron_right_rounded,
                        color: VeloxColors.mutedForeground,
                      ),
                      onTap: () => _showAboutAndLicense(context, s),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    AppStrings s,
    ServerProfile server,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.removeServerTitle),
        content: Text(s.removeServerBody(server.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(s.remove),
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
      builder: (_) => const _AddServerDialogV6(),
    );
  }
}

class _ServerCardV6 extends StatelessWidget {
  const _ServerCardV6({
    required this.s,
    required this.server,
    required this.isActive,
    required this.onTap,
    required this.onDelete,
  });

  final AppStrings s;
  final ServerProfile server;
  final bool isActive;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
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
            color: server.serverType == ServerType.emby
                ? const Color(0xFF14532D)
                : const Color(0xFF1E1B4B),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(
            Icons.dns_rounded,
            color: server.serverType == ServerType.emby
                ? const Color(0xFF4ADE80)
                : const Color(0xFF818CF8),
          ),
        ),
        title: Row(
          children: [
            Flexible(
              child: Text(
                server.name,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
            ),
            const SizedBox(width: 8),
            PillTag(
              label: server.serverType.label,
              color: server.serverType == ServerType.emby
                  ? const Color(0xFF166534)
                  : const Color(0xFF312E81),
            ),
            if (isActive) ...[
              const SizedBox(width: 6),
              PillTag(label: s.activeBadge, color: VeloxColors.accent),
            ],
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Text(
            '${server.username} โ€ข ${server.baseUrl}',
            style: const TextStyle(
              color: VeloxColors.mutedForeground,
              fontSize: 12,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        trailing: IconButton(
          icon: const Icon(
            Icons.delete_outline_rounded,
            color: VeloxColors.mutedForeground,
          ),
          onPressed: onDelete,
        ),
        onTap: onTap,
      ),
    );
  }
}

class _AddServerDialogV6 extends ConsumerStatefulWidget {
  const _AddServerDialogV6();

  @override
  ConsumerState<_AddServerDialogV6> createState() => _AddServerDialogV6State();
}

class _AddServerDialogV6State extends ConsumerState<_AddServerDialogV6> {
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
    final s = ref.watch(appStringsProviderV7);
    return AlertDialog(
      title: Text(s.addServerDialogTitle),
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
                  decoration: InputDecoration(
                    labelText: s.serverUrlLabel,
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
                  decoration: InputDecoration(labelText: s.displayNameLabel),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _userCtrl,
                  decoration: InputDecoration(labelText: s.usernameLabel),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Enter username' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _passCtrl,
                  decoration: InputDecoration(labelText: s.passwordLabel),
                  obscureText: true,
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    s.allowSelfSigned,
                    style: const TextStyle(fontSize: 13),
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
          child: Text(s.cancel),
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
              : Text(s.connect),
        ),
      ],
    );
  }
}
