import 'package:flutter_test/flutter_test.dart';
import 'package:kinostream/core/storage/app_database_v1_4_3.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  group('AppDatabase v1.4.3 (search history, translations, home_cache)', () {
    late AppDatabase db;

    setUp(() async {
      db = await AppDatabase.open(customPath: inMemoryDatabasePath);
    });

    tearDown(() async {
      await db.close();
    });

    test('persists, orders, deletes, and clears search history', () async {
      await db.addSearchHistory('Dune');
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await db.addSearchHistory('Interstellar');
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await db.addSearchHistory('Dune');

      expect(await db.getSearchHistory(), ['Dune', 'Interstellar']);
      await db.deleteSearchHistoryItem('Dune');
      expect(await db.getSearchHistory(), ['Interstellar']);
      await db.clearSearchHistory();
      expect(await db.getSearchHistory(), isEmpty);
    });

    test('caches and retrieves translated overviews and home feed cache',
        () async {
      await db.saveTranslation('th_key1', 'เรื่องย่อภาษาไทย');
      expect(await db.getTranslation('th_key1'), 'เรื่องย่อภาษาไทย');

      expect(await db.getHomeCache('srv1'), isNull);
      await db.saveHomeCache('srv1', '{"views":[]}');
      expect(await db.getHomeCache('srv1'), '{"views":[]}');
    });
  });
}
