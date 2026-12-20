import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:media_kit/media_kit.dart';

import 'app/router.dart';
import 'app/theme_v1_6_5.dart';
import 'core/api/ssl_trust_registry.dart';
import 'core/providers.dart';
import 'core/storage/app_database_v1_4_3.dart';
import 'features/splash/splash_overlay_v1_6_0.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  HttpOverrides.global = KinoHttpOverrides();

  final db = await AppDatabase.open();
  final servers = await db.getServers();
  SslTrustRegistry.syncFromUrls(
    servers.where((s) => s.allowInsecureSsl).map((s) => s.baseUrl),
  );

  runApp(
    ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
      ],
      child: const KinoStreamApp(),
    ),
  );
}

class KinoStreamApp extends StatefulWidget {
  const KinoStreamApp({super.key});

  @override
  State<KinoStreamApp> createState() => _KinoStreamAppState();
}

class _KinoStreamAppState extends State<KinoStreamApp> {
  late final _router = createAppRouter();

  @override
  Widget build(BuildContext context) {
    final darkTheme = buildVeloxDarkThemeV165();
    return MaterialApp.router(
      title: 'Velox',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.dark,
      theme: darkTheme,
      darkTheme: darkTheme,
      routerConfig: _router,
      builder: (_, child) => SplashOverlayV160(
        child: child ?? const SizedBox.shrink(),
      ),
    );
  }
}
