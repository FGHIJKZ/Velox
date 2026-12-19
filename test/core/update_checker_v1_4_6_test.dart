import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kinostream/core/services/update_checker_v1_4_6.dart';

void main() {
  test('UpdateCheckerV146 detects newer versionCode and ignores same/older', () {
    final newer = UpdateCheckerV146.parseIfNewer(
      jsonEncode({
        'versionCode': 147,
        'versionName': '1.4.7',
        'apkUrl':
            'https://raw.githubusercontent.com/FGHIJKZ/Velox/main/releases/velox_v1.4.7.apk',
        'notes': 'test',
      }),
    );
    expect(newer, isNotNull);
    expect(newer!.versionCode, 147);
    expect(newer.versionName, '1.4.7');

    final same = UpdateCheckerV146.parseIfNewer(
      jsonEncode({
        'versionCode': 146,
        'versionName': '1.4.6',
        'apkUrl':
            'https://raw.githubusercontent.com/FGHIJKZ/Velox/main/releases/velox_v1.4.6.apk',
        'notes': 'same',
      }),
    );
    expect(same, isNull);
    expect(UpdateCheckerV146.currentVersionCode, 146);
    expect(UpdateCheckerV146.currentVersionName, '1.4.6');
  });
}
