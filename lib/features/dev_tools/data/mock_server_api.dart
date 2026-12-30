import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:teqbae_task/core/api/api_call.dart';
import 'package:teqbae_task/core/api/api_service.dart';

/// Behaviours the mock server can be told to use.
enum MockScenario {
  success('success', 'Normal'),
  slow('slow', 'Slow (3 s)'),
  timeoutBeforeCommit('timeout_before_commit', 'Timeout, not saved'),
  timeoutAfterCommit('timeout_after_commit', 'Timeout, but saved'),
  serverError('server_error', 'Server error (500)'),
  duplicateAttendance('duplicate_attendance', 'Attendance already exists'),
  leaveRejected('leave_rejected', 'Leave refused by policy');

  const MockScenario(this.id, this.label);

  final String id;
  final String label;
}

class MockServerState {
  const MockServerState({
    required this.scenario,
    required this.attendanceEvents,
  });

  final MockScenario scenario;

  /// Events accepted since the last reset, without the sample history.
  final int attendanceEvents;
}

/// The mock server's own controls. They are not part of the REBS API.
class MockServerApi {
  const MockServerApi(this._dio);

  final Dio _dio;

  Future<MockServerState> state() => apiCall(
    () => _dio.get('/__admin/state'),
    (json) => MockServerState(
      scenario: MockScenario.values.firstWhere(
        (s) => s.id == (json['scenario'] as Map)['name'],
      ),
      attendanceEvents: (json['attendanceEvents'] as List)
          .where((e) => !'${(e as Map)['eventId']}'.startsWith('seed-'))
          .length,
    ),
  );

  /// With [onlyNextSubmission], one check-in, check-out or leave request is
  /// affected. Background downloads neither see the scenario nor use it up.
  Future<void> setScenario(
    MockScenario scenario, {
    required bool onlyNextSubmission,
  }) => apiCall(
    () => _dio.post(
      '/__admin/scenario',
      data: {
        'name': scenario.id,
        if (onlyNextSubmission && scenario != MockScenario.success) ...{
          'times': 1,
          'method': 'POST',
        },
      },
    ),
    (_) {},
  );

  Future<void> reset() => apiCall(() => _dio.post('/__admin/reset'), (_) {});
}

final mockServerApiProvider = Provider<MockServerApi>(
  (ref) => MockServerApi(ref.watch(dioProvider)),
);

final mockServerStateProvider = FutureProvider.autoDispose<MockServerState>(
  (ref) => ref.watch(mockServerApiProvider).state(),
);
