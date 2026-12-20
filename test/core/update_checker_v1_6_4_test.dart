import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kinostream/core/services/update_checker_v1_6_4.dart';

void main() {
  test('UpdateCheckerV164 detects newer SemVer versionCode and ignores same/older', () {
    final newer = UpdateCheckerV164.parseIfNewer(
      jsonEncode({
        'versionCode': 10605,
        'versionName': '1.6.5',
        'apkUrl':
            'https://raw.githubusercontent.com/FGHIJKZ/Velox/main/releases/velox_v1.6.5.apk',
        'notes': 'test',
      }),
    );
    expect(newer, isNotNull);
    expect(newer!.versionCode, 10605);
    expect(newer.versionName, '1.6.5');

    final same = UpdateCheckerV164.parseIfNewer(
      jsonEncode({
        'versionCode': 10604,
        'versionName': '1.6.4',
        'apkUrl':
            'https://raw.githubusercontent.com/FGHIJKZ/Velox/main/releases/velox_v1.6.4.apk',
        'notes': 'same',
      }),
    );
    expect(same, isNull);
    expect(UpdateCheckerV164.currentVersionCode, 10604);
    expect(UpdateCheckerV164.currentVersionName, '1.6.4');
  });
}
