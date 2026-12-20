import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kinostream/core/services/update_checker_v1_7_0.dart';

void main() {
  test('UpdateCheckerV170 detects newer SemVer versionCode and ignores same/older', () {
    final newer = UpdateCheckerV170.parseIfNewer(
      jsonEncode({
        'versionCode': 10701,
        'versionName': '1.7.1',
        'apkUrl':
            'https://raw.githubusercontent.com/FGHIJKZ/Velox/main/releases/velox_v1.7.1.apk',
        'notes': 'test',
      }),
    );
    expect(newer, isNotNull);
    expect(newer!.versionCode, 10701);
    expect(newer.versionName, '1.7.1');

    final same = UpdateCheckerV170.parseIfNewer(
      jsonEncode({
        'versionCode': 10700,
        'versionName': '1.7.0',
        'apkUrl':
            'https://raw.githubusercontent.com/FGHIJKZ/Velox/main/releases/velox_v1.7.0.apk',
        'notes': 'same',
      }),
    );
    expect(same, isNull);
    expect(UpdateCheckerV170.currentVersionCode, 10700);
    expect(UpdateCheckerV170.currentVersionName, '1.7.0');
  });
}
