import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_router/shelf_router.dart';
import 'package:timezone/data/latest.dart' as tz_data;

import 'admin_page.dart';
import 'api_exception.dart';
import 'attendance_service.dart';
import 'company_time.dart';
import 'config.dart';
import 'employee_directory.dart';
import 'scenario.dart';

/// All state is in memory: restarting the process restores the seed data.
class MockServer {
  MockServer({
    this.config = const MockServerConfig(),
    DateTime Function() now = DateTime.now,
  }) {
    tz_data.initializeTimeZones();
    adminKey = config.adminKey ?? _randomKey();
    _time = CompanyTime(config.timezone, now);
    _reset();
  }

  static const _scenarioKey = 'mock.scenario';

  final MockServerConfig config;
  final _scenarios = ScenarioController();
  late final CompanyTime _time;
  late EmployeeDirectory _directory;

  /// Sent by HR as `X-Admin-Key`.
  late final String adminKey;

  late final Handler handler = const Pipeline()
      .addMiddleware(_handleErrors)
      .addMiddleware(_applyScenario)
      .addHandler(_router.call);

  Future<HttpServer> start({
    Object host = '127.0.0.1',
    int port = 8080,
    bool log = false,
  }) {
    final logged = log
        ? const Pipeline().addMiddleware(logRequests()).addHandler(handler)
        : handler;
    return shelf_io.serve(logged, host, port);
  }

  Router get _router => Router(notFoundHandler: _notFound)
    ..get('/employee/me', _getEmployee)
    ..get('/attendance', _getAttendance)
    ..post('/attendance/events', _postAttendanceEvent)
    ..get(
      '/leave/balance',
      (Request request) => _json(200, _employee(request).leave.balance),
    )
    ..get('/leave/requests', _getLeaveRequests)
    ..post('/leave/requests', _postLeaveRequest)
    ..get('/admin', _getAdminPage)
    ..get('/admin/employees', _hrOnly(_getEmployees))
    ..post('/admin/employees', _hrOnly(_postEmployee))
    ..put('/admin/employees/<id>', _hrOnly(_putEmployee))
    ..get(
      '/admin/office',
      _hrOnly((_) => _json(200, _directory.office.toJson())),
    )
    ..put('/admin/office', _hrOnly(_putOffice))
    ..get('/admin/leave/requests', _hrOnly(_getAllLeave))
    ..post('/admin/leave/decision', _hrOnly(_postLeaveDecision))
    ..post('/__admin/scenario', _postScenario)
    ..post('/__admin/reset', _postReset)
    ..get('/__admin/state', _getState);

  /// The app says who it is with `X-Employee-Id`. That is identification only:
  /// production needs a login, and must take the employee from its token.
  Employee _employee(Request request) => _directory.find(
    request.headers['x-employee-id'] ?? EmployeeDirectory.defaultId,
  );

  Response _getEmployee(Request request) {
    final employee = _employee(request);
    return _json(200, {
      'employee': {
        'id': employee.id,
        'name': employee.name,
        'department': employee.department,
      },
      'office': {
        ..._directory.office.toJson(),
        'radiusMetres': employee.radiusMetres,
      },
      'companyTimezone': config.timezone,
    });
  }

  Response _getAttendance(Request request) {
    final month = request.url.queryParameters['month'];
    if (month == null || parseDate('$month-01') == null) {
      throw const ApiException(
        400,
        'INVALID_MONTH',
        'Pass month as YYYY-MM.',
        fields: {'month': 'Pass month as YYYY-MM.'},
      );
    }
    return _json(200, {
      'month': month,
      'records': [
        for (final r in _employee(request).attendance.forMonth(month))
          r.toJson(),
      ],
    });
  }

  Future<Response> _postAttendanceEvent(Request request) async {
    final attendance = _employee(request).attendance;
    final event = AttendanceEvent.fromJson(await _readObject(request));
    if (request.context[_scenarioKey] == Scenario.duplicateAttendance) {
      attendance.recordFromAnotherDevice(event);
    }
    final result = attendance.submit(event);
    return _json(result.replayed ? 200 : 201, {
      'record': result.record.toJson(),
      'replayed': result.replayed,
    });
  }

  Response _getLeaveRequests(Request request) => _json(200, {
    'requests': [for (final r in _employee(request).leave.requests) r.toJson()],
  });

  Future<Response> _postLeaveRequest(Request request) async {
    if (request.context[_scenarioKey] == Scenario.leaveRejected) {
      const message = 'Leave is blocked on these dates by company policy.';
      throw const ApiException(
        422,
        'LEAVE_POLICY_BLOCKED',
        message,
        fields: {'startDate': message},
      );
    }
    final leave = _employee(request).leave;
    final result = leave.submit(await _readObject(request));
    return _json(result.replayed ? 200 : 201, {
      'request': result.request.toJson(),
      'replayed': result.replayed,
    });
  }

  /// The page holds no data, so it needs no key. Its requests do.
  Response _getAdminPage(Request _) => Response.ok(
    adminPage,
    headers: {
      'content-type': 'text/html; charset=utf-8',
      'x-frame-options': 'DENY',
    },
  );

  Handler _hrOnly(Handler inner) => (request) {
    if (request.headers['x-admin-key'] != adminKey) {
      throw const ApiException(
        401,
        'ADMIN_KEY_REQUIRED',
        'The HR access key is missing or wrong.',
      );
    }
    return inner(request);
  };

  Response _getEmployees(Request _) => _json(200, {
    'employees': [for (final e in _directory.all) e.toJson()],
  });

  Future<Response> _postEmployee(Request request) async =>
      _json(201, _directory.add(await _readObject(request)).toJson());

  Future<Response> _putEmployee(Request request) async => _json(
    200,
    _directory
        .update(request.params['id']!, await _readObject(request))
        .toJson(),
  );

  Future<Response> _putOffice(Request request) async {
    _directory.office.updateFromJson(await _readObject(request));
    return _json(200, _directory.office.toJson());
  }

  /// Every employee's requests. Those waiting for a decision come first.
  Response _getAllLeave(Request _) {
    final requests = [
      for (final employee in _directory.all)
        for (final request in employee.leave.requests)
          {
            ...request.toJson(),
            'employeeId': employee.id,
            'employeeName': employee.name,
          },
    ];
    final pending = requests.where((r) => r['status'] == 'pending');
    final decided = requests.where((r) => r['status'] != 'pending');
    return _json(200, {
      'requests': [...pending, ...decided],
    });
  }

  Future<Response> _postLeaveDecision(Request request) async {
    final json = await _readObject(request);
    final employeeId = json['employeeId'];
    final requestId = json['requestId'];
    final decision = json['decision'];
    final fields = {
      if (employeeId is! String) 'employeeId': 'Required.',
      if (requestId is! String) 'requestId': 'Required.',
      if (decision != 'approve' && decision != 'reject')
        'decision': 'Must be approve or reject.',
    };
    if (fields.isNotEmpty) {
      throw ApiException(
        422,
        'VALIDATION_FAILED',
        'The decision is invalid.',
        fields: fields,
      );
    }
    final decided = _directory
        .find(employeeId as String)
        .leave
        .decide(requestId as String, approve: decision == 'approve');
    return _json(200, {'request': decided.toJson()});
  }

  Future<Response> _postScenario(Request request) async {
    _scenarios.selectFromJson(await _readObject(request));
    return _json(200, _scenarios.toJson());
  }

  Response _postReset(Request _) {
    _reset();
    return _json(200, {'reset': true});
  }

  /// Lets reviewers and tests see exactly what the server stored.
  Response _getState(Request request) => _json(200, {
    'scenario': _scenarios.toJson(),
    'attendanceEvents': [
      for (final e in _employee(request).attendance.acceptedEvents) e.toJson(),
    ],
    'leaveRequests': [
      for (final r in _employee(request).leave.requests) r.toJson(),
    ],
  });

  void _reset() {
    _scenarios.reset();
    _directory = EmployeeDirectory(config, _time);
  }

  Handler _applyScenario(Handler inner) => (request) async {
    if (request.url.path.startsWith(RegExp('(__)?admin'))) {
      return inner(request);
    }

    final scenario = _scenarios.take(request.method, request.url.path);
    switch (scenario) {
      case Scenario.slow:
        await Future<void>.delayed(config.slowDelay);
        return inner(request);
      case Scenario.timeoutBeforeCommit:
        await Future<void>.delayed(config.timeoutDelay);
        return _error(
          const ApiException(504, 'GATEWAY_TIMEOUT', 'The server timed out.'),
        );
      case Scenario.timeoutAfterCommit:
        final response = await inner(request);
        await Future<void>.delayed(config.timeoutDelay);
        return response;
      case Scenario.serverError:
        return _error(
          const ApiException(500, 'SERVER_ERROR', 'Simulated server error.'),
        );
      case Scenario.success:
      case Scenario.duplicateAttendance:
      case Scenario.leaveRejected:
        return inner(request.change(context: {_scenarioKey: scenario}));
    }
  };
}

Handler _handleErrors(Handler inner) => (request) async {
  try {
    return await inner(request);
  } on ApiException catch (e) {
    return _error(e);
  }
};

Response _notFound(Request _) =>
    _error(const ApiException(404, 'NOT_FOUND', 'Unknown endpoint.'));

Future<Map<String, Object?>> _readObject(Request request) async {
  try {
    return jsonDecode(await request.readAsString()) as Map<String, Object?>;
  } on Object {
    throw const ApiException(
      400,
      'INVALID_JSON',
      'The body must be a JSON object.',
    );
  }
}

Response _error(ApiException e) => _json(e.status, e.toJson());

Response _json(int status, Object body) => Response(
  status,
  body: jsonEncode(body),
  headers: {'content-type': 'application/json; charset=utf-8'},
);

String _randomKey() {
  final random = Random.secure();
  return [
    for (var i = 0; i < 16; i++)
      random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ].join();
}
