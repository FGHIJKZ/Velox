import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kinostream/core/services/update_checker_v1_4_10.dart';

void main() {
  test('UpdateCheckerV1410 detects newer versionCode and ignores same/older', () {
    final newer = UpdateCheckerV1410.parseIfNewer(
      jsonEncode({
        'versionCode': 151,
        'versionName': '1.4.11',
        'apkUrl':
            'https://raw.githubusercontent.com/FGHIJKZ/Velox/main/releases/velox_v1.4.11.apk',
        'notes': 'test',
      }),
    );
    expect(newer, isNotNull);
    expect(newer!.versionCode, 151);
    expect(newer.versionName, '1.4.11');

    final same = UpdateCheckerV1410.parseIfNewer(
      jsonEncode({
        'versionCode': 150,
        'versionName': '1.4.10',
        'apkUrl':
            'https://raw.githubusercontent.com/FGHIJKZ/Velox/main/releases/velox_v1.4.10.apk',
        'notes': 'same',
      }),
    );
    expect(same, isNull);
    expect(UpdateCheckerV1410.currentVersionCode, 150);
    expect(UpdateCheckerV1410.currentVersionName, '1.4.10');
  });
}
