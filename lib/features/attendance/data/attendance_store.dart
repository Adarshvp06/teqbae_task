import 'package:sqflite/sqflite.dart';
import 'package:teqbae_task/core/time/calendar_date.dart';

import '../domain/attendance_event.dart';
import '../domain/attendance_record.dart';
import '../domain/attendance_rules.dart';
import '../domain/day_attendance.dart';

/// Local attendance: the outbox of events and the cached server records.
class AttendanceStore {
  const AttendanceStore(this._db);

  static const _events = 'attendance_events';
  static const _records = 'attendance_records';

  final Database _db;

  /// Saves a new event for sending, or throws [AttendanceRuleException].
  ///
  /// The rules run inside the transaction. Transactions run one at a time, so
  /// of two quick taps the second always sees the first one's event.
  Future<void> addPending(AttendanceEvent event) =>
      _db.transaction((txn) async {
        final violation = checkAttendanceRules(
          day: await _readDay(txn, event.companyDate),
          type: event.type,
          occurredAt: event.occurredAt,
        );
        if (violation != null) throw AttendanceRuleException(violation);

        await txn.insert(_events, {
          'event_id': event.eventId,
          'type': event.type.wireName,
          'company_date': '${event.companyDate}',
          'occurred_at': event.occurredAt.toUtc().toIso8601String(),
          'latitude': event.latitude,
          'longitude': event.longitude,
          'accuracy_metres': event.accuracyMetres,
          'is_mocked': event.isMocked ? 1 : 0,
          'status': SyncStatus.pending.name,
        });
      });

  /// Oldest first, which is the order they must be sent in.
  Future<List<AttendanceEvent>> pendingEvents() => _readPending(_db);

  /// Newest first, so the employee can see what was refused and why.
  Future<List<AttendanceEvent>> rejectedEvents({int limit = 20}) async {
    final rows = await _db.query(
      _events,
      where: 'status = ?',
      whereArgs: [SyncStatus.rejected.name],
      orderBy: 'seq DESC',
      limit: limit,
    );
    return rows.map(_eventFromRow).toList();
  }

  /// Marks the event as sent and saves the server's record in one step, so the
  /// day can never briefly look as if the check-in had disappeared.
  Future<void> markSynced(String eventId, AttendanceRecord record) =>
      _db.transaction((txn) async {
        await _finish(txn, eventId, {'status': SyncStatus.synced.name});
        await _saveRecord(txn, record);
      });

  Future<void> markRejected(
    String eventId, {
    required String? code,
    required String message,
  }) => _finish(_db, eventId, {
    'status': SyncStatus.rejected.name,
    'rejection_code': code,
    'rejection_message': message,
  });

  /// Replaces one month (`YYYY-MM`) of cached records. Events are untouched.
  Future<void> replaceMonth(String month, List<AttendanceRecord> records) =>
      _db.transaction((txn) async {
        await txn.delete(
          _records,
          where: 'date LIKE ?',
          whereArgs: ['$month-%'],
        );
        for (final record in records) {
          await _saveRecord(txn, record);
        }
      });

  Future<DayAttendance> day(CalendarDate date) => _readDay(_db, date);

  /// The most recent days with attendance, newest first, including days that
  /// so far exist only as pending events.
  Future<List<DayAttendance>> latestDays({
    required int limit,
  }) => _db.transaction((txn) async {
    final rows = await txn.query(_records, orderBy: 'date DESC', limit: limit);
    final records = {
      for (final record in rows.map(_recordFromRow)) record.date: record,
    };
    final pending = await _readPending(txn);

    final dates = {
      ...records.keys,
      ...pending.map((e) => e.companyDate),
    }.toList()..sort((a, b) => b.compareTo(a));
    return [
      for (final date in dates.take(limit))
        DayAttendance.merge(date: date, record: records[date], events: pending),
    ];
  });

  Future<DayAttendance> _readDay(DatabaseExecutor db, CalendarDate date) async {
    final rows = await db.query(
      _records,
      where: 'date = ?',
      whereArgs: ['$date'],
    );
    return DayAttendance.merge(
      date: date,
      record: rows.isEmpty ? null : _recordFromRow(rows.single),
      events: await _readPending(db),
    );
  }

  Future<List<AttendanceEvent>> _readPending(DatabaseExecutor db) async {
    final rows = await db.query(
      _events,
      where: 'status = ?',
      whereArgs: [SyncStatus.pending.name],
      orderBy: 'seq',
    );
    return rows.map(_eventFromRow).toList();
  }

  /// Only a pending event can change, so a late answer cannot overwrite a
  /// final result.
  Future<void> _finish(
    DatabaseExecutor db,
    String eventId,
    Map<String, Object?> values,
  ) => db.update(
    _events,
    values,
    where: 'event_id = ? AND status = ?',
    whereArgs: [eventId, SyncStatus.pending.name],
  );

  Future<void> _saveRecord(DatabaseExecutor db, AttendanceRecord record) =>
      db.insert(_records, {
        'date': '${record.date}',
        'check_in_at': record.checkInAt.toUtc().toIso8601String(),
        'check_out_at': record.checkOutAt?.toUtc().toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);

  static AttendanceEvent _eventFromRow(Map<String, Object?> row) =>
      AttendanceEvent(
        eventId: row['event_id']! as String,
        type: AttendanceType.fromWireName(row['type']! as String),
        companyDate: CalendarDate.parse(row['company_date']! as String),
        occurredAt: DateTime.parse(row['occurred_at']! as String),
        latitude: (row['latitude']! as num).toDouble(),
        longitude: (row['longitude']! as num).toDouble(),
        accuracyMetres: (row['accuracy_metres']! as num).toDouble(),
        isMocked: row['is_mocked'] == 1,
        status: SyncStatus.values.byName(row['status']! as String),
        rejectionCode: row['rejection_code'] as String?,
        rejectionMessage: row['rejection_message'] as String?,
      );

  static AttendanceRecord _recordFromRow(Map<String, Object?> row) {
    final checkOutAt = row['check_out_at'] as String?;
    return AttendanceRecord(
      date: CalendarDate.parse(row['date']! as String),
      checkInAt: DateTime.parse(row['check_in_at']! as String),
      checkOutAt: checkOutAt == null ? null : DateTime.parse(checkOutAt),
    );
  }
}
