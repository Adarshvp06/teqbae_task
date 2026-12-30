import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pretty_dio_logger/pretty_dio_logger.dart';

import '../config/app_config.dart';

/// The server address. The reviewer tools can change it while the app runs.
final apiBaseUrlProvider = Provider<String>((ref) => AppConfig.apiBaseUrl);

final dioProvider = Provider<Dio>((ref) {
  final dio = Dio(
    BaseOptions(
      // Kept short: attendance is saved locally first, so failing fast and
      // retrying later is better than making the employee wait.
      connectTimeout: const Duration(seconds: 5),
      sendTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
      headers: {
        'Accept': 'application/json',
        'X-Employee-Id': AppConfig.employeeId,
        // Skips the HTML warning page on free ngrok tunnels.
        'ngrok-skip-browser-warning': 'true',
      },
      contentType: Headers.jsonContentType,
    ),
  );

  // Read for every request, so a new address applies at once without rebuilding
  // everything that uses this client.
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) {
        options.baseUrl = ref.read(apiBaseUrlProvider);
        handler.next(options);
      },
    ),
  );

  if (kDebugMode) {
    dio.interceptors.add(
      PrettyDioLogger(requestBody: true, responseHeader: false),
    );
  }

  ref.onDispose(dio.close);
  return dio;
});
