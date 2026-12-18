import 'package:flutter_test/flutter_test.dart';
import 'package:kinostream/core/services/update_checker_v4.dart';
import 'package:kinostream/shared/widgets/update_dialog_v4.dart';

void main() {
  test('parseIfNewer compares against versionCode 120', () {
    const manifest = '''
    {
      "versionCode": 121,
      "versionName": "1.2.1",
      "apkUrl": "https://raw.githubusercontent.com/FGHIJKZ/Velox/main/releases/velox_v5.apk",
      "notes": "แก้ไข\\n• แก้บั๊ก"
    }
    ''';

    final newer = UpdateCheckerV4.parseIfNewer(manifest, currentVersionCode: 120);
    expect(newer, isNotNull);
    expect(newer!.versionCode, 121);
    expect(UpdateCheckerV4.parseIfNewer(manifest, currentVersionCode: 121), isNull);
  });

  test('parseUpdateNotes splits categorized Thai headings and bullets', () {
    const notes = '''
เพิ่มใหม่
• ข้าม Intro อัตโนมัติ
• ย่อจอเล็ก PiP

แก้ไข
• แก้สีตัวหนังสือ SnackBar
''';
    final sections = parseUpdateNotes(notes);
    expect(sections.length, 2);
    expect(sections[0].title, 'เพิ่มใหม่');
    expect(sections[0].items, ['ข้าม Intro อัตโนมัติ', 'ย่อจอเล็ก PiP']);
    expect(sections[1].title, 'แก้ไข');
    expect(sections[1].items, ['แก้สีตัวหนังสือ SnackBar']);
  });
}
