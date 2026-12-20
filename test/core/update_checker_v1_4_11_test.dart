import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kinostream/core/services/update_checker_v1_4_11.dart';

void main() {
  test('UpdateCheckerV1411 detects newer versionCode and ignores same/older', () {
    final newer = UpdateCheckerV1411.parseIfNewer(
      jsonEncode({
        'versionCode': 152,
        'versionName': '1.4.12',
        'apkUrl':
            'https://raw.githubusercontent.com/FGHIJKZ/Velox/main/releases/velox_v1.4.12.apk',
        'notes': 'test',
      }),
    );
    expect(newer, isNotNull);
    expect(newer!.versionCode, 152);
    expect(newer.versionName, '1.4.12');

    final same = UpdateCheckerV1411.parseIfNewer(
      jsonEncode({
        'versionCode': 151,
        'versionName': '1.4.11',
        'apkUrl':
            'https://raw.githubusercontent.com/FGHIJKZ/Velox/main/releases/velox_v1.4.11.apk',
        'notes': 'same',
      }),
    );
    expect(same, isNull);
    expect(UpdateCheckerV1411.currentVersionCode, 151);
    expect(UpdateCheckerV1411.currentVersionName, '1.4.11');
  });
}
