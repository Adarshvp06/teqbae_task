import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:teqbae_task/core/constants/constants.dart';
import 'package:teqbae_task/core/extension/theme_extension.dart';
import 'package:teqbae_task/core/routes/route_names.dart';

import '../../domain/workspace.dart';
import 'employee_avatar.dart';

class EmployeeHeader extends StatelessWidget {
  const EmployeeHeader(this.employee, {super.key});

  final Employee employee;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    // Opens the reviewer tools, as a long press on other pages' titles does.
    onLongPress: kDebugMode
        ? () => context.pushNamed(RouteNames.devTools)
        : null,
    child: Row(
      children: [
        EmployeeAvatar(employee),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                employee.name,
                style: context.textTheme.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              gapTiny,
              Text(
                '${employee.id}  •  ${employee.department}',
                style: context.textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
