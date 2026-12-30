import 'package:flutter/material.dart';
import 'package:teqbae_task/core/constants/app_colors.dart';
import 'package:teqbae_task/core/constants/constants.dart';
import 'package:teqbae_task/core/extension/theme_extension.dart';
import 'package:teqbae_task/core/time/calendar_date.dart';
import 'package:teqbae_task/core/utils/formatters.dart';

/// Chooses one of [months], each given by any day in it.
class MonthSwitch extends StatelessWidget {
  const MonthSwitch({
    super.key,
    required this.months,
    required this.selected,
    required this.onSelected,
  });

  final List<CalendarDate> months;
  final CalendarDate selected;
  final ValueChanged<CalendarDate> onSelected;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(paddingSmall),
    decoration: BoxDecoration(
      color: context.borderColor,
      borderRadius: BorderRadius.circular(paddingXL),
    ),
    child: Row(
      children: [
        for (final month in months) Expanded(child: _option(context, month)),
      ],
    ),
  );

  Widget _option(BuildContext context, CalendarDate month) {
    final isSelected = month.monthKey == selected.monthKey;
    final radius = BorderRadius.circular(paddingXL);
    return Semantics(
      button: true,
      selected: isSelected,
      child: Material(
        type: MaterialType.transparency,
        child: Ink(
          decoration: BoxDecoration(
            gradient: isSelected ? AppColors.accentGradient : null,
            borderRadius: radius,
          ),
          child: InkWell(
            borderRadius: radius,
            onTap: () => onSelected(month),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Center(
                heightFactor: 1,
                child: Text(
                  formatMonth(month),
                  textAlign: TextAlign.center,
                  style: context.textTheme.bodyMedium?.copyWith(
                    color: isSelected ? Colors.white : null,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
