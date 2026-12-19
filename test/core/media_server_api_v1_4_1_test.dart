import 'package:flutter_test/flutter_test.dart';
import 'package:kinostream/core/api/media_server_api_v1_4_7.dart';
import 'package:kinostream/core/models/media_item_v1_4_6.dart';

void main() {
  group('MediaItem v1.4.1 deduplication & metadata', () {
    test('deduplicateMediaItems merges Thai + English duplicates by TMDB ID', () {
      final a = MediaItem.fromJson({
        'Id': '101',
        'Name': 'เดดพูล & วูล์ฟเวอรีน',
        'Type': 'Movie',
        'ProductionYear': 2024,
        'ProviderIds': {'Tmdb': '533535'},
      });
      final b = MediaItem.fromJson({
        'Id': '102',
        'Name': 'Deadpool & Wolverine',
        'Type': 'Movie',
        'ProductionYear': 2024,
        'ProviderIds': {'Tmdb': '533535'},
      });
      final c = MediaItem.fromJson({
        'Id': '201',
        'Name': 'Dune: Part Two',
        'Type': 'Movie',
        'ProductionYear': 2024,
        'ProviderIds': {'Tmdb': '693134'},
      });

      final merged = deduplicateMediaItems([a, b, c]);
      expect(merged.length, 2);
      expect(merged.first.id, '101');
      expect(merged.first.alternateItemIds, ['101', '102']);
      expect(merged.first.versionCount, 2);
      expect(merged[1].id, '201');
    });

    test('parses Series episodeCount and Logo image tag', () {
      final s = MediaItem.fromJson({
        'Id': 's1',
        'Name': 'River of No Return',
        'Type': 'Series',
        'RecursiveItemCount': 21,
        'ImageTags': {'Primary': 'p1', 'Logo': 'l1'},
      });
      expect(s.isSeries, isTrue);
      expect(s.episodeCount, 21);
      expect(s.logoImageTag, 'l1');
    });

    test('redactSecretsInText redacts api_key query param', () {
      const raw = 'Failed https://srv/stream?Static=true&api_key=abc12345&foo=1';
      expect(
        redactSecretsInText(raw),
        'Failed https://srv/stream?Static=true&api_key=***&foo=1',
      );
    });
  });
}
