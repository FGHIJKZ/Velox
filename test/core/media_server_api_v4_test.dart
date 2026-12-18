import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kinostream/core/api/media_server_api_v4.dart';
import 'package:kinostream/core/models/media_item_v4.dart';
import 'package:kinostream/core/models/server_profile.dart';

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.handler);

  final ResponseBody Function(RequestOptions options) handler;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return handler(options);
  }
}

void main() {
  test('probeServer detects Jellyfin at root and Emby at /emby fallback', () async {
    final jellyfinDio = Dio()
      ..httpClientAdapter = _FakeAdapter((opts) {
        if (opts.path.endsWith('/System/Info/Public') &&
            !opts.path.contains('/emby/')) {
          return ResponseBody.fromString(
            '{"ProductName":"Jellyfin Server","ServerName":"My JF","Version":"10.10.0"}',
            200,
            headers: {Headers.contentTypeHeader: ['application/json']},
          );
        }
        return ResponseBody.fromString('Not Found', 404);
      });

    final jf = await MediaServerApi.probeServer(
      '192.168.1.50:8096/',
      dio: jellyfinDio,
    );
    expect(jf.serverType, ServerType.jellyfin);
    expect(jf.apiPrefix, '');

    final embyDio = Dio()
      ..httpClientAdapter = _FakeAdapter((opts) {
        if (opts.path.endsWith('/emby/System/Info/Public')) {
          return ResponseBody.fromString(
            '{"ProductName":"Emby Server","ServerName":"Living Room Emby","Version":"4.8.10"}',
            200,
            headers: {Headers.contentTypeHeader: ['application/json']},
          );
        }
        return ResponseBody.fromString('Not Found', 404);
      });

    final emby = await MediaServerApi.probeServer(
      'https://nas.home:8920',
      dio: embyDio,
    );
    expect(emby.serverType, ServerType.emby);
    expect(emby.apiPrefix, '/emby');
  });

  test('MediaItem parses Chapters, introSkipWindow, and IsFavorite', () {
    final item = MediaItem.fromJson({
      'Id': 'ep1',
      'Name': 'Pilot',
      'Type': 'Episode',
      'UserData': {'Played': true, 'IsFavorite': true},
      'Chapters': [
        {'Name': 'Recap', 'StartPositionTicks': 0},
        {
          'Name': 'Intro',
          'StartPositionTicks': 30 * kTicksPerSecond,
          'MarkerType': 'IntroStart',
        },
        {
          'Name': 'Main',
          'StartPositionTicks': 120 * kTicksPerSecond,
          'MarkerType': 'IntroEnd',
        },
      ],
    });

    expect(item.played, isTrue);
    expect(item.isFavorite, isTrue);
    expect(item.chapters.length, 3);
    final intro = item.introSkipWindow;
    expect(intro, isNotNull);
    expect(intro!.start, const Duration(seconds: 30));
    expect(intro.end, const Duration(seconds: 120));
  });

  test('URL builders prefer DirectStreamUrl and redact api_key', () {
    const embyServer = ServerProfile(
      id: 's1',
      name: 'Emby',
      baseUrl: 'https://nas.home:8920',
      apiPrefix: '/emby',
      serverType: ServerType.emby,
      userId: 'u1',
      username: 'admin',
      allowInsecureSsl: false,
      isActive: true,
      createdAt: 0,
    );
    final api = MediaServerApi(
      server: embyServer,
      token: 'tok123',
      deviceId: 'dev1',
      deviceName: 'Pixel',
    );

    const sourceWithDirect = MediaSource(
      id: 'src1',
      name: '4K',
      container: 'mkv',
      directStreamUrl:
          '/emby/videos/item9/original.mkv?DeviceId=dev1&MediaSourceId=src1',
    );
    expect(
      api.buildDirectStreamUrl('item9', 'src1', source: sourceWithDirect),
      'https://nas.home:8920/emby/videos/item9/original.mkv?DeviceId=dev1&MediaSourceId=src1&api_key=tok123',
    );
    expect(
      redactSecretsInText('Error https://nas:8920/stream?api_key=secret999&a=1'),
      'Error https://nas:8920/stream?api_key=***&a=1',
    );
  });
}
