import 'package:flutter_test/flutter_test.dart';
import 'package:kinostream/core/models/download_task.dart';
import 'package:kinostream/core/models/server_profile.dart';
import 'package:kinostream/core/storage/app_database.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  test('normalizeServerUrl adds http scheme and strips trailing slashes', () {
    expect(normalizeServerUrl('192.168.1.10:8096/'), 'http://192.168.1.10:8096');
    expect(normalizeServerUrl('  https://media.example.com/// '), 'https://media.example.com');
    expect(normalizeServerUrl('http://nas.local:8096/jellyfin/'), 'http://nas.local:8096/jellyfin');
    expect(normalizeServerUrl(''), '');
  });

  group('AppDatabase', () {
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

    test('switches active server and keeps downloads when server is deleted', () async {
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
      const s2 = ServerProfile(
        id: 's2',
        name: 'Emby NAS',
        baseUrl: 'https://emby.local:8920',
        apiPrefix: '/emby',
        serverType: ServerType.emby,
        userId: 'u2',
        username: 'bob',
        allowInsecureSsl: true,
        isActive: true,
        createdAt: 2000,
      );

      await db.upsertServer(s1);
      await db.upsertServer(s2);

      expect((await db.getActiveServer())?.id, 's2');
      expect((await db.getActiveServer())?.apiBaseUrl, 'https://emby.local:8920/emby');

      const d1 = DownloadTask(
        id: 'd1',
        serverId: 's2',
        serverName: 'Emby NAS',
        itemId: 'item-1',
        mediaSourceId: 'src-4k',
        title: 'Dune',
        mediaType: 'Movie',
        remoteUrl: 'https://emby.local:8920/emby/Videos/item-1/stream',
        localVideoPath: '/tmp/dune.mkv',
        status: DownloadStatus.completed,
        bytesDownloaded: 1000,
        totalBytes: 1000,
        createdAt: 3000,
      );
      await db.upsertDownload(d1);

      await db.deleteServer('s2');
      expect((await db.getActiveServer())?.id, 's1');

      final downloads = await db.getDownloads();
      expect(downloads.length, 1);
      expect(downloads.first.id, 'd1');

      await db.updateDownloadResumePosition(id: 'd1', positionTicks: 50000000);
      final found = await db.findDownload(
        serverId: 's2',
        itemId: 'item-1',
        mediaSourceId: 'src-4k',
      );
      expect(found?.resumePositionTicks, 50000000);
    });
  });
}
