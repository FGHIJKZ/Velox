import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kinostream/core/services/update_checker_v1_6_2.dart';

void main() {
  test('UpdateCheckerV162 detects newer SemVer versionCode and ignores same/older', () {
    final newer = UpdateCheckerV162.parseIfNewer(
      jsonEncode({
        'versionCode': 10603,
        'versionName': '1.6.3',
        'apkUrl':
            'https://raw.githubusercontent.com/FGHIJKZ/Velox/main/releases/velox_v1.6.3.apk',
        'notes': 'test',
      }),
    );
    expect(newer, isNotNull);
    expect(newer!.versionCode, 10603);
    expect(newer.versionName, '1.6.3');

    final same = UpdateCheckerV162.parseIfNewer(
      jsonEncode({
        'versionCode': 10602,
        'versionName': '1.6.2',
        'apkUrl':
            'https://raw.githubusercontent.com/FGHIJKZ/Velox/main/releases/velox_v1.6.2.apk',
        'notes': 'same',
      }),
    );
    expect(same, isNull);
    expect(UpdateCheckerV162.currentVersionCode, 10602);
    expect(UpdateCheckerV162.currentVersionName, '1.6.2');
  });
}
