import 'package:flutter_test/flutter_test.dart';
import 'package:kinostream/core/storage/app_database_v6.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  group('AppDatabase v6 (search history & translations cache)', () {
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
      await db.addSearchHistory('Dune'); // bumps to top

      final history = await db.getSearchHistory();
      expect(history, ['Dune', 'Interstellar']);

      await db.deleteSearchHistoryItem('Dune');
      expect(await db.getSearchHistory(), ['Interstellar']);

      await db.clearSearchHistory();
      expect(await db.getSearchHistory(), isEmpty);
    });

    test('caches and retrieves translated overviews', () async {
      expect(await db.getTranslation('th_key1'), isNull);
      await db.saveTranslation('th_key1', 'เรื่องย่อภาษาไทย');
      expect(await db.getTranslation('th_key1'), 'เรื่องย่อภาษาไทย');
      expect(await db.getTranslation('en_key1'), isNull);
    });
  });
}
