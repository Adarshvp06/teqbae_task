import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:teqbae_task/core/theme/app_theme.dart';
import 'package:teqbae_task/core/routes/app_router.dart';
import 'package:teqbae_task/core/config/app_config.dart';
import 'package:teqbae_task/core/database/app_database.dart';
import 'package:teqbae_task/core/database/cache_store.dart';
import 'package:teqbae_task/core/database/database_provider.dart';
import 'package:teqbae_task/core/widgets/startup_error_app.dart';
import 'package:teqbae_task/features/dev_tools/data/dev_settings_controller.dart';
import 'package:teqbae_task/features/dev_tools/domain/dev_settings.dart';
import 'package:teqbae_task/features/attendance/presentation/sync_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final Database database;
  final DevSettings? devSettings;
  try {
    database = await openAppDatabase(
      factory: databaseFactory,
      // One file per employee, so that nobody sees or sends another's data.
      path: p.join(
        await getDatabasesPath(),
        'workspace_${AppConfig.employeeId}.db',
      ),
    );
    devSettings = kDebugMode
        ? await loadDevSettings(CacheStore(database))
        : null;
  } catch (e, stackTrace) {
    FlutterError.reportError(
      FlutterErrorDetails(exception: e, stack: stackTrace),
    );
    runApp(const StartupErrorApp(onRetry: main));
    return;
  }

  runApp(
    // Riverpod retries failed providers by default. Retrying is decided by the
    // sync service and the user instead, so failures show up straight away.
    ProviderScope(
      retry: (retryCount, error) => null,
      overrides: [
        databaseProvider.overrideWithValue(database),
        if (devSettings != null) ...devToolsOverrides(devSettings),
      ],
      child: const MyApp(),
    ),
  );
}

/// Lets a message appear on whichever page is open.
final _messengerKey = GlobalKey<ScaffoldMessengerState>();

class MyApp extends ConsumerWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    // Starts automatic syncing and keeps it alive as long as the app is open.
    ref.listen(syncControllerProvider, (previous, next) {
      final notice = next.notice;
      if (notice == null || identical(notice, previous?.notice)) return;
      _messengerKey.currentState
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(notice.message)));
    });

    return ScreenUtilInit(
      // Without this, text becomes huge in landscape.
      minTextAdapt: true,
      designSize: const Size(375, 812),
      builder: (context, child) {
        return MaterialApp.router(
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: AppTheme.theme,
          title: 'REBS HRMS',
          debugShowCheckedModeBanner: false,
          scaffoldMessengerKey: _messengerKey,
          routerConfig: router,
        );
      },
    );
  }
}
