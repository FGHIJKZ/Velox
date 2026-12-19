import 'package:flutter_test/flutter_test.dart';
import 'package:kinostream/core/api/media_server_api_v6.dart';
import 'package:kinostream/core/api/seerr_api_v6.dart';
import 'package:kinostream/core/models/media_item_v6.dart';
import 'package:kinostream/core/services/overview_translator_v6.dart';

void main() {
  group('MediaItem v6 helpers', () {
    test('effectiveYear falls back to premiereDate when productionYear is null', () {
      final item = MediaItem.fromJson({
        'Id': '1',
        'Name': 'Test Movie',
        'Type': 'Movie',
        'PremiereDate': '2024-05-10T00:00:00Z',
      });
      expect(item.productionYear, isNull);
      expect(item.effectiveYear, 2024);
      expect(item.yearOrTypeLabel, '2024');
    });

    test('detects introSkipWindow and creditsSkipStart from chapters', () {
      final item = MediaItem.fromJson({
        'Id': 'ep1',
        'Name': 'Episode 1',
        'Type': 'Episode',
        'RunTimeTicks': 2400 * kTicksPerSecond,
        'Chapters': [
          {'Name': 'Intro', 'StartPositionTicks': 30 * kTicksPerSecond},
          {'Name': 'Act 1', 'StartPositionTicks': 120 * kTicksPerSecond},
          {'Name': 'End Credits', 'StartPositionTicks': 2200 * kTicksPerSecond},
        ],
      });
      final intro = item.introSkipWindow;
      expect(intro, isNotNull);
      expect(intro!.start, const Duration(seconds: 30));
      expect(intro.end, const Duration(seconds: 120));
      expect(item.creditsSkipStart, const Duration(seconds: 2200));
    });
  });

  group('SeerrMediaItem parsing', () {
    test('parses movie and tv results with availability status', () {
      final movie = SeerrMediaItem.fromJson({
        'id': 693134,
        'mediaType': 'movie',
        'title': 'Dune: Part Two',
        'releaseDate': '2024-02-27',
        'posterPath': '/abc.jpg',
        'voteAverage': 8.3,
        'mediaInfo': {'status': 5},
      });
      expect(movie.id, 693134);
      expect(movie.releaseYear, '2024');
      expect(movie.isAvailable, isTrue);
      expect(movie.isPending, isFalse);
      expect(movie.posterUrl, 'https://image.tmdb.org/t/p/w342/abc.jpg');
    });

    test('redactSecretsInText redacts api_key query param', () {
      const raw = 'Failed https://srv/stream?Static=true&api_key=abc12345&foo=1';
      expect(
        redactSecretsInText(raw),
        'Failed https://srv/stream?Static=true&api_key=***&foo=1',
      );
    });
  });

  group('OverviewTranslatorV6', () {
    test('detects when translation is needed for Thai vs English', () {
      expect(
        OverviewTranslatorV6.needsTranslation('Hello world', targetLang: 'th'),
        isTrue,
      );
      expect(
        OverviewTranslatorV6.needsTranslation('สวัสดีชาวโลก', targetLang: 'th'),
        isFalse,
      );
      expect(
        OverviewTranslatorV6.needsTranslation('สวัสดีชาวโลก', targetLang: 'en'),
        isTrue,
      );
    });
  });
}
