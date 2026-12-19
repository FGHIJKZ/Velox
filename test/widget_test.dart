import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kinostream/core/i18n/app_strings_v1_4_1.dart';
import 'package:kinostream/core/models/download_task_v4.dart';
import 'package:kinostream/core/providers.dart';
import 'package:kinostream/core/services/update_checker_v1_4_2.dart';
import 'package:kinostream/features/downloads/download_controller_v4.dart';
import 'package:kinostream/main.dart';

class _EmptyServersNotifier extends ServersNotifier {
  @override
  Future<ServersState> build() async =>
      const ServersState(servers: [], activeServer: null);
}

class _NoopUpdateController extends AppUpdateControllerV142 {
  @override
  Future<AppUpdateInfoV142?> checkForUpdate() async => null;
}

class _NoopDownloadController extends DownloadControllerV4 {
  @override
  Future<List<DownloadTask>> build() async => const [];

  @override
  Future<int> syncPendingProgress() async => 0;
}

class _ThaiLanguageNotifier extends AppLanguageNotifierV141 {
  @override
  AppLanguage build() => AppLanguage.th;
}

class _AutoTranslateOnNotifier extends AutoTranslateOverviewNotifierV141 {
  @override
  bool build() => true;
}

void main() {
  testWidgets('Velox v1.4.2 splash animates and reveals Thai welcome screen',
      (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          serversProvider.overrideWith(_EmptyServersNotifier.new),
          appUpdateProviderV142.overrideWith(_NoopUpdateController.new),
          downloadControllerProviderV4.overrideWith(_NoopDownloadController.new),
          appLanguageProviderV141.overrideWith(_ThaiLanguageNotifier.new),
          autoTranslateOverviewProviderV141
              .overrideWith(_AutoTranslateOnNotifier.new),
          isAndroidTvProvider.overrideWith((ref) async => false),
        ],
        child: const KinoStreamApp(),
      ),
    );
    // Splash wordmark appears immediately on boot
    expect(find.text('VELOX'), findsOneWidget);
    // After animation settles (~1.22s), splash dismisses cleanly into Home
    await tester.pumpAndSettle();

    expect(find.text('VELOX'), findsNothing);
    expect(find.text('ยินดีต้อนรับสู่ Velox'), findsOneWidget);
    expect(find.text('ขอหนัง'), findsOneWidget);
  });
}
