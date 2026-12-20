import 'package:flutter_test/flutter_test.dart';
import 'package:kinostream/features/player/yamby_track_drawer_v1_6_5.dart';

void main() {
  test('formatYambyTrackLabels maps Thai & multilingual tracks cleanly', () {
    final th = formatYambyTrackLabels(
      language: 'tha',
      title: 'Thai',
      codec: 'subrip',
      isThai: true,
    );
    expect(th.primary, 'ไทย (subrip)');
    expect(th.secondary, 'Thai');

    final jp = formatYambyTrackLabels(
      language: 'jpn',
      title: 'Japanese (AI)',
      codec: 'application/x-subrip',
      isThai: true,
    );
    expect(jp.primary, 'ญี่ปุ่น (subrip)');
    expect(jp.secondary, 'Japanese (AI)');

    final idFallback = formatYambyTrackLabels(
      language: '',
      title: 'Bahasa Indonesia',
      codec: 'srt',
      isThai: true,
    );
    expect(idFallback.primary, 'อินโดนีเซีย (subrip)');
    expect(idFallback.secondary, 'Bahasa Indonesia');
  });
}
