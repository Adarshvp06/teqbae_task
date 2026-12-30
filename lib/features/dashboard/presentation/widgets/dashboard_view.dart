import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:teqbae_task/core/routes/route_names.dart';
import 'package:teqbae_task/core/widgets/data_page.dart';
import 'package:teqbae_task/features/attendance/presentation/sync_controller.dart';
import 'package:teqbae_task/features/attendance/presentation/widgets/stale_data_banner.dart';

import '../../domain/dashboard_data.dart';
import '../dashboard_controller.dart';

/// Shared by the Dashboard and Attendance screens, which show the same data.
class DashboardView extends ConsumerWidget {
  const DashboardView({
    super.key,
    required this.title,
    required this.builder,
    this.header,
    this.leading,
  });

  final String title;
  final Widget? leading;
  final List<Widget> Function(DashboardData data) builder;

  /// Replaces the app bar once there is data.
  final Widget Function(DashboardData data)? header;

  @override
  Widget build(BuildContext context, WidgetRef ref) => DataPage(
    title: title,
    leading: leading,
    value: ref.watch(dashboardControllerProvider),
    onRetry: () => ref.invalidate(dashboardControllerProvider),
    onRefresh: () async {
      await ref.read(syncControllerProvider.notifier).sync();
      await ref.read(dashboardControllerProvider.notifier).refresh();
    },
    banner: (data) => StaleDataBanner(
      updatedAt: data.updatedAt,
      clock: data.clock,
      error: data.refreshError,
    ),
    header: header,
    children: builder,
    // Opens the reviewer tools. Also works on the error page, where a wrong
    // address can be fixed.
    onTitleLongPress: kDebugMode
        ? () => context.pushNamed(RouteNames.devTools)
        : null,
  );
}
