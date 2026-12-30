import 'package:dio/dio.dart';
import 'package:teqbae_task/core/api/api_call.dart';
import 'package:teqbae_task/core/api/api_constants.dart';

import '../domain/attendance_event.dart';
import '../domain/attendance_record.dart';

class AttendanceApi {
  const AttendanceApi(this._dio);

  final Dio _dio;

  /// Sends one event and returns the server's record for that day. The server
  /// answers a repeated `eventId` with the original result.
  Future<AttendanceRecord> submit(AttendanceEvent event) => apiCall(
    () => _dio.post(
      ApiConstants.attendanceEvents,
      data: {
        'eventId': event.eventId,
        'type': event.type.wireName,
        'occurredAt': event.occurredAt.toUtc().toIso8601String(),
        'latitude': event.latitude,
        'longitude': event.longitude,
        'accuracyMetres': event.accuracyMetres,
        'isMocked': event.isMocked,
      },
    ),
    (json) => AttendanceRecord.fromJson(json['record'] as Map<String, dynamic>),
  );

  /// [month] is `YYYY-MM`.
  Future<List<AttendanceRecord>> fetchMonth(String month) => apiCall(
    () => _dio.get(ApiConstants.attendance, queryParameters: {'month': month}),
    (json) => [
      for (final record in json['records'] as List)
        AttendanceRecord.fromJson(record as Map<String, dynamic>),
    ],
  );
}
