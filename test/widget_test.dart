import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kinostream/core/models/download_task_v4.dart';
import 'package:kinostream/core/providers.dart';
import 'package:kinostream/core/services/update_checker_v4.dart';
import 'package:kinostream/features/downloads/download_controller_v4.dart';
import 'package:kinostream/main.dart';

class _EmptyServersNotifier extends ServersNotifier {
  @override
  Future<ServersState> build() async =>
      const ServersState(servers: [], activeServer: null);
}

class _NoopUpdateController extends AppUpdateControllerV4 {
  @override
  Future<AppUpdateInfoV4?> checkForUpdate() async => null;
}

class _NoopDownloadController extends DownloadControllerV4 {
  @override
  Future<List<DownloadTask>> build() async => const [];

  @override
  Future<int> syncPendingProgress() async => 0;
}

void main() {
  testWidgets('Velox v4 boots into Home welcome state when no server is saved',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          serversProvider.overrideWith(_EmptyServersNotifier.new),
          appUpdateProviderV4.overrideWith(_NoopUpdateController.new),
          downloadControllerProviderV4.overrideWith(_NoopDownloadController.new),
          isAndroidTvProvider.overrideWith((ref) async => false),
        ],
        child: const KinoStreamApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Welcome to Velox'), findsOneWidget);
    expect(find.text('Add Server'), findsOneWidget);
    expect(find.text('Open Downloads'), findsOneWidget);
  });
}
