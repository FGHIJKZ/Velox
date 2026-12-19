import 'package:flutter_test/flutter_test.dart';
import 'package:kinostream/core/services/update_checker_v6.dart';
import 'package:kinostream/shared/widgets/update_dialog_v6.dart';

void main() {
  group('UpdateCheckerV6', () {
    test('returns update info when remote versionCode > 130', () {
      const json = '''
      {
        "versionCode": 131,
        "versionName": "1.3.1",
        "apkUrl": "https://raw.githubusercontent.com/FGHIJKZ/Velox/main/releases/velox_v7.apk",
        "notes": "เพิ่มใหม่:\\n• ทดสอบ"
      }
      ''';
      final info = UpdateCheckerV6.parseIfNewer(json);
      expect(info, isNotNull);
      expect(info!.versionCode, 131);
      expect(info.versionName, '1.3.1');
    });

    test('returns null when remote versionCode <= 130', () {
      const json = '''
      {
        "versionCode": 130,
        "versionName": "1.3.0",
        "apkUrl": "https://raw.githubusercontent.com/FGHIJKZ/Velox/main/releases/velox_v6.apk"
      }
      ''';
      expect(UpdateCheckerV6.parseIfNewer(json), isNull);
    });

    test('parseUpdateNotes splits categorized sections cleanly', () {
      const notes = 'เพิ่มใหม่:\n• ขอหนัง\nปรับปรุง:\n• ไอคอนใหม่\nแก้ไข:\n• แจ้งอัปเดต';
      final sections = parseUpdateNotes(notes);
      expect(sections.length, 3);
      expect(sections[0].title, 'เพิ่มใหม่');
      expect(sections[1].title, 'ปรับปรุง');
      expect(sections[2].title, 'แก้ไข');
    });
  });
}
