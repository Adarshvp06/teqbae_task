import 'api_exception.dart';

/// Repeatable behaviours, selected with `POST /__admin/scenario`.
enum Scenario {
  success('success'),

  /// Answers late, but inside the app's timeout.
  slow('slow'),

  /// The request never reaches the business rules.
  timeoutBeforeCommit('timeout_before_commit', method: 'POST'),

  /// The change is saved, but the app stops waiting before the answer.
  timeoutAfterCommit('timeout_after_commit', method: 'POST'),
  serverError('server_error'),

  /// Another device records the same attendance first.
  duplicateAttendance(
    'duplicate_attendance',
    method: 'POST',
    path: 'attendance/events',
  ),

  /// The server refuses leave that passed every local check.
  leaveRejected('leave_rejected', method: 'POST', path: 'leave/requests');

  const Scenario(this.id, {this.method, this.path});

  final String id;
  final String? method;
  final String? path;
}

class ScenarioController {
  Scenario _scenario = Scenario.success;
  int? _remaining;
  String? _method;

  /// Body: `{"name": "...", "times": 1, "method": "POST"}`. Without `times` the
  /// scenario stays until changed. `method` narrows it to GET or POST.
  void selectFromJson(Map<String, Object?> json) {
    final matches = Scenario.values.where((s) => s.id == json['name']);
    final times = json['times'];
    final method = json['method'];
    final fields = {
      if (matches.isEmpty)
        'name': 'Use one of: ${Scenario.values.map((s) => s.id).join(', ')}.',
      if (times != null && (times is! int || times < 1))
        'times': 'Must be a whole number of 1 or more.',
      if (method != null && method != 'GET' && method != 'POST')
        'method': 'Must be GET or POST.',
    };
    if (fields.isNotEmpty) {
      throw ApiException(
        422,
        'VALIDATION_FAILED',
        'The scenario is invalid.',
        fields: fields,
      );
    }
    _scenario = matches.single;
    _remaining = times as int?;
    _method = method as String?;
  }

  void reset() {
    _scenario = Scenario.success;
    _remaining = null;
    _method = null;
  }

  /// The scenario for this request. Only a matching request uses up `times`,
  /// so a background refresh cannot consume a scenario meant for a check-in.
  Scenario take(String method, String path) {
    final applies =
        (_scenario.method == null || _scenario.method == method) &&
        (_scenario.path == null || _scenario.path == path) &&
        (_method == null || _method == method);
    if (!applies) return Scenario.success;

    final current = _scenario;
    if (_remaining != null) {
      _remaining = _remaining! - 1;
      if (_remaining == 0) reset();
    }
    return current;
  }

  Map<String, Object?> toJson() => {
    'name': _scenario.id,
    'timesRemaining': _remaining,
    'method': _method,
  };
}
