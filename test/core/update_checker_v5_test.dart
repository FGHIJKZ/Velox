import 'package:flutter_test/flutter_test.dart';
import 'package:kinostream/core/services/update_checker_v5.dart';
import 'package:kinostream/shared/widgets/update_dialog_v5.dart';

void main() {
  test('parseIfNewer compares against versionCode 121', () {
    const manifest = '''
    {
      "versionCode": 122,
      "versionName": "1.2.2",
      "apkUrl": "https://raw.githubusercontent.com/FGHIJKZ/Velox/main/releases/velox_v6.apk",
      "notes": "แก้ไข\\n• แก้บั๊ก"
    }
    ''';

    final newer = UpdateCheckerV5.parseIfNewer(manifest, currentVersionCode: 121);
    expect(newer, isNotNull);
    expect(newer!.versionCode, 122);
    expect(UpdateCheckerV5.parseIfNewer(manifest, currentVersionCode: 122), isNull);
  });

  test('parseUpdateNotes splits categorized Thai headings and bullets', () {
    const notes = '''
เพิ่มใหม่
• รองรับภาษาไทยเต็มรูปแบบ

ปรับปรุง
• ยกระดับดีไซน์ทุกหน้าจอ
''';
    final sections = parseUpdateNotes(notes);
    expect(sections.length, 2);
    expect(sections[0].title, 'เพิ่มใหม่');
    expect(sections[0].items, ['รองรับภาษาไทยเต็มรูปแบบ']);
    expect(sections[1].title, 'ปรับปรุง');
    expect(sections[1].items, ['ยกระดับดีไซน์ทุกหน้าจอ']);
  });
}
