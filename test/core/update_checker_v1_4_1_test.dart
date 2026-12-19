import 'package:flutter_test/flutter_test.dart';
import 'package:kinostream/core/services/update_checker_v1_4_1.dart';
import 'package:kinostream/shared/widgets/update_dialog_v1_4_1.dart';

void main() {
  group('UpdateCheckerV141', () {
    test('returns update info when remote versionCode > 141', () {
      const json = '''
      {
        "versionCode": 142,
        "versionName": "1.4.2",
        "apkUrl": "https://raw.githubusercontent.com/FGHIJKZ/Velox/main/releases/velox_v1.4.2.apk",
        "notes": "เพิ่มใหม่:\\n• ทดสอบ"
      }
      ''';
      final info = UpdateCheckerV141.parseIfNewer(json);
      expect(info, isNotNull);
      expect(info!.versionCode, 142);
      expect(info.versionName, '1.4.2');
    });

    test('returns null when remote versionCode <= 141', () {
      const json = '''
      {
        "versionCode": 141,
        "versionName": "1.4.1",
        "apkUrl": "https://raw.githubusercontent.com/FGHIJKZ/Velox/main/releases/velox_v1.4.1.apk"
      }
      ''';
      expect(UpdateCheckerV141.parseIfNewer(json), isNull);
    });

    test('parseUpdateNotes splits categorized sections cleanly', () {
      const notes = 'เพิ่มใหม่:\n• รายการโปรด\nปรับปรุง:\n• หน้าหลักกระชับ\nแก้ไข:\n• ภาษาไทย';
      final sections = parseUpdateNotes(notes);
      expect(sections.length, 3);
      expect(sections[0].title, 'เพิ่มใหม่');
      expect(sections[1].title, 'ปรับปรุง');
      expect(sections[2].title, 'แก้ไข');
    });
  });
}
