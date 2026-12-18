enum ServerType {
  emby,
  jellyfin;

  static ServerType fromString(String value) {
    return value.toLowerCase() == 'emby' ? ServerType.emby : ServerType.jellyfin;
  }

  String get label => this == ServerType.emby ? 'Emby' : 'Jellyfin';
}

class ServerProfile {
  const ServerProfile({
    required this.id,
    required this.name,
    required this.baseUrl,
    required this.apiPrefix,
    required this.serverType,
    required this.userId,
    required this.username,
    required this.allowInsecureSsl,
    required this.isActive,
    required this.createdAt,
  });

  final String id;
  final String name;
  final String baseUrl;
  final String apiPrefix; // "" or "/emby"
  final ServerType serverType;
  final String userId;
  final String username;
  final bool allowInsecureSsl;
  final bool isActive;
  final int createdAt;

  String get apiBaseUrl {
    final cleanBase = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    if (apiPrefix.isEmpty) return cleanBase;
    final cleanPrefix = apiPrefix.startsWith('/') ? apiPrefix : '/$apiPrefix';
    return '$cleanBase$cleanPrefix';
  }

  ServerProfile copyWith({
    String? id,
    String? name,
    String? baseUrl,
    String? apiPrefix,
    ServerType? serverType,
    String? userId,
    String? username,
    bool? allowInsecureSsl,
    bool? isActive,
    int? createdAt,
  }) {
    return ServerProfile(
      id: id ?? this.id,
      name: name ?? this.name,
      baseUrl: baseUrl ?? this.baseUrl,
      apiPrefix: apiPrefix ?? this.apiPrefix,
      serverType: serverType ?? this.serverType,
      userId: userId ?? this.userId,
      username: username ?? this.username,
      allowInsecureSsl: allowInsecureSsl ?? this.allowInsecureSsl,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'base_url': baseUrl,
        'api_prefix': apiPrefix,
        'server_type': serverType.name,
        'user_id': userId,
        'username': username,
        'allow_insecure_ssl': allowInsecureSsl ? 1 : 0,
        'is_active': isActive ? 1 : 0,
        'created_at': createdAt,
      };

  factory ServerProfile.fromMap(Map<String, Object?> map) {
    return ServerProfile(
      id: map['id'] as String,
      name: map['name'] as String,
      baseUrl: map['base_url'] as String,
      apiPrefix: (map['api_prefix'] as String?) ?? '',
      serverType: ServerType.fromString((map['server_type'] as String?) ?? 'jellyfin'),
      userId: map['user_id'] as String,
      username: map['username'] as String,
      allowInsecureSsl: ((map['allow_insecure_ssl'] as int?) ?? 0) == 1,
      isActive: ((map['is_active'] as int?) ?? 0) == 1,
      createdAt: (map['created_at'] as int?) ?? 0,
    );
  }
}

/// Normalizes a user-entered server URL: trims whitespace, adds http:// if no scheme,
/// and strips trailing slashes.
String normalizeServerUrl(String raw) {
  var url = raw.trim();
  if (url.isEmpty) return '';
  if (!url.startsWith('http://') && !url.startsWith('https://')) {
    url = 'http://$url';
  }
  while (url.endsWith('/')) {
    url = url.substring(0, url.length - 1);
  }
  return url;
}
