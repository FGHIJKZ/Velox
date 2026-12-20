import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kinostream/core/services/update_checker_v1_5_0.dart';

void main() {
  test('UpdateCheckerV150 detects newer SemVer versionCode and ignores same/older', () {
    final newer = UpdateCheckerV150.parseIfNewer(
      jsonEncode({
        'versionCode': 10501,
        'versionName': '1.5.1',
        'apkUrl':
            'https://raw.githubusercontent.com/FGHIJKZ/Velox/main/releases/velox_v1.5.1.apk',
        'notes': 'test',
      }),
    );
    expect(newer, isNotNull);
    expect(newer!.versionCode, 10501);
    expect(newer.versionName, '1.5.1');

    final same = UpdateCheckerV150.parseIfNewer(
      jsonEncode({
        'versionCode': 10500,
        'versionName': '1.5.0',
        'apkUrl':
            'https://raw.githubusercontent.com/FGHIJKZ/Velox/main/releases/velox_v1.5.0.apk',
        'notes': 'same',
      }),
    );
    expect(same, isNull);
    expect(UpdateCheckerV150.currentVersionCode, 10500);
    expect(UpdateCheckerV150.currentVersionName, '1.5.0');
  });
}
