import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/download_task_v4.dart';
import '../models/server_profile.dart';

class AppDatabase {
  AppDatabase._(this._db);

  final Database _db;

  static Future<AppDatabase> open({
    String? customPath,
    DatabaseFactory? factory,
  }) async {
    final dbFactory = factory ?? databaseFactory;
    final path = customPath ?? p.join(await getDatabasesPath(), 'velox.db');
    final db = await dbFactory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 5,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE servers (
              id TEXT PRIMARY KEY,
              name TEXT NOT NULL,
              base_url TEXT NOT NULL,
              api_prefix TEXT NOT NULL DEFAULT '',
              server_type TEXT NOT NULL,
              user_id TEXT NOT NULL,
              username TEXT NOT NULL,
              allow_insecure_ssl INTEGER NOT NULL DEFAULT 0,
              is_active INTEGER NOT NULL DEFAULT 0,
              created_at INTEGER NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE downloads (
              id TEXT PRIMARY KEY,
              server_id TEXT NOT NULL,
              server_name TEXT NOT NULL,
              item_id TEXT NOT NULL,
              media_source_id TEXT NOT NULL,
              title TEXT NOT NULL,
              series_name TEXT,
              season_number INTEGER,
              episode_number INTEGER,
              media_type TEXT NOT NULL,
              remote_url TEXT NOT NULL,
              local_video_path TEXT NOT NULL,
              local_poster_path TEXT,
              subtitles_json TEXT NOT NULL DEFAULT '[]',
              status TEXT NOT NULL,
              bytes_downloaded INTEGER NOT NULL DEFAULT 0,
              total_bytes INTEGER NOT NULL DEFAULT 0,
              runtime_ticks INTEGER NOT NULL DEFAULT 0,
              resume_position_ticks INTEGER NOT NULL DEFAULT 0,
              pending_sync INTEGER NOT NULL DEFAULT 0,
              offline_played INTEGER NOT NULL DEFAULT 0,
              error_message TEXT,
              created_at INTEGER NOT NULL,
              UNIQUE(server_id, item_id, media_source_id)
            )
          ''');
          await db.execute('''
            CREATE TABLE settings (
              key TEXT PRIMARY KEY,
              value TEXT NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE search_history (
              query TEXT PRIMARY KEY,
              updated_at INTEGER NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE translations (
              cache_key TEXT PRIMARY KEY,
              translated_text TEXT NOT NULL,
              created_at INTEGER NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE home_cache (
              server_id TEXT PRIMARY KEY,
              payload TEXT NOT NULL,
              updated_at INTEGER NOT NULL
            )
          ''');
        },
        onUpgrade: (db, oldVersion, newVersion) async {
          if (oldVersion < 2) {
            await db.execute(
              'ALTER TABLE downloads ADD COLUMN pending_sync INTEGER NOT NULL DEFAULT 0',
            );
            await db.execute(
              'ALTER TABLE downloads ADD COLUMN offline_played INTEGER NOT NULL DEFAULT 0',
            );
          }
          if (oldVersion < 3) {
            await db.execute('''
              CREATE TABLE IF NOT EXISTS settings (
                key TEXT PRIMARY KEY,
                value TEXT NOT NULL
              )
            ''');
          }
          if (oldVersion < 4) {
            await db.execute('''
              CREATE TABLE IF NOT EXISTS search_history (
                query TEXT PRIMARY KEY,
                updated_at INTEGER NOT NULL
              )
            ''');
            await db.execute('''
              CREATE TABLE IF NOT EXISTS translations (
                cache_key TEXT PRIMARY KEY,
                translated_text TEXT NOT NULL,
                created_at INTEGER NOT NULL
              )
            ''');
          }
          if (oldVersion < 5) {
            await db.execute('''
              CREATE TABLE IF NOT EXISTS home_cache (
                server_id TEXT PRIMARY KEY,
                payload TEXT NOT NULL,
                updated_at INTEGER NOT NULL
              )
            ''');
          }
        },
      ),
    );
    return AppDatabase._(db);
  }

  Future<void> close() => _db.close();

  // --- Home Feed Cache ---

  Future<String?> getHomeCache(String serverId) async {
    final rows = await _db.query(
      'home_cache',
      where: 'server_id = ?',
      whereArgs: [serverId],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first['payload'] as String?;
  }

  Future<void> saveHomeCache(String serverId, String payload) async {
    await _db.insert(
      'home_cache',
      {
        'server_id': serverId,
        'payload': payload,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // --- Settings ---

  Future<String?> getSetting(String key) async {
    final rows = await _db.query(
      'settings',
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first['value'] as String?;
  }

  Future<void> setSetting(String key, String value) async {
    await _db.insert(
      'settings',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // --- Search History ---

  Future<List<String>> getSearchHistory({int limit = 20}) async {
    final rows = await _db.query(
      'search_history',
      orderBy: 'updated_at DESC',
      limit: limit,
    );
    return rows.map((r) => r['query'] as String).toList();
  }

  Future<void> addSearchHistory(String rawQuery) async {
    final q = rawQuery.trim();
    if (q.isEmpty) return;
    await _db.insert(
      'search_history',
      {'query': q, 'updated_at': DateTime.now().millisecondsSinceEpoch},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    // Keep at most 20 recent entries
    await _db.rawDelete('''
      DELETE FROM search_history
      WHERE query NOT IN (
        SELECT query FROM search_history ORDER BY updated_at DESC LIMIT 20
      )
    ''');
  }

  Future<void> deleteSearchHistoryItem(String query) async {
    await _db.delete('search_history', where: 'query = ?', whereArgs: [query]);
  }

  Future<void> clearSearchHistory() async {
    await _db.delete('search_history');
  }

  // --- Translations Cache ---

  Future<String?> getTranslation(String cacheKey) async {
    final rows = await _db.query(
      'translations',
      where: 'cache_key = ?',
      whereArgs: [cacheKey],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first['translated_text'] as String?;
  }

  Future<void> saveTranslation(String cacheKey, String translatedText) async {
    await _db.insert(
      'translations',
      {
        'cache_key': cacheKey,
        'translated_text': translatedText,
        'created_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // --- Servers ---

  Future<List<ServerProfile>> getServers() async {
    final rows = await _db.query('servers', orderBy: 'created_at ASC');
    return rows.map(ServerProfile.fromMap).toList();
  }

  Future<ServerProfile?> getActiveServer() async {
    final rows = await _db.query('servers', where: 'is_active = 1', limit: 1);
    if (rows.isNotEmpty) return ServerProfile.fromMap(rows.first);
    final all = await getServers();
    return all.isEmpty ? null : all.first;
  }

  Future<void> upsertServer(ServerProfile server) async {
    await _db.transaction((txn) async {
      if (server.isActive) {
        await txn.update('servers', {'is_active': 0});
      }
      await txn.insert(
        'servers',
        server.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  Future<void> setActiveServer(String serverId) async {
    await _db.transaction((txn) async {
      await txn.update('servers', {'is_active': 0});
      await txn.update(
        'servers',
        {'is_active': 1},
        where: 'id = ?',
        whereArgs: [serverId],
      );
    });
  }

  Future<void> deleteServer(String serverId) async {
    await _db.delete('servers', where: 'id = ?', whereArgs: [serverId]);
    final active = await getActiveServer();
    if (active != null && !active.isActive) {
      await setActiveServer(active.id);
    }
  }

  // --- Downloads ---

  Future<List<DownloadTask>> getDownloads() async {
    final rows = await _db.query('downloads', orderBy: 'created_at DESC');
    return rows.map(DownloadTask.fromMap).toList();
  }

  Future<List<DownloadTask>> getPendingSyncDownloads() async {
    final rows = await _db.query(
      'downloads',
      where: 'pending_sync = 1',
      orderBy: 'created_at ASC',
    );
    return rows.map(DownloadTask.fromMap).toList();
  }

  Future<DownloadTask?> findDownload({
    required String serverId,
    required String itemId,
    required String mediaSourceId,
  }) async {
    final rows = await _db.query(
      'downloads',
      where: 'server_id = ? AND item_id = ? AND media_source_id = ?',
      whereArgs: [serverId, itemId, mediaSourceId],
      limit: 1,
    );
    return rows.isEmpty ? null : DownloadTask.fromMap(rows.first);
  }

  Future<void> upsertDownload(DownloadTask task) async {
    await _db.insert(
      'downloads',
      task.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> updateDownloadProgress({
    required String id,
    required DownloadStatus status,
    required int bytesDownloaded,
    required int totalBytes,
    String? errorMessage,
  }) async {
    await _db.update(
      'downloads',
      {
        'status': status.name,
        'bytes_downloaded': bytesDownloaded,
        'total_bytes': totalBytes,
        'error_message': errorMessage,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> updateDownloadResumePosition({
    required String id,
    required int positionTicks,
    bool markPendingSync = true,
    bool offlinePlayed = false,
  }) async {
    await _db.update(
      'downloads',
      {
        'resume_position_ticks': positionTicks,
        if (markPendingSync) 'pending_sync': 1,
        if (offlinePlayed) 'offline_played': 1,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> markDownloadSynced(String id) async {
    await _db.update(
      'downloads',
      {'pending_sync': 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> deleteDownload(String id) async {
    await _db.delete('downloads', where: 'id = ?', whereArgs: [id]);
  }
}
