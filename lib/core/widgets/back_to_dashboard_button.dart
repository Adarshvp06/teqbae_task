import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:teqbae_task/core/constants/constants.dart';
import 'package:teqbae_task/core/routes/route_names.dart';

/// For the other tabs, which have no page below them to go back to, and for
/// Attendance, which is opened from the dashboard.
class BackToDashboardButton extends StatelessWidget {
  const BackToDashboardButton({super.key});

  // Centred, because an app bar stretches its leading widget.
  @override
  Widget build(BuildContext context) => Center(
    child: IconButton(
      tooltip: 'Back to dashboard',
      style: IconButton.styleFrom(
        backgroundColor: Colors.pink.withValues(alpha: opacityLow),
      ),
      onPressed: () => context.goNamed(RouteNames.dashboard),
      icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
    ),
  );
}
