import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import 'api/media_server_api_v1_7_0.dart';
import 'models/server_profile.dart';
import 'platform_bridge.dart';
import 'services/overview_translator_v6.dart';
import 'storage/app_database_v1_4_3.dart';
import 'storage/secure_token_store.dart';

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  throw UnimplementedError('Must be overridden in main()');
});

final tokenStoreProvider = Provider<TokenStore>((ref) => SecureTokenStore());

final platformBridgeProvider = Provider<PlatformBridge>((ref) => PlatformBridge());

final overviewTranslatorProviderV6 = Provider<OverviewTranslatorV6>((ref) {
  return OverviewTranslatorV6(db: ref.read(appDatabaseProvider));
});

final isAndroidTvProvider = FutureProvider<bool>((ref) async {
  return ref.read(platformBridgeProvider).isAndroidTv();
});

final deviceModelProvider = FutureProvider<String>((ref) async {
  return ref.read(platformBridgeProvider).getDeviceModel();
});

class ServersState {
  const ServersState({
    required this.servers,
    required this.activeServer,
  });

  final List<ServerProfile> servers;
  final ServerProfile? activeServer;
}

class ServersNotifier extends AsyncNotifier<ServersState> {
  bool _reverifiedTypes = false;

  @override
  Future<ServersState> build() async {
    final db = ref.read(appDatabaseProvider);
    final servers = await db.getServers();
    final active = await db.getActiveServer();
    if (!_reverifiedTypes && servers.isNotEmpty) {
      _reverifiedTypes = true;
      unawaited(_reverifyServerTypes(servers));
    }
    return ServersState(servers: servers, activeServer: active);
  }

  /// Auto-fixes legacy Emby servers previously mislabeled as Jellyfin when
  /// Emby 4.x omitted `ProductName` on `/System/Info/Public`.
  Future<void> _reverifyServerTypes(List<ServerProfile> servers) async {
    final db = ref.read(appDatabaseProvider);
    var changed = false;
    for (final s in servers) {
      if (s.serverType == ServerType.jellyfin && s.apiPrefix.isEmpty) {
        try {
          final probe = await MediaServerApi.probeServer(
            s.baseUrl,
            allowInsecureSsl: s.allowInsecureSsl,
          );
          if (probe.serverType != s.serverType) {
            await db.upsertServer(
              ServerProfile(
                id: s.id,
                name: s.name,
                baseUrl: s.baseUrl,
                apiPrefix: probe.apiPrefix,
                serverType: probe.serverType,
                userId: s.userId,
                username: s.username,
                allowInsecureSsl: s.allowInsecureSsl,
                isActive: s.isActive,
                createdAt: s.createdAt,
              ),
            );
            changed = true;
          }
        } catch (_) {}
      }
    }
    if (changed) {
      ref.invalidateSelf();
    }
  }

  Future<ServerProfile> addServer({
    required String rawUrl,
    required String username,
    required String password,
    String? customName,
    bool allowInsecureSsl = false,
  }) async {
    final tokenStore = ref.read(tokenStoreProvider);
    final deviceId = await tokenStore.getOrCreateDeviceId();
    final deviceName = await ref.read(platformBridgeProvider).getDeviceModel();

    final probe = await MediaServerApi.probeServer(
      rawUrl,
      allowInsecureSsl: allowInsecureSsl,
    );
    final auth = await MediaServerApi.authenticate(
      baseUrl: probe.baseUrl,
      apiPrefix: probe.apiPrefix,
      username: username.trim(),
      password: password,
      deviceId: deviceId,
      deviceName: deviceName,
      allowInsecureSsl: allowInsecureSsl,
    );

    final id = const Uuid().v4();
    final profile = ServerProfile(
      id: id,
      name: (customName != null && customName.trim().isNotEmpty)
          ? customName.trim()
          : probe.serverName,
      baseUrl: probe.baseUrl,
      apiPrefix: probe.apiPrefix,
      serverType: probe.serverType,
      userId: auth.userId,
      username: auth.username,
      allowInsecureSsl: allowInsecureSsl,
      isActive: true,
      createdAt: DateTime.now().millisecondsSinceEpoch,
    );

    await tokenStore.writeToken(id, auth.accessToken);
    await ref.read(appDatabaseProvider).upsertServer(profile);
    ref.invalidateSelf();
    await future;
    return profile;
  }

  Future<void> switchServer(String serverId) async {
    await ref.read(appDatabaseProvider).setActiveServer(serverId);
    ref.invalidateSelf();
    await future;
  }

  Future<void> deleteServer(String serverId) async {
    await ref.read(appDatabaseProvider).deleteServer(serverId);
    await ref.read(tokenStoreProvider).deleteToken(serverId);
    ref.invalidateSelf();
    await future;
  }
}

final serversProvider =
    AsyncNotifierProvider<ServersNotifier, ServersState>(ServersNotifier.new);

final activeApiProvider = FutureProvider<MediaServerApi?>((ref) async {
  final state = await ref.watch(serversProvider.future);
  final server = state.activeServer;
  if (server == null) return null;

  final tokenStore = ref.read(tokenStoreProvider);
  final token = await tokenStore.readToken(server.id);
  if (token == null || token.isEmpty) return null;

  final deviceId = await tokenStore.getOrCreateDeviceId();
  final deviceName = await ref.read(platformBridgeProvider).getDeviceModel();

  return MediaServerApi(
    server: server,
    token: token,
    deviceId: deviceId,
    deviceName: deviceName,
  );
});

/// Returns authenticated API clients for every saved server (active first)
/// so cross-server search can query them in parallel.
final allServerApisProviderV6 = FutureProvider<List<MediaServerApi>>((ref) async {
  final state = await ref.watch(serversProvider.future);
  if (state.servers.isEmpty) return const [];

  final tokenStore = ref.read(tokenStoreProvider);
  final deviceId = await tokenStore.getOrCreateDeviceId();
  final deviceName = await ref.read(platformBridgeProvider).getDeviceModel();

  final ordered = [
    ...state.servers.where((s) => s.id == state.activeServer?.id),
    ...state.servers.where((s) => s.id != state.activeServer?.id),
  ];

  final apis = <MediaServerApi>[];
  for (final server in ordered) {
    final token = await tokenStore.readToken(server.id);
    if (token == null || token.isEmpty) continue;
    apis.add(
      MediaServerApi(
        server: server,
        token: token,
        deviceId: deviceId,
        deviceName: deviceName,
      ),
    );
  }
  return apis;
});
