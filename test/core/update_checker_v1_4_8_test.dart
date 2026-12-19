import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kinostream/core/services/update_checker_v1_4_8.dart';

void main() {
  test('UpdateCheckerV148 detects newer versionCode and ignores same/older', () {
    final newer = UpdateCheckerV148.parseIfNewer(
      jsonEncode({
        'versionCode': 149,
        'versionName': '1.4.9',
        'apkUrl':
            'https://raw.githubusercontent.com/FGHIJKZ/Velox/main/releases/velox_v1.4.9.apk',
        'notes': 'test',
      }),
    );
    expect(newer, isNotNull);
    expect(newer!.versionCode, 149);
    expect(newer.versionName, '1.4.9');

    final same = UpdateCheckerV148.parseIfNewer(
      jsonEncode({
        'versionCode': 148,
        'versionName': '1.4.8',
        'apkUrl':
            'https://raw.githubusercontent.com/FGHIJKZ/Velox/main/releases/velox_v1.4.8.apk',
        'notes': 'same',
      }),
    );
    expect(same, isNull);
    expect(UpdateCheckerV148.currentVersionCode, 148);
    expect(UpdateCheckerV148.currentVersionName, '1.4.8');
  });
}
