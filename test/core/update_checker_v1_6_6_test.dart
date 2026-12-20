import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kinostream/core/services/update_checker_v1_6_6.dart';

void main() {
  test('UpdateCheckerV166 detects newer SemVer versionCode and ignores same/older', () {
    final newer = UpdateCheckerV166.parseIfNewer(
      jsonEncode({
        'versionCode': 10607,
        'versionName': '1.6.7',
        'apkUrl':
            'https://raw.githubusercontent.com/FGHIJKZ/Velox/main/releases/velox_v1.6.7.apk',
        'notes': 'test',
      }),
    );
    expect(newer, isNotNull);
    expect(newer!.versionCode, 10607);
    expect(newer.versionName, '1.6.7');

    final same = UpdateCheckerV166.parseIfNewer(
      jsonEncode({
        'versionCode': 10606,
        'versionName': '1.6.6',
        'apkUrl':
            'https://raw.githubusercontent.com/FGHIJKZ/Velox/main/releases/velox_v1.6.6.apk',
        'notes': 'same',
      }),
    );
    expect(same, isNull);
    expect(UpdateCheckerV166.currentVersionCode, 10606);
    expect(UpdateCheckerV166.currentVersionName, '1.6.6');
  });
}
