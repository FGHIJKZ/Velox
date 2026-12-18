import 'package:flutter_test/flutter_test.dart';
import 'package:kinostream/core/services/update_checker_v2.dart';

void main() {
  test('parseIfNewer returns update only when remote versionCode is strictly greater', () {
    const manifest = '''
    {
      "versionCode": 3,
      "versionName": "1.0.2",
      "apkUrl": "https://raw.githubusercontent.com/FGHIJKZ/Velox/main/releases/velox_v3.apk",
      "notes": "Bug fixes"
    }
    ''';

    final newer = UpdateCheckerV2.parseIfNewer(manifest, currentVersionCode: 2);
    expect(newer, isNotNull);
    expect(newer!.versionCode, 3);
    expect(newer.versionName, '1.0.2');
    expect(newer.notes, 'Bug fixes');

    final same = UpdateCheckerV2.parseIfNewer(manifest, currentVersionCode: 3);
    expect(same, isNull);

    final older = UpdateCheckerV2.parseIfNewer(manifest, currentVersionCode: 4);
    expect(older, isNull);
  });

  test('parseIfNewer returns null for invalid or incomplete JSON', () {
    expect(UpdateCheckerV2.parseIfNewer('not json', currentVersionCode: 1), isNull);
    expect(
      UpdateCheckerV2.parseIfNewer('{"versionCode": 5, "versionName": "2.0"}', currentVersionCode: 1),
      isNull,
    );
  });
}
