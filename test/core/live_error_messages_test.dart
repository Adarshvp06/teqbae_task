import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teqbae_task/core/api/api_call.dart';
import 'package:teqbae_task/core/exception/custom_exception.dart';

import '../test_server.dart';

/// What the employee reads for real failures of the real mock API.
void main() {
  late TestServer server;

  setUp(() async => server = await TestServer.start());

  Future<CustomException> failure({
    Map<String, Object>? headers,
    bool isSubmission = false,
  }) async {
    try {
      await apiCall(
        () => isSubmission
            ? server.dio.post(
                '/leave/requests',
                data: {
                  'requestId': 'r1',
                  'type': 'casual',
                  'startDate': '2027-01-20',
                  'endDate': '2027-01-20',
                  'reason': 'Visiting family',
                },
              )
            : server.dio.get(
                '/employee/me',
                options: Options(headers: headers),
              ),
        (json) => json,
      );
    } on CustomException catch (e) {
      return e;
    }
    fail('The request should have failed.');
  }

  test('server error', () async {
    await server.scenario('server_error');
    final e = await failure();
    expect(e.type, ExceptionType.server);
    expect(e.message, startsWith('The server has a problem right now.'));
  });

  for (final scenario in ['timeout_before_commit', 'timeout_after_commit']) {
    test(scenario, () async {
      await server.scenario(scenario);
      final e = await failure(isSubmission: true);
      expect(e.type, ExceptionType.timeout);
      expect(e.message, 'The server is taking too long to respond.');
    });
  }

  test('server stopped', () async {
    await server.stop();
    // Windows needs about two seconds to refuse a local connection.
    server.dio.options.connectTimeout = const Duration(seconds: 10);
    final e = await failure();
    expect(e.type, ExceptionType.network);
    expect(e.message, startsWith('Could not reach the server.'));
  });

  test('unknown employee', () async {
    final e = await failure(headers: {'X-Employee-Id': 'EMP-404'});
    expect(e.message, contains('Please contact HR'));
  });
}
