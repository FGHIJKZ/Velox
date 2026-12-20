import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kinostream/core/services/update_checker_v1_4_9.dart';

void main() {
  test('UpdateCheckerV149 detects newer versionCode and ignores same/older', () {
    final newer = UpdateCheckerV149.parseIfNewer(
      jsonEncode({
        'versionCode': 150,
        'versionName': '1.5.0',
        'apkUrl':
            'https://raw.githubusercontent.com/FGHIJKZ/Velox/main/releases/velox_v1.5.0.apk',
        'notes': 'test',
      }),
    );
    expect(newer, isNotNull);
    expect(newer!.versionCode, 150);
    expect(newer.versionName, '1.5.0');

    final same = UpdateCheckerV149.parseIfNewer(
      jsonEncode({
        'versionCode': 149,
        'versionName': '1.4.9',
        'apkUrl':
            'https://raw.githubusercontent.com/FGHIJKZ/Velox/main/releases/velox_v1.4.9.apk',
        'notes': 'same',
      }),
    );
    expect(same, isNull);
    expect(UpdateCheckerV149.currentVersionCode, 149);
    expect(UpdateCheckerV149.currentVersionName, '1.4.9');
  });
}
