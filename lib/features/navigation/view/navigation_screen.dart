import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:teqbae_task/core/constants/app_colors.dart';
import 'package:teqbae_task/core/constants/constants.dart';

import '../../../core/extension/theme_extension.dart';


class NavigationScreen extends ConsumerWidget {
  final StatefulNavigationShell navigationShell;

  const NavigationScreen({super.key, required this.navigationShell});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: Container(
        decoration: BoxDecoration(boxShadow: appShadow),
        child: BottomNavigationBar(
          currentIndex: navigationShell.currentIndex,
          backgroundColor: context.colorScheme.brightness == Brightness.dark
              ? AppColors.surfaceDark
              : context.theme.bottomNavigationBarTheme.backgroundColor,
          selectedItemColor: context.theme.bottomNavigationBarTheme.selectedItemColor,
          unselectedItemColor:
              context.theme.bottomNavigationBarTheme.unselectedItemColor,
          selectedLabelStyle: context.theme.bottomNavigationBarTheme.selectedLabelStyle,
          unselectedLabelStyle:
              context.theme.bottomNavigationBarTheme.unselectedLabelStyle,
          type: BottomNavigationBarType.fixed,
          elevation: 0,
          onTap: (int index) {
            navigationShell.goBranch(
              index,
              initialLocation: index == navigationShell.currentIndex,
            );
          },
          items: [
            const BottomNavigationBarItem(
              icon: Icon(Icons.home_outlined),
              activeIcon: Icon(Icons.home_rounded),
              label: 'Home',
            ),
            BottomNavigationBarItem(
              // icon: unreadCount > 0
              //     ? Badge(
              //         label: Text('$unreadCount'),
              //         backgroundColor: AppColors.primaryColor,
              //         child: const Icon(Icons.notifications_none_rounded),
              //       )
              //     : const Icon(Icons.notifications_none_rounded),
              // activeIcon: unreadCount > 0
              //     ? Badge(
              //         label: Text('$unreadCount'),
              //         backgroundColor: AppColors.primaryColor,
              //         child: const Icon(Icons.notifications_rounded),
              //       )
              //     : const Icon(Icons.notifications_rounded),

              icon: const Icon(Icons.notifications_none_rounded),
              activeIcon: const Icon(Icons.notifications_rounded),
              label: 'Notifications',
            ),
            const BottomNavigationBarItem(
              icon: Icon(Icons.person_outline_rounded),
              activeIcon: Icon(Icons.person_rounded),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }
}
