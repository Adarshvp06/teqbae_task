import 'package:flutter/material.dart';
import 'package:teqbae_task/core/constants/constants.dart';
import 'package:teqbae_task/core/extension/theme_extension.dart';
import 'package:teqbae_task/core/utils/formatters.dart';
import 'package:teqbae_task/core/widgets/detail_card.dart';
import 'package:teqbae_task/features/dashboard/domain/workspace.dart';
import 'package:teqbae_task/features/dashboard/presentation/widgets/employee_avatar.dart';

import '../../domain/leave_request.dart';
import 'leave_labels.dart';

class LeaveRequestCard extends StatelessWidget {
  const LeaveRequestCard({
    super.key,
    required this.request,
    required this.employee,
  });

  final LeaveRequest request;
  final Employee employee;

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              EmployeeAvatar(employee, radius: 24),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      employee.name,
                      style: context.textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    gapTiny,
                    Text(
                      employee.department,
                      style: context.textTheme.bodyMedium?.copyWith(
                        color: context.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          gapLarge,
          DetailPanel(child: _details(context)),
          const SizedBox(height: 12),
          Text(
            request.reason,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: context.textTheme.bodyMedium?.copyWith(
              color: context.textMuted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _details(BuildContext context) {
    // Two columns do not fit large system text.
    final hasLargeText = context.hasLargeText;
    final end = hasLargeText
        ? CrossAxisAlignment.start
        : CrossAxisAlignment.end;

    final date = Detail(
      icon: Icons.calendar_today_rounded,
      color: Colors.pink,
      label: 'DATE',
      child: Text(
        request.days == 1
            ? formatDay(request.startDate)
            : '${formatDay(request.startDate)} –\n${formatDay(request.endDate)}',
      ),
    );
    final duration = Detail(
      icon: Icons.timelapse_rounded,
      color: Colors.pink,
      label: 'DURATION',
      alignment: end,
      child: Text(formatDays(request.days)),
    );
    final status = Detail(
      icon: Icons.info_rounded,
      color: Colors.green,
      label: 'STATUS',
      child: _StatusChip(request.status),
    );
    final type = Detail(
      icon: Icons.label_rounded,
      color: Colors.amber,
      label: 'TYPE',
      alignment: end,
      child: Text(request.type.label),
    );

    if (hasLargeText) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [date, gapLarge, duration, gapLarge, status, gapLarge, type],
      );
    }
    Widget row(Widget left, Widget right) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: left),
        gap,
        right,
      ],
    );
    return Column(children: [row(date, duration), gapLarge, row(status, type)]);
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip(this.status);

  final LeaveStatus status;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      LeaveStatus.pending => ('Pending', const Color(0xFFB45309)),
      LeaveStatus.approved => ('Approved', const Color(0xFF15803D)),
      LeaveStatus.rejected => ('Rejected', const Color(0xFFB91C1C)),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: context.textTheme.bodySmall?.copyWith(
          color: Colors.white,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
