import 'package:teqbae_task/core/time/calendar_date.dart';

import 'leave_request.dart';

/// A filled-in form that passed local validation.
///
/// This is a record, so two drafts with the same content are equal. That shows
/// whether a submission is a retry or a new request.
typedef LeaveDraft = ({
  LeaveType type,
  CalendarDate startDate,
  CalendarDate endDate,
  String reason,
});
