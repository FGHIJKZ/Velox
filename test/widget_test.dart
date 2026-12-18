import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kinostream/core/providers.dart';
import 'package:kinostream/core/services/update_checker_v3.dart';
import 'package:kinostream/main.dart';

class _EmptyServersNotifier extends ServersNotifier {
  @override
  Future<ServersState> build() async =>
      const ServersState(servers: [], activeServer: null);
}

class _NoopUpdateController extends AppUpdateControllerV3 {
  @override
  Future<AppUpdateInfoV3?> checkForUpdate() async => null;
}

void main() {
  testWidgets('Velox v3 boots into Home welcome state when no server is saved',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          serversProvider.overrideWith(_EmptyServersNotifier.new),
          appUpdateProviderV3.overrideWith(_NoopUpdateController.new),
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
