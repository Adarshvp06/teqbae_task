import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:teqbae_task/core/routes/route_names.dart';
import 'package:teqbae_task/core/routes/route_paths.dart';
import 'package:teqbae_task/features/attendance/presentation/attendance_screen.dart';
import 'package:teqbae_task/features/dashboard/presentation/dashboard_screen.dart';
import 'package:teqbae_task/features/dev_tools/presentation/dev_tools_screen.dart';
import 'package:teqbae_task/features/leave/presentation/leave_form_screen.dart';
import 'package:teqbae_task/features/leave/presentation/leave_screen.dart';
import 'package:teqbae_task/features/navigation/view/navigation_screen.dart';
import 'package:teqbae_task/features/profile/presentation/profile_screen.dart';
import 'package:teqbae_task/features/splashscreen/view/splash_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation: RoutePath.splash,
    debugLogDiagnostics: kDebugMode,
    routes: [
      GoRoute(
        path: RoutePath.splash,
        name: RouteNames.splash,
        builder: (context, state) => const SplashScreen(),
      ),
      if (kDebugMode)
        GoRoute(
          path: RoutePath.devTools,
          name: RouteNames.devTools,
          builder: (context, state) => const DevToolsScreen(),
        ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            NavigationScreen(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePath.dashboard,
                name: RouteNames.dashboard,
                builder: (context, state) => const DashboardScreen(),
                routes: [
                  GoRoute(
                    path: RoutePath.attendance,
                    name: RouteNames.attendance,
                    builder: (context, state) => const AttendanceScreen(),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePath.leave,
                name: RouteNames.leave,
                builder: (context, state) => const LeaveScreen(),
                routes: [
                  GoRoute(
                    path: RoutePath.applyLeave,
                    name: RouteNames.applyLeave,
                    builder: (context, state) => const LeaveFormScreen(),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePath.profile,
                name: RouteNames.profile,
                builder: (context, state) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
