import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kinostream/core/i18n/app_strings_v1_4_4.dart';
import 'package:kinostream/core/models/download_task_v4.dart';
import 'package:kinostream/core/providers.dart';
import 'package:kinostream/core/services/update_checker_v1_4_10.dart';
import 'package:kinostream/features/downloads/download_controller_v4.dart';
import 'package:kinostream/main.dart';

class _EmptyServersNotifier extends ServersNotifier {
  @override
  Future<ServersState> build() async =>
      const ServersState(servers: [], activeServer: null);
}

class _NoopUpdateController extends AppUpdateControllerV1410 {
  @override
  Future<AppUpdateInfoV1410?> checkForUpdate() async => null;
}

class _NoopDownloadController extends DownloadControllerV4 {
  @override
  Future<List<DownloadTask>> build() async => const [];

  @override
  Future<int> syncPendingProgress() async => 0;
}

class _ThaiLanguageNotifier extends AppLanguageNotifierV144 {
  @override
  AppLanguage build() => AppLanguage.th;
}

class _AutoTranslateOnNotifier extends AutoTranslateOverviewNotifierV144 {
  @override
  bool build() => true;
}

void main() {
  testWidgets('Velox v1.4.10 smart splash animates and reveals welcome screen',
      (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          serversProvider.overrideWith(_EmptyServersNotifier.new),
          appUpdateProviderV1410.overrideWith(_NoopUpdateController.new),
          downloadControllerProviderV4.overrideWith(_NoopDownloadController.new),
          appLanguageProviderV144.overrideWith(_ThaiLanguageNotifier.new),
          autoTranslateOverviewProviderV144
              .overrideWith(_AutoTranslateOnNotifier.new),
          isAndroidTvProvider.overrideWith((ref) async => false),
        ],
        child: const KinoStreamApp(),
      ),
    );
    expect(find.text('VELOX'), findsOneWidget);
    await tester.pumpAndSettle();

    expect(find.text('VELOX'), findsNothing);
    expect(find.text('ยินดีต้อนรับสู่ Velox'), findsOneWidget);
    expect(find.text('ขอหนัง'), findsOneWidget);
  });
}
