import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kinostream/core/services/update_checker_v1_4_7.dart';

void main() {
  test('UpdateCheckerV147 detects newer versionCode and ignores same/older', () {
    final newer = UpdateCheckerV147.parseIfNewer(
      jsonEncode({
        'versionCode': 148,
        'versionName': '1.4.8',
        'apkUrl':
            'https://raw.githubusercontent.com/FGHIJKZ/Velox/main/releases/velox_v1.4.8.apk',
        'notes': 'test',
      }),
    );
    expect(newer, isNotNull);
    expect(newer!.versionCode, 148);
    expect(newer.versionName, '1.4.8');

    final same = UpdateCheckerV147.parseIfNewer(
      jsonEncode({
        'versionCode': 147,
        'versionName': '1.4.7',
        'apkUrl':
            'https://raw.githubusercontent.com/FGHIJKZ/Velox/main/releases/velox_v1.4.7.apk',
        'notes': 'same',
      }),
    );
    expect(same, isNull);
    expect(UpdateCheckerV147.currentVersionCode, 147);
    expect(UpdateCheckerV147.currentVersionName, '1.4.7');
  });
}
