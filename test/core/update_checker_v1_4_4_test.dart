import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kinostream/core/services/update_checker_v1_4_4.dart';

void main() {
  test('UpdateCheckerV144 detects newer versionCode and ignores same/older', () {
    final newer = UpdateCheckerV144.parseIfNewer(
      jsonEncode({
        'versionCode': 145,
        'versionName': '1.4.5',
        'apkUrl':
            'https://raw.githubusercontent.com/FGHIJKZ/Velox/main/releases/velox_v1.4.5.apk',
        'notes': 'test',
      }),
    );
    expect(newer, isNotNull);
    expect(newer!.versionCode, 145);
    expect(newer.versionName, '1.4.5');

    final same = UpdateCheckerV144.parseIfNewer(
      jsonEncode({
        'versionCode': 144,
        'versionName': '1.4.4',
        'apkUrl':
            'https://raw.githubusercontent.com/FGHIJKZ/Velox/main/releases/velox_v1.4.4.apk',
        'notes': 'same',
      }),
    );
    expect(same, isNull);
    expect(UpdateCheckerV144.currentVersionCode, 144);
    expect(UpdateCheckerV144.currentVersionName, '1.4.4');
  });
}
