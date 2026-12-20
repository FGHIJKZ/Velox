import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kinostream/core/services/update_checker_v1_6_0.dart';

void main() {
  test('UpdateCheckerV160 detects newer SemVer versionCode and ignores same/older', () {
    final newer = UpdateCheckerV160.parseIfNewer(
      jsonEncode({
        'versionCode': 10601,
        'versionName': '1.6.1',
        'apkUrl':
            'https://raw.githubusercontent.com/FGHIJKZ/Velox/main/releases/velox_v1.6.1.apk',
        'notes': 'test',
      }),
    );
    expect(newer, isNotNull);
    expect(newer!.versionCode, 10601);
    expect(newer.versionName, '1.6.1');

    final same = UpdateCheckerV160.parseIfNewer(
      jsonEncode({
        'versionCode': 10600,
        'versionName': '1.6.0',
        'apkUrl':
            'https://raw.githubusercontent.com/FGHIJKZ/Velox/main/releases/velox_v1.6.0.apk',
        'notes': 'same',
      }),
    );
    expect(same, isNull);
    expect(UpdateCheckerV160.currentVersionCode, 10600);
    expect(UpdateCheckerV160.currentVersionName, '1.6.0');
  });
}
