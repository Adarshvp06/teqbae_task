import 'dart:math';

import 'api_exception.dart';
import 'company_time.dart';
import 'employee_directory.dart';

class AttendanceEvent {
  AttendanceEvent({
    required this.eventId,
    required this.type,
    required this.occurredAt,
    required this.latitude,
    required this.longitude,
    required this.isMocked,
  });

  /// Validates the shape of the request body.
  factory AttendanceEvent.fromJson(Map<String, Object?> json) {
    final fields = <String, String>{};

    final eventId = json['eventId'];
    if (eventId is! String || eventId.trim().isEmpty) {
      fields['eventId'] = 'Required.';
    }
    final type = json['type'];
    if (type != checkIn && type != checkOut) {
      fields['type'] = 'Must be check_in or check_out.';
    }
    final rawTime = json['occurredAt'];
    final occurredAt = rawTime is String ? DateTime.tryParse(rawTime) : null;
    // Dart marks a parsed time as UTC only if it had a Z or an offset. A time
    // without one is ambiguous, so it is refused.
    if (occurredAt == null || !occurredAt.isUtc) {
      fields['occurredAt'] = 'Must be an ISO-8601 time with an offset.';
    }
    final latitude = json['latitude'];
    if (latitude is! num || latitude < -90 || latitude > 90) {
      fields['latitude'] = 'Must be between -90 and 90.';
    }
    final longitude = json['longitude'];
    if (longitude is! num || longitude < -180 || longitude > 180) {
      fields['longitude'] = 'Must be between -180 and 180.';
    }
    if (fields.isNotEmpty) {
      throw ApiException(
        422,
        'VALIDATION_FAILED',
        'The attendance event is invalid.',
        fields: fields,
      );
    }

    return AttendanceEvent(
      eventId: eventId as String,
      type: type as String,
      occurredAt: occurredAt!,
      latitude: (latitude as num).toDouble(),
      longitude: (longitude as num).toDouble(),
      isMocked: json['isMocked'] == true,
    );
  }

  static const checkIn = 'check_in';
  static const checkOut = 'check_out';

  final String eventId;
  final String type;
  final DateTime occurredAt;
  final double latitude;
  final double longitude;
  final bool isMocked;

  bool sameContentAs(AttendanceEvent other) =>
      type == other.type &&
      occurredAt == other.occurredAt &&
      latitude == other.latitude &&
      longitude == other.longitude;

  Map<String, Object> toJson() => {
    'eventId': eventId,
    'type': type,
    'occurredAt': occurredAt.toIso8601String(),
    'latitude': latitude,
    'longitude': longitude,
    'isMocked': isMocked,
  };
}

class AttendanceRecord {
  AttendanceRecord(this.date, this.checkIn);

  final String date;
  final AttendanceEvent checkIn;
  AttendanceEvent? checkOut;

  Map<String, Object?> toJson() => {
    'date': date,
    'checkInAt': checkIn.occurredAt.toIso8601String(),
    'checkInEventId': checkIn.eventId,
    'checkOutAt': checkOut?.occurredAt.toIso8601String(),
    'checkOutEventId': checkOut?.eventId,
  };
}

/// Attendance rules and storage.
///
/// [submit] has no `await`, and a Dart isolate runs one piece of code at a
/// time, so two simultaneous requests cannot both pass the duplicate check. A
/// real server needs a database transaction and unique constraints for this.
class AttendanceService {
  AttendanceService(
    this._office,
    this._time, {
    required double Function() radiusMetres,
    bool withSampleData = false,
  }) : _radiusMetres = radiusMetres {
    if (withSampleData) _seed();
  }

  static const _clockTolerance = Duration(minutes: 5);

  final Office _office;
  final double Function() _radiusMetres;
  final CompanyTime _time;

  final _recordsByDate = <String, AttendanceRecord>{};
  final _eventsById = <String, AttendanceEvent>{};

  /// Accepted events in the order they arrived.
  Iterable<AttendanceEvent> get acceptedEvents => _eventsById.values;

  List<AttendanceRecord> forMonth(String month) =>
      _recordsByDate.values.where((r) => r.date.startsWith('$month-')).toList()
        ..sort((a, b) => b.date.compareTo(a.date));

  ({AttendanceRecord record, bool replayed}) submit(AttendanceEvent event) {
    final date = _time.dateOf(event.occurredAt);

    // Idempotency comes first: a retry of an accepted event returns the
    // original result instead of failing the "already checked in" rule.
    final known = _eventsById[event.eventId];
    if (known != null) {
      if (!known.sameContentAs(event)) {
        throw const ApiException(
          409,
          'IDEMPOTENCY_KEY_REUSED',
          'This eventId was already used for a different event.',
        );
      }
      return (record: _recordsByDate[date]!, replayed: true);
    }

    if (event.occurredAt.isAfter(_time.nowUtc.add(_clockTolerance))) {
      throw const ApiException(
        422,
        'EVENT_IN_FUTURE',
        'The event time is in the future. Check the device clock.',
      );
    }

    final distance = distanceMetres(
      event.latitude,
      event.longitude,
      _office.latitude,
      _office.longitude,
    );
    if (distance > _radiusMetres()) {
      throw ApiException(
        422,
        'OUTSIDE_PERMITTED_AREA',
        'You were ${distance.round()} m from the office. The limit is '
            '${_radiusMetres().round()} m.',
      );
    }

    final record = _recordsByDate[date];
    if (event.type == AttendanceEvent.checkIn) {
      if (record != null) {
        throw ApiException(
          409,
          'ATTENDANCE_ALREADY_EXISTS',
          'A check-in already exists for $date.',
        );
      }
      _recordsByDate[date] = AttendanceRecord(date, event);
    } else {
      if (record == null) {
        throw ApiException(
          422,
          'CHECK_IN_REQUIRED',
          'There is no check-in for $date.',
        );
      }
      if (record.checkOut != null) {
        throw ApiException(
          409,
          'ATTENDANCE_ALREADY_EXISTS',
          'A check-out already exists for $date.',
        );
      }
      if (event.occurredAt.isBefore(record.checkIn.occurredAt)) {
        throw const ApiException(
          422,
          'CHECK_OUT_BEFORE_CHECK_IN',
          'Check-out cannot be earlier than check-in.',
        );
      }
      record.checkOut = event;
    }

    _eventsById[event.eventId] = event;
    return (record: _recordsByDate[date]!, replayed: false);
  }

  /// Acts as another device that recorded the same attendance first, so the
  /// real rules then produce the conflict.
  void recordFromAnotherDevice(AttendanceEvent event) {
    if (_eventsById.containsKey(event.eventId)) return;
    final record = _recordsByDate[_time.dateOf(event.occurredAt)];
    final alreadyExists = event.type == AttendanceEvent.checkIn
        ? record != null
        : record?.checkOut != null;
    if (alreadyExists) return;

    submit(
      AttendanceEvent(
        eventId: 'other-device-${event.eventId}',
        type: event.type,
        occurredAt: event.occurredAt,
        latitude: _office.latitude,
        longitude: _office.longitude,
        isMocked: false,
      ),
    );
  }

  /// Complete records for the seven days before today. Today starts empty.
  void _seed() {
    for (var daysAgo = 7; daysAgo >= 1; daysAgo--) {
      final date = addDays(_time.today, -daysAgo);
      AttendanceEvent event(String type, int hour, int minute) =>
          AttendanceEvent(
            eventId: 'seed-$date-$type',
            type: type,
            occurredAt: _time.instantAt(date, hour, minute),
            latitude: _office.latitude,
            longitude: _office.longitude,
            isMocked: false,
          );
      submit(event(AttendanceEvent.checkIn, 9, daysAgo * 3));
      submit(event(AttendanceEvent.checkOut, 18, daysAgo * 2));
    }
  }
}

/// Great-circle distance (haversine).
double distanceMetres(double lat1, double lng1, double lat2, double lng2) {
  const earthRadius = 6371000.0;
  double rad(double degrees) => degrees * pi / 180;
  final a =
      pow(sin(rad(lat2 - lat1) / 2), 2) +
      cos(rad(lat1)) * cos(rad(lat2)) * pow(sin(rad(lng2 - lng1) / 2), 2);
  return 2 * earthRadius * asin(min(1, sqrt(a)));
}
