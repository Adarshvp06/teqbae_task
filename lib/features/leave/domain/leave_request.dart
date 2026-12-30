import 'package:teqbae_task/core/time/calendar_date.dart';

enum LeaveType { casual, sick }

enum LeaveStatus { pending, approved, rejected }

class LeaveRequest {
  const LeaveRequest({
    required this.requestId,
    required this.type,
    required this.startDate,
    required this.endDate,
    required this.reason,
    required this.status,
  });

  factory LeaveRequest.fromJson(Map<String, dynamic> json) => LeaveRequest(
    requestId: json['requestId'] as String,
    type: LeaveType.values.byName(json['type'] as String),
    startDate: CalendarDate.parse(json['startDate'] as String),
    endDate: CalendarDate.parse(json['endDate'] as String),
    reason: json['reason'] as String,
    status: LeaveStatus.values.byName(json['status'] as String),
  );

  final String requestId;
  final LeaveType type;
  final CalendarDate startDate;
  final CalendarDate endDate;
  final String reason;
  final LeaveStatus status;

  int get days => leaveDays(startDate, endDate);

  /// Both ends count, so ranges that share a single day overlap. Rejected
  /// requests hold no dates.
  bool blocks(CalendarDate start, CalendarDate end) =>
      status != LeaveStatus.rejected &&
      !start.isAfter(endDate) &&
      !end.isBefore(startDate);
}

/// Every calendar day counts, including both ends.
int leaveDays(CalendarDate start, CalendarDate end) => start.daysUntil(end) + 1;
