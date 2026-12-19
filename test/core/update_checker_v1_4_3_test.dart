import 'package:flutter_test/flutter_test.dart';
import 'package:kinostream/core/services/update_checker_v1_4_3.dart';
import 'package:kinostream/shared/widgets/update_dialog_v1_4_3.dart';

void main() {
  group('UpdateCheckerV143', () {
    test('returns update info when remote versionCode > 143', () {
      const json = '''
      {
        "versionCode": 144,
        "versionName": "1.4.4",
        "apkUrl": "https://raw.githubusercontent.com/FGHIJKZ/Velox/main/releases/velox_v1.4.4.apk",
        "notes": "เพิ่มใหม่:\\n• ทดสอบ"
      }
      ''';
      final info = UpdateCheckerV143.parseIfNewer(json);
      expect(info, isNotNull);
      expect(info!.versionCode, 144);
      expect(info.versionName, '1.4.4');
    });

    test('returns null when remote versionCode <= 143', () {
      const json = '''
      {
        "versionCode": 143,
        "versionName": "1.4.3",
        "apkUrl": "https://raw.githubusercontent.com/FGHIJKZ/Velox/main/releases/velox_v1.4.3.apk"
      }
      ''';
      expect(UpdateCheckerV143.parseIfNewer(json), isNull);
    });

    test('parseUpdateNotes splits categorized sections cleanly', () {
      const notes = 'เพิ่มใหม่:\n• แคชหน้าแรก\nปรับปรุง:\n• คลังสื่อ';
      final sections = parseUpdateNotes(notes);
      expect(sections.length, 2);
    });
  });
}
