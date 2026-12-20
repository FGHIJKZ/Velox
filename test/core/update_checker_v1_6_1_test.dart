import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kinostream/core/services/update_checker_v1_6_1.dart';

void main() {
  test('UpdateCheckerV161 detects newer SemVer versionCode and ignores same/older', () {
    final newer = UpdateCheckerV161.parseIfNewer(
      jsonEncode({
        'versionCode': 10602,
        'versionName': '1.6.2',
        'apkUrl':
            'https://raw.githubusercontent.com/FGHIJKZ/Velox/main/releases/velox_v1.6.2.apk',
        'notes': 'test',
      }),
    );
    expect(newer, isNotNull);
    expect(newer!.versionCode, 10602);
    expect(newer.versionName, '1.6.2');

    final same = UpdateCheckerV161.parseIfNewer(
      jsonEncode({
        'versionCode': 10601,
        'versionName': '1.6.1',
        'apkUrl':
            'https://raw.githubusercontent.com/FGHIJKZ/Velox/main/releases/velox_v1.6.1.apk',
        'notes': 'same',
      }),
    );
    expect(same, isNull);
    expect(UpdateCheckerV161.currentVersionCode, 10601);
    expect(UpdateCheckerV161.currentVersionName, '1.6.1');
  });
}
