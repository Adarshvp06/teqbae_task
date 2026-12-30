import 'package:flutter/material.dart';
import 'package:teqbae_task/core/constants/constants.dart';
import 'package:teqbae_task/core/extension/theme_extension.dart';

import '../../domain/workspace.dart';

/// The employee's initials. The API has no photos.
class EmployeeAvatar extends StatelessWidget {
  const EmployeeAvatar(this.employee, {super.key, this.radius = 22});

  final Employee employee;
  final double radius;

  String get _initials => employee.name
      .split(' ')
      .where((word) => word.isNotEmpty)
      .take(2)
      .map((word) => word.characters.first.toUpperCase())
      .join();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CircleAvatar(
      radius: radius,
      backgroundColor: context.borderColor,
      child: Padding(
        padding: const EdgeInsets.all(padding),
        child: FittedBox(
          child: Text(_initials, style: context.textTheme.bodyLarge),
        ),
      ),
    ),
  );
}
