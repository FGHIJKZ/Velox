import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kinostream/core/services/update_checker_v1_6_3.dart';

void main() {
  test('UpdateCheckerV163 detects newer SemVer versionCode and ignores same/older', () {
    final newer = UpdateCheckerV163.parseIfNewer(
      jsonEncode({
        'versionCode': 10604,
        'versionName': '1.6.4',
        'apkUrl':
            'https://raw.githubusercontent.com/FGHIJKZ/Velox/main/releases/velox_v1.6.4.apk',
        'notes': 'test',
      }),
    );
    expect(newer, isNotNull);
    expect(newer!.versionCode, 10604);
    expect(newer.versionName, '1.6.4');

    final same = UpdateCheckerV163.parseIfNewer(
      jsonEncode({
        'versionCode': 10603,
        'versionName': '1.6.3',
        'apkUrl':
            'https://raw.githubusercontent.com/FGHIJKZ/Velox/main/releases/velox_v1.6.3.apk',
        'notes': 'same',
      }),
    );
    expect(same, isNull);
    expect(UpdateCheckerV163.currentVersionCode, 10603);
    expect(UpdateCheckerV163.currentVersionName, '1.6.3');
  });
}
