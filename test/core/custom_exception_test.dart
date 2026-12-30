import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teqbae_task/core/exception/custom_exception.dart';

CustomException _fromResponse(int status, Object? body) {
  final options = RequestOptions(path: '/');
  return CustomException.fromError(
    DioException(
      requestOptions: options,
      type: DioExceptionType.badResponse,
      response: Response(
        requestOptions: options,
        statusCode: status,
        data: body,
      ),
    ),
  );
}

void main() {
  test('keeps the server code, message and field errors', () {
    final e = _fromResponse(422, {
      'error': {
        'code': 'LEAVE_OVERLAP',
        'message': 'Dates overlap an existing request.',
        'fields': {'startDate': 'Overlaps'},
      },
    });

    expect(e.type, ExceptionType.validation);
    expect(e.code, 'LEAVE_OVERLAP');
    expect(e.message, 'Dates overlap an existing request.');
    expect(e.fieldErrors, {'startDate': 'Overlaps'});
  });

  test('409 is a conflict', () {
    expect(_fromResponse(409, null).type, ExceptionType.conflict);
  });

  test('falls back to a generic message when the body is not our format', () {
    final e = _fromResponse(502, '<html>Bad gateway</html>');

    expect(e.type, ExceptionType.server);
    expect(e.message, contains('The server has a problem right now.'));
    expect(e.code, isNull);
  });

  CustomException fromDio(DioExceptionType type, [Object? cause]) =>
      CustomException.fromError(
        DioException(
          requestOptions: RequestOptions(path: '/'),
          type: type,
          error: cause,
        ),
      );

  Map<String, Object> body(String code, String message) => {
    'error': {'code': code, 'message': message},
  };

  test('an unreachable server is not called "no internet"', () {
    for (final e in [
      fromDio(DioExceptionType.connectionError),
      // The connection was lost halfway through an answer.
      fromDio(DioExceptionType.unknown, const HttpException('closed')),
    ]) {
      expect(e.type, ExceptionType.network);
      expect(
        e.message,
        'Could not reach the server. Check your internet connection.',
      );
    }
  });

  test('a gateway timeout is a timeout, like one on the phone', () {
    final gateway = _fromResponse(504, null);
    final phone = fromDio(DioExceptionType.receiveTimeout);
    expect(gateway.type, ExceptionType.timeout);
    expect(gateway.message, phone.message);
  });

  test('an unreadable answer is not blamed on the phone', () {
    final e = fromDio(DioExceptionType.unknown, const FormatException('<'));
    expect(e.type, ExceptionType.server);
  });

  test('technical server text is never shown', () {
    for (final (status, code, message) in [
      (500, 'SERVER_ERROR', 'Simulated server error.'),
      (409, 'IDEMPOTENCY_KEY_REUSED', 'This eventId was already used.'),
      (400, 'INVALID_JSON', 'The body must be a JSON object.'),
      (404, 'EMPLOYEE_NOT_FOUND', 'There is no employee with ID EMP-9.'),
    ]) {
      final e = _fromResponse(status, body(code, message));
      expect(e.message, isNot(message));
      expect(e.code, code, reason: 'the sync rules depend on it');
    }
  });

  test('no message asks for a login, which the app does not have', () {
    for (final status in [401, 403]) {
      expect(_fromResponse(status, null).message, contains('contact HR'));
    }
  });
}
