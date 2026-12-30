import 'package:dio/dio.dart';
import 'package:teqbae_task/core/exception/custom_exception.dart';

/// Sends a request and reads its JSON body, turning every failure into a
/// [CustomException].
///
/// Reading happens inside the `try` on purpose. A Wi-Fi login page can answer
/// 200 with HTML, and that must count as a failure and not as a saved event.
Future<T> apiCall<T>(
  Future<Response<dynamic>> Function() send,
  T Function(Map<String, dynamic> json) read,
) async {
  final Response<dynamic> response;
  try {
    response = await send();
  } on DioException catch (e) {
    throw CustomException.fromError(e);
  }
  try {
    return read(response.data as Map<String, dynamic>);
  } catch (_) {
    throw CustomException(
      message: CustomException.unreadableMessage,
      type: ExceptionType.server,
      statusCode: response.statusCode,
    );
  }
}
