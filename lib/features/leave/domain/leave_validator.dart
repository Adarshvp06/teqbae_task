import 'package:teqbae_task/core/time/calendar_date.dart';
import 'package:teqbae_task/core/utils/formatters.dart';

import 'leave_balance.dart';
import 'leave_request.dart';

/// Names match the API, so server field errors land on the same inputs.
enum LeaveField { type, startDate, endDate, reason }

const minReasonLength = 10;

/// Checks a leave form and returns one message per invalid field. An empty map
/// means valid.
Map<LeaveField, String> validateLeave({
  required LeaveType? type,
  required CalendarDate? startDate,
  required CalendarDate? endDate,
  required String reason,
  required CalendarDate today,
  required LeaveBalance balance,
  required Iterable<LeaveRequest> existing,
}) {
  final errors = <LeaveField, String>{};

  if (type == null) errors[LeaveField.type] = 'Choose a leave type.';

  if (startDate == null) {
    errors[LeaveField.startDate] = 'Choose a start date.';
  } else if (startDate.isBefore(today)) {
    errors[LeaveField.startDate] = 'Start date cannot be before today.';
  }

  if (endDate == null) {
    errors[LeaveField.endDate] = 'Choose an end date.';
  } else if (startDate != null && endDate.isBefore(startDate)) {
    errors[LeaveField.endDate] = 'End date cannot be before the start date.';
  }

  if (reason.replaceAll(RegExp(r'\s'), '').length < minReasonLength) {
    errors[LeaveField.reason] =
        'Enter at least $minReasonLength characters, not counting spaces.';
  }

  // These two only make sense for a real date range.
  final hasDateError =
      errors.containsKey(LeaveField.startDate) ||
      errors.containsKey(LeaveField.endDate);
  if (!hasDateError) {
    if (existing.any((r) => r.blocks(startDate!, endDate!))) {
      errors[LeaveField.startDate] =
          'These dates overlap a pending or approved request.';
    }
    if (type != null) {
      final days = leaveDays(startDate!, endDate!);
      final available = balance.availableFor(type);
      if (days > available) {
        errors[LeaveField.endDate] =
            'You selected ${formatDays(days)} but have $available available.';
      }
    }
  }
  return errors;
}
