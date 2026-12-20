import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kinostream/core/services/update_checker_v1_6_5.dart';

void main() {
  test('UpdateCheckerV165 detects newer SemVer versionCode and ignores same/older', () {
    final newer = UpdateCheckerV165.parseIfNewer(
      jsonEncode({
        'versionCode': 10606,
        'versionName': '1.6.6',
        'apkUrl':
            'https://raw.githubusercontent.com/FGHIJKZ/Velox/main/releases/velox_v1.6.6.apk',
        'notes': 'test',
      }),
    );
    expect(newer, isNotNull);
    expect(newer!.versionCode, 10606);
    expect(newer.versionName, '1.6.6');

    final same = UpdateCheckerV165.parseIfNewer(
      jsonEncode({
        'versionCode': 10605,
        'versionName': '1.6.5',
        'apkUrl':
            'https://raw.githubusercontent.com/FGHIJKZ/Velox/main/releases/velox_v1.6.5.apk',
        'notes': 'same',
      }),
    );
    expect(same, isNull);
    expect(UpdateCheckerV165.currentVersionCode, 10605);
    expect(UpdateCheckerV165.currentVersionName, '1.6.5');
  });
}
