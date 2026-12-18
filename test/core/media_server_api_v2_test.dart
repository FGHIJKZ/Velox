import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kinostream/core/api/media_server_api_v2.dart';
import 'package:kinostream/core/models/media_item_v2.dart';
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
    expect(jf.serverName, 'My JF');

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
    expect(emby.serverName, 'Living Room Emby');
  });

  test('URL builders prefer DirectStreamUrl, handle HLS, subtitles, and redact api_key', () {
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
      directStreamUrl: '/emby/videos/item9/original.mkv?DeviceId=dev1&MediaSourceId=src1',
    );
    expect(
      api.buildDirectStreamUrl('item9', 'src1', source: sourceWithDirect),
      'https://nas.home:8920/emby/videos/item9/original.mkv?DeviceId=dev1&MediaSourceId=src1&api_key=tok123',
    );

    const sourceNoDirect = MediaSource(id: 'src1', name: '1080p', container: 'mkv');
    expect(
      api.buildDirectStreamUrl('item9', 'src1', source: sourceNoDirect, playSessionId: 'ps1'),
      'https://nas.home:8920/emby/Videos/item9/stream.mkv?Static=true&MediaSourceId=src1&DeviceId=dev1&PlaySessionId=ps1&api_key=tok123',
    );

    expect(
      api.buildTranscodingUrl('/emby/videos/item9/master.m3u8?PlaySessionId=abc'),
      'https://nas.home:8920/emby/videos/item9/master.m3u8?PlaySessionId=abc&api_key=tok123',
    );

    const sub = MediaStream(
      index: 3,
      type: 'Subtitle',
      codec: 'ass',
      language: 'tha',
      isExternal: true,
    );
    expect(
      api.buildExternalSubtitleUrl('item9', 'src1', sub),
      'https://nas.home:8920/emby/Videos/item9/src1/Subtitles/3/0/Stream.ass?api_key=tok123',
    );

    expect(
      redactSecretsInText('Failed to open https://nas:8920/stream?Static=true&api_key=secret999&x=1'),
      'Failed to open https://nas:8920/stream?Static=true&api_key=***&x=1',
    );
  });
}
