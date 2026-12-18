import 'package:flutter_test/flutter_test.dart';
import 'package:kinostream/core/services/update_checker_v3.dart';

void main() {
  test('parseIfNewer returns update only when remote versionCode is strictly greater', () {
    const manifest = '''
    {
      "versionCode": 4,
      "versionName": "1.1.1",
      "apkUrl": "https://raw.githubusercontent.com/FGHIJKZ/Velox/main/releases/velox_v4.apk",
      "notes": "Improvements"
    }
    ''';

    final newer = UpdateCheckerV3.parseIfNewer(manifest, currentVersionCode: 3);
    expect(newer, isNotNull);
    expect(newer!.versionCode, 4);
    expect(newer.versionName, '1.1.1');

    expect(UpdateCheckerV3.parseIfNewer(manifest, currentVersionCode: 4), isNull);
    expect(UpdateCheckerV3.parseIfNewer(manifest, currentVersionCode: 5), isNull);
  });

  test('parseIfNewer returns null for invalid or incomplete JSON', () {
    expect(UpdateCheckerV3.parseIfNewer('not json', currentVersionCode: 1), isNull);
    expect(
      UpdateCheckerV3.parseIfNewer('{"versionCode": 5, "versionName": "2.0"}', currentVersionCode: 1),
      isNull,
    );
  });
}
