import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mock_server/mock_server.dart';

/// The real mock API on a free port, with its clock fixed to 18:30 on
/// 30 Dec 2026 in Kolkata (13:00 UTC).
///
/// `testWidgets` blocks real HTTP. `demo_flow_test.dart` shows how to allow it.
class TestServer {
  TestServer._(this._server, this.dio, this._admin);

  static Future<TestServer> start() async {
    final mock = MockServer(
      now: () => DateTime.utc(2026, 12, 30, 13),
      config: const MockServerConfig(
        slowDelay: Duration(milliseconds: 150),
        timeoutDelay: Duration(milliseconds: 1500),
        adminKey: _adminKey,
      ),
    );
    final server = await mock.start(port: 0);
    final url = 'http://127.0.0.1:${server.port}';
    final dio = createDio(url);
    final admin = Dio(BaseOptions(baseUrl: url));
    addTearDown(() async {
      dio.close(force: true);
      admin.close(force: true);
      await server.close(force: true);
    });
    return TestServer._(server, dio, admin);
  }

  static Dio createDio(String baseUrl) => Dio(
    BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 2),
      receiveTimeout: const Duration(milliseconds: 500),
    ),
  );

  static const _adminKey = 'test-key';

  final HttpServer _server;

  /// For the app under test.
  final Dio dio;

  /// For the test's own calls, so they never share the app's connections or
  /// its simulated airplane mode.
  final Dio _admin;

  String get url => 'http://127.0.0.1:${_server.port}';

  Future<void> stop() => _server.close(force: true);

  Future<void> scenario(String name, {int? times}) =>
      _admin.post('/__admin/scenario', data: {'name': name, 'times': ?times});

  /// Acts as HR.
  Future<void> admin(String method, String path, Map<String, Object> body) =>
      _admin.request(
        '/admin/$path',
        data: body,
        options: Options(method: method, headers: {'X-Admin-Key': _adminKey}),
      );

  /// IDs the server accepted, in arrival order, without the seed data.
  Future<List<String>> acceptedIds() async {
    final state = (await _admin.get<Map<String, dynamic>>(
      '/__admin/state',
    )).data!;
    return [
      for (final e in state['attendanceEvents'] as List)
        if (!(e['eventId'] as String).startsWith('seed-'))
          e['eventId'] as String,
    ];
  }
}
