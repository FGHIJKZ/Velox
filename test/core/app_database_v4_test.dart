import 'package:flutter_test/flutter_test.dart';
import 'package:kinostream/core/models/download_task_v4.dart';
import 'package:kinostream/core/models/server_profile.dart';
import 'package:kinostream/core/storage/app_database_v4.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  test('normalizeServerUrl adds http scheme and strips trailing slashes', () {
    expect(normalizeServerUrl('192.168.1.10:8096/'), 'http://192.168.1.10:8096');
    expect(normalizeServerUrl('  https://media.example.com/// '), 'https://media.example.com');
    expect(normalizeServerUrl('http://nas.local:8096/jellyfin/'), 'http://nas.local:8096/jellyfin');
    expect(normalizeServerUrl(''), '');
  });

  group('AppDatabase v4', () {
    late AppDatabase db;

    setUp(() async {
      db = await AppDatabase.open(
        customPath: inMemoryDatabasePath,
        factory: databaseFactoryFfi,
      );
    });

    tearDown(() async {
      await db.close();
    });

    test('tracks pending offline sync & clears after sync', () async {
      const s1 = ServerProfile(
        id: 's1',
        name: 'Home Jellyfin',
        baseUrl: 'http://192.168.1.2:8096',
        apiPrefix: '',
        serverType: ServerType.jellyfin,
        userId: 'u1',
        username: 'alice',
        allowInsecureSsl: false,
        isActive: true,
        createdAt: 1000,
      );
      await db.upsertServer(s1);

      const d1 = DownloadTask(
        id: 'd1',
        serverId: 's1',
        serverName: 'Home Jellyfin',
        itemId: 'item-1',
        mediaSourceId: 'src-4k',
        title: 'Dune',
        mediaType: 'Movie',
        remoteUrl: 'http://192.168.1.2:8096/Videos/item-1/stream',
        localVideoPath: '/tmp/dune.mkv',
        status: DownloadStatus.completed,
        bytesDownloaded: 1000,
        totalBytes: 1000,
        createdAt: 3000,
      );
      await db.upsertDownload(d1);

      await db.updateDownloadResumePosition(
        id: 'd1',
        positionTicks: 90000000,
        markPendingSync: true,
        offlinePlayed: true,
      );

      final pending = await db.getPendingSyncDownloads();
      expect(pending.length, 1);
      expect(pending.first.resumePositionTicks, 90000000);
      expect(pending.first.offlinePlayed, isTrue);

      await db.markDownloadSynced('d1');
      expect(await db.getPendingSyncDownloads(), isEmpty);
    });
  });
}
