import 'package:teqbae_task/core/time/calendar_date.dart';

/// One day of attendance as the server knows it.
class AttendanceRecord {
  const AttendanceRecord({
    required this.date,
    required this.checkInAt,
    this.checkOutAt,
  });

  factory AttendanceRecord.fromJson(Map<String, dynamic> json) {
    final checkOutAt = json['checkOutAt'] as String?;
    return AttendanceRecord(
      date: CalendarDate.parse(json['date'] as String),
      checkInAt: DateTime.parse(json['checkInAt'] as String).toUtc(),
      checkOutAt: checkOutAt == null
          ? null
          : DateTime.parse(checkOutAt).toUtc(),
    );
  }

  final CalendarDate date;
  final DateTime checkInAt;
  final DateTime? checkOutAt;
}
