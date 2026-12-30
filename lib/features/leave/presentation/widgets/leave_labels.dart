import '../../domain/leave_request.dart';

extension LeaveTypeLabel on LeaveType {
  String get label => switch (this) {
    LeaveType.casual => 'Casual',
    LeaveType.sick => 'Sick',
  };
}
