import 'dart:io';

import 'package:dio/dio.dart';

enum ExceptionType {
  network,
  timeout,
  unauthorized,
  notFound,
  validation,
  conflict,
  server,
  cancel,
  rateLimit,
  unknown,
}

class CustomException implements Exception {
  final String message;
  final int? statusCode;
  final ExceptionType type;

  /// Machine-readable server code, e.g. `ATTENDANCE_ALREADY_EXISTS`.
  final String? code;

  /// Server validation messages keyed by field name.
  final Map<String, String> fieldErrors;

  const CustomException({
    required this.message,
    required this.type,
    this.statusCode,
    this.code,
    this.fieldErrors = const {},
  });

  static CustomException fromError(
    Object error, {
    String fallbackMessage = 'Something went wrong. Please try again.',
  }) {
    if (error is CustomException) return error;

    if (error is DioException) {
      return _handleDioError(error, fallbackMessage);
    }

    return CustomException(
      message: fallbackMessage,
      type: ExceptionType.unknown,
    );
  }

  /// The messages say what is wrong and, where it helps, what to check. They do
  /// not say "try again", because some screens retry by themselves.
  static CustomException _handleDioError(
    DioException error,
    String fallbackMessage,
  ) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.sendTimeout:
        return const CustomException(
          message: _timeoutMessage,
          type: ExceptionType.timeout,
        );

      case DioExceptionType.connectionError:
        return const CustomException(
          message: _networkMessage,
          type: ExceptionType.network,
        );

      case DioExceptionType.badCertificate:
        return const CustomException(
          message:
              'A secure connection could not be made. Check the date and time '
              'on your phone.',
          type: ExceptionType.network,
        );

      case DioExceptionType.cancel:
        return const CustomException(
          message: 'The request was cancelled.',
          type: ExceptionType.cancel,
        );

      case DioExceptionType.badResponse:
        return _handleStatusCode(
          error.response?.statusCode,
        )._withServerError(error.response?.data);

      default:
        return switch (error.error) {
          // For example, the connection was lost halfway through an answer.
          IOException() => const CustomException(
            message: _networkMessage,
            type: ExceptionType.network,
          ),
          FormatException() => const CustomException(
            message: unreadableMessage,
            type: ExceptionType.server,
          ),
          _ => CustomException(
            message: fallbackMessage,
            type: ExceptionType.unknown,
          ),
        };
    }
  }

  // The phone may well be online while the server is not, so this must not
  // claim that there is no internet.
  static const _networkMessage =
      'Could not reach the server. Check your internet connection.';
  static const _timeoutMessage = 'The server is taking too long to respond.';
  static const unreadableMessage =
      'The server sent an answer that the app could not read.';

  /// Codes whose server text is written for developers, not for employees.
  static const _technicalCodes = {
    'VALIDATION_FAILED',
    'IDEMPOTENCY_KEY_REUSED',
    'INVALID_JSON',
    'INVALID_MONTH',
    'NOT_FOUND',
  };

  /// Prefers the server's own explanation over the generic status message,
  /// except for technical details and for faults inside the server.
  /// Expected body: `{"error": {"code", "message", "fields"}}`.
  CustomException _withServerError(Object? body) {
    if (body is! Map) return this;
    final error = body['error'];
    if (error is! Map) return this;

    final serverMessage = error['message'];
    final serverCode = error['code'];
    final fields = error['fields'];
    final isForEmployees =
        serverMessage is String &&
        serverMessage.trim().isNotEmpty &&
        (statusCode ?? 0) < 500 &&
        !_technicalCodes.contains(serverCode);
    return CustomException(
      message: switch (serverCode) {
        'EMPLOYEE_NOT_FOUND' =>
          'Your employee record was not found. Please contact HR.',
        _ => isForEmployees ? serverMessage : message,
      },
      type: type,
      statusCode: statusCode,
      code: serverCode is String ? serverCode : null,
      fieldErrors: {
        if (fields is Map)
          for (final entry in fields.entries) '${entry.key}': '${entry.value}',
      },
    );
  }

  static CustomException _handleStatusCode(int? statusCode) {
    final (type, message) = switch (statusCode) {
      400 || 422 => (
        ExceptionType.validation,
        'The server did not accept these details.',
      ),
      // There is no login in this app, so do not ask for one.
      401 || 403 => (
        ExceptionType.unauthorized,
        'You do not have access. Please contact HR.',
      ),
      // Also what a stopped ngrok tunnel answers.
      404 => (
        ExceptionType.notFound,
        'The service was not found at the server address.',
      ),
      409 => (
        ExceptionType.conflict,
        'This does not match what the server already has.',
      ),
      408 || 504 => (ExceptionType.timeout, _timeoutMessage),
      429 => (
        ExceptionType.rateLimit,
        'The server is busy. Please wait a moment.',
      ),
      != null && >= 500 => (
        ExceptionType.server,
        'The server has a problem right now. It is not caused by your phone.',
      ),
      _ => (ExceptionType.unknown, 'The server gave an unexpected answer.'),
    };
    return CustomException(
      message: message,
      type: type,
      statusCode: statusCode,
    );
  }

  @override
  String toString() => message;
}
