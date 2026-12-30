import 'package:mock_server/mock_server.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  late TestApi api;
  const hr = {'x-admin-key': 'test-key'};
  Map<String, String> employee(String id) => {'x-employee-id': id};

  setUp(() => api = TestApi()..headers = hr);

  Future<ApiResult> add({
    Object? id = 'EMP-2',
    Object? name = 'Ravi Nair',
    Object? radius = 500,
  }) => api.post('/admin/employees', {
    'id': id,
    'name': name,
    'department': 'Sales',
    'radiusMetres': radius,
  });

  Future<ApiResult> decide(
    String requestId,
    String decision, {
    String employeeId = 'EMP-1042',
  }) => api.post('/admin/leave/decision', {
    'employeeId': employeeId,
    'requestId': requestId,
    'decision': decision,
  });

  group('access', () {
    test('every HR endpoint needs the key', () async {
      for (final headers in [
        <String, String>{},
        {'x-admin-key': 'wrong'},
      ]) {
        api.headers = headers;
        final results = [
          await api.get('/admin/employees'),
          await add(),
          await api.put('/admin/employees/EMP-1042', {'name': 'X'}),
          await api.get('/admin/office'),
          await api.put('/admin/office', {'name': 'X'}),
          await api.get('/admin/leave/requests'),
          await decide('seed-leave-3', 'approve'),
        ];
        expect(results.map((r) => r.status), everyElement(401));
      }
    });

    test('the key is random unless it is configured', () {
      final keys = {for (var i = 0; i < 3; i++) MockServer().adminKey};
      expect(keys, hasLength(3));
      expect(keys.first, hasLength(32));
    });

    test('the page opens without a key and does not contain it', () async {
      final response = await api.server.handler(
        Request('GET', Uri.parse('http://localhost/admin')),
      );
      expect(response.statusCode, 200);
      expect(response.headers['content-type'], contains('text/html'));
      expect(await response.readAsString(), isNot(contains('test-key')));
    });

    test('scenarios do not affect HR', () async {
      await api.scenario('server_error');
      expect((await api.get('/admin/employees')).status, 200);
    });
  });

  group('employees', () {
    test('an added employee can use the app, starting with no data', () async {
      expect((await add(id: ' emp-2 ')).status, 201);

      api.headers = employee('EMP-2');
      final me = (await api.get('/employee/me')).body;
      expect(me['employee'], {
        'id': 'EMP-2',
        'name': 'Ravi Nair',
        'department': 'Sales',
      });
      expect(me['office']['radiusMetres'], 500);
      final history = await api.get('/attendance?month=2026-12');
      expect(history.body['records'], isEmpty);
      expect((await api.get('/leave/requests')).body['requests'], isEmpty);
      final balance = (await api.get('/leave/balance')).body;
      expect(balance['casual']['available'], 12);
    });

    test('employees do not see or block each other', () async {
      await add();
      api.headers = employee('EMP-2');
      await api.post('/attendance/events', checkIn());
      await api.post('/leave/requests', leave());

      api.headers = {};
      expect(await api.storedEvents(), isEmpty);
      final own = await api.post('/attendance/events', checkIn(id: 'other'));
      expect(own.status, 201);
      expect((await api.get('/leave/requests')).body['requests'], hasLength(3));
    });

    test('changing the range changes who may check in', () async {
      Future<ApiResult> from300Metres() =>
          api.post('/attendance/events', checkIn(lat: 12.9716 + 300 / 111195));
      expect((await from300Metres()).errorCode, 'OUTSIDE_PERMITTED_AREA');

      final updated = await api.put('/admin/employees/EMP-1042', {
        'name': 'Asha M',
        'department': 'Design',
        'radiusMetres': 400,
      });
      expect(updated.status, 200);
      expect((await from300Metres()).status, 201);
      final me = (await api.get('/employee/me')).body;
      expect(me['employee']['name'], 'Asha M');
      expect(me['office']['radiusMetres'], 400);
    });

    test('a duplicate ID is refused', () async {
      final result = await add(id: 'emp-1042');
      expect(result.status, 409);
      expect(result.errorCode, 'EMPLOYEE_ALREADY_EXISTS');
      expect(result.fields.keys, ['id']);
    });

    test('invalid details list every field and change nothing', () async {
      final result = await add(id: 'a b', name: '  ', radius: 0);
      expect(result.status, 422);
      expect(result.fields.keys, ['id', 'name', 'radiusMetres']);
      expect((await add(radius: 'far')).fields.keys, ['radiusMetres']);
      final all = (await api.get('/admin/employees')).body['employees'];
      expect(all, hasLength(1));
    });

    test('an unknown employee is an error, not the default one', () async {
      expect(
        (await api.put('/admin/employees/NOPE', {})).errorCode,
        'EMPLOYEE_NOT_FOUND',
      );
      api.headers = employee('NOPE');
      expect((await api.get('/employee/me')).status, 404);
    });
  });

  group('office', () {
    test('moving it moves the permitted area', () async {
      final moved = await api.put('/admin/office', {
        'name': 'Kochi Office',
        'latitude': 9.9312,
        'longitude': 76.2673,
      });
      expect(moved.status, 200);

      final old = await api.post('/attendance/events', checkIn());
      expect(old.errorCode, 'OUTSIDE_PERMITTED_AREA');
      final result = await api.post(
        '/attendance/events',
        checkIn(lat: 9.9312, lng: 76.2673),
      );
      expect(result.status, 201);
      final me = (await api.get('/employee/me')).body;
      expect(me['office']['name'], 'Kochi Office');
    });

    test('invalid values change nothing', () async {
      final result = await api.put('/admin/office', {
        'name': 'X',
        'latitude': 91,
        'longitude': null,
      });
      expect(result.fields.keys, ['latitude', 'longitude']);
      expect((await api.get('/admin/office')).body['name'], 'REBS Head Office');
    });
  });

  group('leave decisions', () {
    Future<Map<String, dynamic>> balance(String type) async =>
        (await api.get('/leave/balance')).body[type] as Map<String, dynamic>;

    test('lists all employees, pending first', () async {
      await add();
      api.headers = employee('EMP-2');
      await api.post('/leave/requests', leave());
      api.headers = hr;

      final requests =
          (await api.get('/admin/leave/requests')).body['requests'] as List;
      expect(requests, hasLength(4));
      expect(requests.map((r) => r['status']).take(2), everyElement('pending'));
      expect(requests[1], containsPair('employeeName', 'Ravi Nair'));
    });

    test('approving keeps the days used', () async {
      final result = await decide('seed-leave-3', 'approve');
      expect(result.body['request']['status'], 'approved');
      expect(await balance('sick'), containsPair('approved', 1));
      expect(await balance('sick'), containsPair('available', 7));
    });

    test('rejecting returns the days and frees the dates', () async {
      await decide('seed-leave-3', 'reject');
      expect(await balance('sick'), containsPair('available', 8));
      final again = await api.post(
        '/leave/requests',
        leave(type: 'sick', start: '2027-01-19', end: '2027-01-19'),
      );
      expect(again.status, 201);
    });

    test('a decision is final', () async {
      await decide('seed-leave-3', 'approve');
      final second = await decide('seed-leave-3', 'reject');
      expect(second.status, 409);
      expect(second.errorCode, 'LEAVE_ALREADY_DECIDED');
      expect(await balance('sick'), containsPair('approved', 1));
    });

    test('unknown requests and decisions are refused', () async {
      expect((await decide('nope', 'approve')).errorCode, 'LEAVE_NOT_FOUND');
      final wrong = await decide('seed-leave-3', 'maybe');
      expect(wrong.fields.keys, ['decision']);
      // The request exists, but belongs to someone else.
      await add();
      final other = await decide(
        'seed-leave-3',
        'approve',
        employeeId: 'EMP-2',
      );
      expect(other.errorCode, 'LEAVE_NOT_FOUND');
    });
  });

  test('reset removes added employees and restores the office', () async {
    await add();
    await api.put('/admin/office', {
      'name': 'X',
      'latitude': 1,
      'longitude': 1,
    });
    await api.post('/__admin/reset');
    expect((await api.get('/admin/employees')).body['employees'], hasLength(1));
    expect((await api.get('/admin/office')).body['latitude'], 12.9716);
  });
}
