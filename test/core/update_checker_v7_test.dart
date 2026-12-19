import 'package:flutter_test/flutter_test.dart';
import 'package:kinostream/core/services/update_checker_v7.dart';
import 'package:kinostream/shared/widgets/update_dialog_v7.dart';

void main() {
  group('UpdateCheckerV7', () {
    test('returns update info when remote versionCode > 140', () {
      const json = '''
      {
        "versionCode": 141,
        "versionName": "1.4.1",
        "apkUrl": "https://raw.githubusercontent.com/FGHIJKZ/Velox/main/releases/velox_v8.apk",
        "notes": "เพิ่มใหม่:\\n• ทดสอบ"
      }
      ''';
      final info = UpdateCheckerV7.parseIfNewer(json);
      expect(info, isNotNull);
      expect(info!.versionCode, 141);
      expect(info.versionName, '1.4.1');
    });

    test('returns null when remote versionCode <= 140', () {
      const json = '''
      {
        "versionCode": 140,
        "versionName": "1.4.0",
        "apkUrl": "https://raw.githubusercontent.com/FGHIJKZ/Velox/main/releases/velox_v7.apk"
      }
      ''';
      expect(UpdateCheckerV7.parseIfNewer(json), isNull);
    });

    test('parseUpdateNotes splits categorized sections cleanly', () {
      const notes =
          'เพิ่มใหม่:\n• Top 10 ยอดนิยม\nปรับปรุง:\n• ธีม OLED Indigo\nแก้ไข:\n• ปรับระยะขอบ';
      final sections = parseUpdateNotes(notes);
      expect(sections.length, 3);
      expect(sections[0].title, 'เพิ่มใหม่');
      expect(sections[1].title, 'ปรับปรุง');
      expect(sections[2].title, 'แก้ไข');
    });
  });
}
