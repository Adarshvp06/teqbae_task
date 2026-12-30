import 'package:teqbae_task/core/exception/custom_exception.dart';
import 'package:teqbae_task/core/time/company_clock.dart';
import 'package:teqbae_task/features/dashboard/domain/workspace.dart';

import 'leave_balance.dart';
import 'leave_request.dart';

/// Everything on the leave screens, read from the phone's database.
class LeaveData {
  const LeaveData({
    required this.employee,
    required this.clock,
    required this.balance,
    required this.requests,
    required this.updatedAt,
    this.refreshError,
  });

  final Employee employee;
  final CompanyClock clock;
  final LeaveBalance balance;
  final List<LeaveRequest> requests;
  final DateTime updatedAt;

  /// Why the latest download failed, if it did.
  final CustomException? refreshError;
}
