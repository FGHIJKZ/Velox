import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kinostream/core/services/update_checker_v1_4_5.dart';

void main() {
  test('UpdateCheckerV145 detects newer versionCode and ignores same/older', () {
    final newer = UpdateCheckerV145.parseIfNewer(
      jsonEncode({
        'versionCode': 146,
        'versionName': '1.4.6',
        'apkUrl':
            'https://raw.githubusercontent.com/FGHIJKZ/Velox/main/releases/velox_v1.4.6.apk',
        'notes': 'test',
      }),
    );
    expect(newer, isNotNull);
    expect(newer!.versionCode, 146);
    expect(newer.versionName, '1.4.6');

    final same = UpdateCheckerV145.parseIfNewer(
      jsonEncode({
        'versionCode': 145,
        'versionName': '1.4.5',
        'apkUrl':
            'https://raw.githubusercontent.com/FGHIJKZ/Velox/main/releases/velox_v1.4.5.apk',
        'notes': 'same',
      }),
    );
    expect(same, isNull);
    expect(UpdateCheckerV145.currentVersionCode, 145);
    expect(UpdateCheckerV145.currentVersionName, '1.4.5');
  });
}
