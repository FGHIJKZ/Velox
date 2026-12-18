import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/download_task.dart';
import '../models/server_profile.dart';

class AppDatabase {
  AppDatabase._(this._db);

  final Database _db;

  static Future<AppDatabase> open({
    String? customPath,
    DatabaseFactory? factory,
  }) async {
    final dbFactory = factory ?? databaseFactory;
    final path = customPath ?? p.join(await getDatabasesPath(), 'kinostream.db');
    final db = await dbFactory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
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
              error_message TEXT,
              created_at INTEGER NOT NULL,
              UNIQUE(server_id, item_id, media_source_id)
            )
          ''');
        },
      ),
    );
    return AppDatabase._(db);
  }

  Future<void> close() => _db.close();

  // --- Servers ---

  Future<List<ServerProfile>> getServers() async {
    final rows = await _db.query('servers', orderBy: 'created_at ASC');
    return rows.map(ServerProfile.fromMap).toList();
  }

  Future<ServerProfile?> getActiveServer() async {
    final rows = await _db.query(
      'servers',
      where: 'is_active = 1',
      limit: 1,
    );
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

  /// Deletes the server profile only. Downloaded local files and records remain intact.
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
  }) async {
    await _db.update(
      'downloads',
      {'resume_position_ticks': positionTicks},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> deleteDownload(String id) async {
    await _db.delete('downloads', where: 'id = ?', whereArgs: [id]);
  }
}
