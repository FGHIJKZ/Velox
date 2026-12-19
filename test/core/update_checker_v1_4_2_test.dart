import 'package:flutter_test/flutter_test.dart';
import 'package:kinostream/core/services/update_checker_v1_4_2.dart';
import 'package:kinostream/shared/widgets/update_dialog_v1_4_2.dart';

void main() {
  group('UpdateCheckerV142', () {
    test('returns update info when remote versionCode > 142', () {
      const json = '''
      {
        "versionCode": 143,
        "versionName": "1.4.3",
        "apkUrl": "https://raw.githubusercontent.com/FGHIJKZ/Velox/main/releases/velox_v1.4.3.apk",
        "notes": "เพิ่มใหม่:\\n• ทดสอบ"
      }
      ''';
      final info = UpdateCheckerV142.parseIfNewer(json);
      expect(info, isNotNull);
      expect(info!.versionCode, 143);
      expect(info.versionName, '1.4.3');
    });

    test('returns null when remote versionCode <= 142', () {
      const json = '''
      {
        "versionCode": 142,
        "versionName": "1.4.2",
        "apkUrl": "https://raw.githubusercontent.com/FGHIJKZ/Velox/main/releases/velox_v1.4.2.apk"
      }
      ''';
      expect(UpdateCheckerV142.parseIfNewer(json), isNull);
    });

    test('parseUpdateNotes splits categorized sections cleanly', () {
      const notes =
          'เพิ่มใหม่:\n• อนิเมชันเปิดแอป\nปรับปรุง:\n• อนิเมชันการกด';
      final sections = parseUpdateNotes(notes);
      expect(sections.length, 2);
      expect(sections[0].title, 'เพิ่มใหม่');
      expect(sections[1].title, 'ปรับปรุง');
    });
  });
}
