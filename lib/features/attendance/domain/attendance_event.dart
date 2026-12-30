import 'package:teqbae_task/core/time/calendar_date.dart';

enum AttendanceType {
  checkIn('check_in'),
  checkOut('check_out');

  const AttendanceType(this.wireName);

  factory AttendanceType.fromWireName(String name) =>
      values.firstWhere((t) => t.wireName == name);

  /// Used by the API and the database.
  final String wireName;
}

enum SyncStatus { pending, synced, rejected }

/// One tap of Check In or Check Out, saved on the phone before it is sent.
class AttendanceEvent {
  const AttendanceEvent({
    required this.eventId,
    required this.type,
    required this.companyDate,
    required this.occurredAt,
    required this.latitude,
    required this.longitude,
    required this.accuracyMetres,
    required this.isMocked,
    this.status = SyncStatus.pending,
    this.rejectionCode,
    this.rejectionMessage,
  });

  /// Created once per tap and sent unchanged on every retry, so the server can
  /// recognise an event it has already accepted.
  final String eventId;
  final AttendanceType type;
  final CalendarDate companyDate;

  /// UTC.
  final DateTime occurredAt;
  final double latitude;
  final double longitude;
  final double accuracyMetres;
  final bool isMocked;

  final SyncStatus status;
  final String? rejectionCode;
  final String? rejectionMessage;
}
