import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:teqbae_task/core/routes/route_names.dart';
import 'package:teqbae_task/core/routes/route_paths.dart';
import 'package:teqbae_task/features/auth/view/authentication_screen.dart';
import 'package:teqbae_task/features/home/view/homescreen.dart';
import 'package:teqbae_task/features/navigation/view/navigation_screen.dart';
import 'package:teqbae_task/features/notification/view/notification_screen.dart';
import 'package:teqbae_task/features/profile/view/profile_screen.dart';
import 'package:teqbae_task/features/splashscreen/view/splash_screen.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');
final homeNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'home');
final notificationNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'notification');
final profileNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'profile');

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: RoutePath.splash,
    debugLogDiagnostics: true,
    routes: [
      GoRoute(
        path: RoutePath.splash,
        name: RouteNames.splash,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: RoutePath.login,
        name: RouteNames.login,
        builder: (context, state) => const AuthenticationScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return NavigationScreen(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            navigatorKey: homeNavigatorKey,
            routes: [
              GoRoute(
                path: RoutePath.home,
                name: RouteNames.home,
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: notificationNavigatorKey,
            routes: [
              GoRoute(
                path: RoutePath.notification,
                name: RouteNames.notification,
                builder: (context, state) => const NotificationScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: profileNavigatorKey,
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
});