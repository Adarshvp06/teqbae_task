import 'dart:convert';

import 'package:mock_server/mock_server.dart';
import 'package:shelf/shelf.dart';

/// 30 Dec 2026, 09:30 in Asia/Kolkata.
final fixedNow = DateTime.utc(2026, 12, 30, 4);
const today = '2026-12-30';

const fastConfig = MockServerConfig(
  slowDelay: Duration(milliseconds: 60),
  timeoutDelay: Duration(milliseconds: 60),
  adminKey: 'test-key',
);

class TestApi {
  TestApi({DateTime Function()? now, MockServerConfig config = fastConfig})
    : server = MockServer(config: config, now: now ?? (() => fixedNow));

  final MockServer server;

  /// Sent with every request, for example to act as HR.
  Map<String, String> headers = {};

  Future<ApiResult> get(String path) => _send('GET', path);

  Future<ApiResult> post(String path, [Object? body]) =>
      _send('POST', path, body is String ? body : jsonEncode(body));

  Future<ApiResult> put(String path, Object? body) =>
      _send('PUT', path, jsonEncode(body));

  Future<ApiResult> _send(String method, String path, [String? body]) async {
    final response = await server.handler(
      Request(
        method,
        Uri.parse('http://localhost$path'),
        body: body,
        headers: headers,
      ),
    );
    return ApiResult(
      response.statusCode,
      jsonDecode(await response.readAsString()) as Map<String, dynamic>,
    );
  }

  Future<ApiResult> scenario(String name, {int? times, String? method}) => post(
    '/__admin/scenario',
    {'name': name, 'times': ?times, 'method': ?method},
  );

  /// Accepted events, without the seeded ones, in arrival order.
  Future<List<dynamic>> storedEvents() async {
    final state = (await get('/__admin/state')).body;
    return (state['attendanceEvents'] as List)
        .where((e) => !(e['eventId'] as String).startsWith('seed-'))
        .toList();
  }
}

class ApiResult {
  ApiResult(this.status, this.body);

  final int status;
  final Map<String, dynamic> body;

  String? get errorCode => (body['error'] as Map?)?['code'] as String?;
  Map<dynamic, dynamic> get fields => (body['error'] as Map)['fields'] as Map;
}

Map<String, Object?> checkIn({
  String id = 'in-1',
  String at = '2026-12-30T03:35:00Z',
  double lat = 12.9716,
  double lng = 77.5946,
}) => {
  'eventId': id,
  'type': 'check_in',
  'occurredAt': at,
  'latitude': lat,
  'longitude': lng,
};

Map<String, Object?> checkOut({
  String id = 'out-1',
  String at = '2026-12-30T03:50:00Z',
}) => {...checkIn(id: id, at: at), 'type': 'check_out'};

Map<String, Object?> leave({
  String id = 'leave-1',
  String type = 'casual',
  String start = '2027-01-02',
  String end = '2027-01-03',
  String reason = 'Visiting family',
}) => {
  'requestId': id,
  'type': type,
  'startDate': start,
  'endDate': end,
  'reason': reason,
};
