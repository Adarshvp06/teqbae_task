import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:teqbae_task/core/constants/app_colors.dart';
import 'package:teqbae_task/core/constants/constants.dart';
import 'package:teqbae_task/core/extension/theme_extension.dart';
import 'package:teqbae_task/core/routes/route_names.dart';
import 'package:teqbae_task/core/utils/formatters.dart';
import 'package:teqbae_task/core/widgets/app_card.dart';
import 'package:teqbae_task/core/widgets/back_to_dashboard_button.dart';
import 'package:teqbae_task/core/widgets/detail_card.dart';
import 'package:teqbae_task/features/dashboard/domain/dashboard_data.dart';
import 'package:teqbae_task/features/dashboard/domain/workspace.dart';
import 'package:teqbae_task/features/dashboard/presentation/widgets/dashboard_view.dart';
import 'package:teqbae_task/features/dashboard/presentation/widgets/employee_avatar.dart';
import 'package:teqbae_task/features/dashboard/presentation/widgets/info_tile.dart';

/// The employee's details, as HR has set them. They cannot be edited here.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) => DashboardView(
    title: 'Profile',
    leading: const BackToDashboardButton(),
    builder: (data) => [
      _ProfileCard(data.workspace.employee),
      _Summary(data),
      _WorkDetails(data.workspace),
      const _Links(),
    ],
  );
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard(this.employee);

  final Employee employee;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(middlePadding),
    decoration: BoxDecoration(
      gradient: AppColors.accentGradient,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Column(
      children: [
        Container(
          padding: const EdgeInsets.all(3),
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
          ),
          child: EmployeeAvatar(employee, radius: 38),
        ),
        const SizedBox(height: 12),
        Text(
          employee.name,
          textAlign: TextAlign.center,
          style: context.textTheme.headlineSmall?.copyWith(color: Colors.white),
        ),
        gapSmall,
        Text(
          employee.department,
          textAlign: TextAlign.center,
          style: context.textTheme.bodyMedium?.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    ),
  );
}

class _Summary extends StatelessWidget {
  const _Summary(this.data);

  final DashboardData data;

  @override
  Widget build(BuildContext context) => TilePair(
    InfoTile(
      tone: TileTone.green,
      icon: Icons.event_available_rounded,
      value: formatDays(data.daysInMonth(data.today.date).length),
      label: 'Present this month',
    ),
    InfoTile(
      tone: TileTone.amber,
      icon: Icons.luggage_outlined,
      value: formatDays(data.balance.total),
      label: 'Leave available',
    ),
  );
}

class _WorkDetails extends StatelessWidget {
  const _WorkDetails(this.workspace);

  final Workspace workspace;

  @override
  Widget build(BuildContext context) => SoftCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionTitle('Work details'),
        gap,
        _Row(
          icon: Icons.badge_outlined,
          label: 'Employee ID',
          value: workspace.employee.id,
        ),
        _Row(
          icon: Icons.groups_outlined,
          label: 'Department',
          value: workspace.employee.department,
        ),
        _Row(
          icon: Icons.apartment_rounded,
          label: 'Office',
          value: workspace.office.name,
        ),
        _Row(
          icon: Icons.location_on_outlined,
          label: 'Check-in area',
          value:
              'Within ${workspace.office.radiusMetres.round()} m of the office',
        ),
        _Row(
          icon: Icons.public_rounded,
          label: 'Company timezone',
          value: workspace.companyTimezone,
        ),
      ],
    ),
  );
}

class _Links extends StatelessWidget {
  const _Links();

  @override
  Widget build(BuildContext context) => SoftCard(
    child: Column(
      children: [
        _Row(
          icon: Icons.access_time_rounded,
          value: 'My attendance',
          onTap: () => context.goNamed(RouteNames.attendance),
        ),
        _Row(
          icon: Icons.event_note_outlined,
          value: 'My leave requests',
          onTap: () => context.goNamed(RouteNames.leave),
        ),
      ],
    ),
  );
}

class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.value, this.label, this.onTap});

  final IconData icon;
  final String value;
  final String? label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isLight = context.theme.brightness == Brightness.light;
    final label = this.label;
    return MergeSemantics(
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(defaultBorderRadius),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: padding),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.pink.withValues(alpha: opacityLow),
                    borderRadius: BorderRadius.circular(defaultBorderRadius),
                  ),
                  child: Icon(
                    icon,
                    size: 20,
                    color: isLight
                        ? Colors.pink.shade700
                        : Colors.pink.shade200,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (label != null) ...[
                        Text(
                          label,
                          style: context.textTheme.bodySmall?.copyWith(
                            color: context.textMuted,
                          ),
                        ),
                        gapTiny,
                      ],
                      Text(
                        value,
                        style: context.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                if (onTap != null) const Icon(Icons.chevron_right_rounded),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
