import 'package:teqbae_task/core/time/calendar_date.dart';
import 'package:teqbae_task/features/attendance/domain/attendance_event.dart';
import 'package:teqbae_task/features/attendance/domain/attendance_record.dart';

final today = CalendarDate(2026, 12, 30);

/// [hour] is UTC on [today].
DateTime at(int hour, [int minute = 0]) =>
    DateTime.utc(2026, 12, 30, hour, minute);

AttendanceEvent event(
  AttendanceType type, {
  String? id,
  DateTime? occurredAt,
  CalendarDate? date,
  SyncStatus status = SyncStatus.pending,
}) => AttendanceEvent(
  eventId: id ?? type.wireName,
  type: type,
  companyDate: date ?? today,
  occurredAt: occurredAt ?? (type == AttendanceType.checkIn ? at(4) : at(12)),
  latitude: 12.9716,
  longitude: 77.5946,
  accuracyMetres: 8.5,
  isMocked: true,
  status: status,
);

AttendanceRecord record({
  CalendarDate? date,
  DateTime? checkInAt,
  DateTime? checkOutAt,
}) => AttendanceRecord(
  date: date ?? today,
  checkInAt: checkInAt ?? at(4),
  checkOutAt: checkOutAt,
);
