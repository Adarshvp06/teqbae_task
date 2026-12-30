import 'package:flutter/material.dart';
import 'package:teqbae_task/core/constants/app_colors.dart';
import 'package:teqbae_task/core/constants/constants.dart';
import 'package:teqbae_task/core/extension/theme_extension.dart';
import 'package:teqbae_task/core/time/calendar_date.dart';
import 'package:teqbae_task/core/utils/formatters.dart';

/// Six days around today and a calendar button. Choosing a day shows its
/// attendance on the dashboard.
class WeekStrip extends StatelessWidget {
  const WeekStrip({
    super.key,
    required this.today,
    required this.earliest,
    required this.selected,
    required this.onSelected,
  });

  final CalendarDate today;
  final CalendarDate earliest;
  final CalendarDate selected;
  final ValueChanged<CalendarDate> onSelected;

  @override
  Widget build(BuildContext context) {
    // Follows an older day chosen in the calendar.
    final isRecent = !selected.isBefore(today.addDays(-3));
    final first = (isRecent ? today : selected).addDays(-3);

    return SizedBox(
      height: 60,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < 6; i++) ...[
            Expanded(child: _dayCell(context, first.addDays(i))),
            gapSmall,
          ],
          Expanded(
            child: _Cell(
              label: 'Choose a date',
              onTap: () => _pickDate(context),
              child: const Icon(Icons.calendar_month_rounded),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dayCell(BuildContext context, CalendarDate date) {
    final isSelected = date == selected;
    final isEnabled = !date.isAfter(today) && !date.isBefore(earliest);
    final color = isSelected
        ? Colors.white
        : context.colorScheme.onSurface.withValues(
            alpha: isEnabled ? 1 : opacityStrong,
          );

    return _Cell(
      label: date == today ? 'Today, ${formatDay(date)}' : formatDay(date),
      isSelected: isSelected,
      onTap: isEnabled ? () => onSelected(date) : null,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            formatWeekday(date).toUpperCase(),
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
          gapTiny,
          Text(
            '${date.day}',
            style: TextStyle(
              fontSize: 18,
              fontWeight: isEnabled ? FontWeight.w700 : FontWeight.w400,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickDate(BuildContext context) async {
    DateTime plain(CalendarDate date) =>
        DateTime(date.year, date.month, date.day);

    final picked = await showDatePicker(
      context: context,
      initialDate: plain(selected),
      firstDate: plain(earliest),
      lastDate: plain(today),
      currentDate: plain(today),
    );
    if (picked != null) onSelected(CalendarDate.fromDateTime(picked));
  }
}

class _Cell extends StatelessWidget {
  const _Cell({
    required this.label,
    required this.onTap,
    required this.child,
    this.isSelected = false,
  });

  final String label;
  final VoidCallback? onTap;
  final Widget child;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(defaultBorderRadius);
    return Semantics(
      label: label,
      button: true,
      enabled: onTap != null,
      selected: isSelected,
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: Ink(
          decoration: BoxDecoration(
            gradient: isSelected ? AppColors.accentGradient : null,
            border: isSelected ? null : Border.all(color: context.borderColor),
            borderRadius: radius,
          ),
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(paddingSmall),
                child: FittedBox(fit: BoxFit.scaleDown, child: child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
