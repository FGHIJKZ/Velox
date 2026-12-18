import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uuid/uuid.dart';

abstract class TokenStore {
  Future<String?> readToken(String serverId);
  Future<void> writeToken(String serverId, String token);
  Future<void> deleteToken(String serverId);
  Future<String> getOrCreateDeviceId();
}

class SecureTokenStore implements TokenStore {
  SecureTokenStore({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            );

  final FlutterSecureStorage _storage;

  static const _deviceIdKey = 'kinostream_device_id';
  static String _tokenKey(String serverId) => 'server_token_$serverId';

  @override
  Future<String?> readToken(String serverId) => _storage.read(key: _tokenKey(serverId));

  @override
  Future<void> writeToken(String serverId, String token) =>
      _storage.write(key: _tokenKey(serverId), value: token);

  @override
  Future<void> deleteToken(String serverId) => _storage.delete(key: _tokenKey(serverId));

  @override
  Future<String> getOrCreateDeviceId() async {
    final existing = await _storage.read(key: _deviceIdKey);
    if (existing != null && existing.isNotEmpty) return existing;
    final created = const Uuid().v4();
    await _storage.write(key: _deviceIdKey, value: created);
    return created;
  }
}
