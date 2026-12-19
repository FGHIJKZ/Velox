import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kinostream/core/i18n/app_strings_v5.dart';
import 'package:kinostream/core/models/download_task_v4.dart';
import 'package:kinostream/core/providers.dart';
import 'package:kinostream/core/services/update_checker_v5.dart';
import 'package:kinostream/features/downloads/download_controller_v4.dart';
import 'package:kinostream/main.dart';

class _EmptyServersNotifier extends ServersNotifier {
  @override
  Future<ServersState> build() async =>
      const ServersState(servers: [], activeServer: null);
}

class _NoopUpdateController extends AppUpdateControllerV5 {
  @override
  Future<AppUpdateInfoV5?> checkForUpdate() async => null;
}

class _NoopDownloadController extends DownloadControllerV4 {
  @override
  Future<List<DownloadTask>> build() async => const [];

  @override
  Future<int> syncPendingProgress() async => 0;
}

class _ThaiLanguageNotifier extends AppLanguageNotifierV5 {
  @override
  AppLanguage build() => AppLanguage.th;
}

void main() {
  testWidgets('Velox v5 boots in Thai welcome state when Thai language is set',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          serversProvider.overrideWith(_EmptyServersNotifier.new),
          appUpdateProviderV5.overrideWith(_NoopUpdateController.new),
          downloadControllerProviderV4.overrideWith(_NoopDownloadController.new),
          appLanguageProviderV5.overrideWith(_ThaiLanguageNotifier.new),
          isAndroidTvProvider.overrideWith((ref) async => false),
        ],
        child: const KinoStreamApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('ยินดีต้อนรับสู่ Velox'), findsOneWidget);
    expect(find.text('เพิ่มเซิร์ฟเวอร์'), findsOneWidget);
    expect(find.text('เปิดไฟล์ดาวน์โหลด'), findsOneWidget);
  });
}
