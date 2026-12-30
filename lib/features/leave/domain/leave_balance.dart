import 'leave_request.dart';

/// Available days per leave type. The server has already taken off approved
/// and pending requests.
class LeaveBalance {
  const LeaveBalance(this._available);

  factory LeaveBalance.fromJson(Map<String, dynamic> json) => LeaveBalance({
    for (final type in LeaveType.values)
      type: (json[type.name] as Map<String, dynamic>)['available'] as int,
  });

  final Map<LeaveType, int> _available;

  int availableFor(LeaveType type) => _available[type] ?? 0;

  /// All types together.
  int get total => _available.values.fold(0, (sum, days) => sum + days);

  /// The same shape as the API, so one parser reads both API and cache.
  Map<String, dynamic> toJson() => {
    for (final type in LeaveType.values)
      type.name: {'available': availableFor(type)},
  };
}
