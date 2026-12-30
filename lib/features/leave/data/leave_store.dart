import 'package:sqflite/sqflite.dart';
import 'package:teqbae_task/core/time/calendar_date.dart';

import '../domain/leave_request.dart';

/// Cached leave requests, for viewing offline.
class LeaveStore {
  const LeaveStore(this._db);

  static const _table = 'leave_requests';

  final Database _db;

  Future<void> replaceAll(List<LeaveRequest> requests) =>
      _db.transaction((txn) async {
        await txn.delete(_table);
        for (final request in requests) {
          await _save(txn, request);
        }
      });

  Future<void> save(LeaveRequest request) => _save(_db, request);

  /// Latest start date first.
  Future<List<LeaveRequest>> all() async {
    final rows = await _db.query(_table, orderBy: 'start_date DESC');
    return [
      for (final row in rows)
        LeaveRequest(
          requestId: row['request_id']! as String,
          type: LeaveType.values.byName(row['type']! as String),
          startDate: CalendarDate.parse(row['start_date']! as String),
          endDate: CalendarDate.parse(row['end_date']! as String),
          reason: row['reason']! as String,
          status: LeaveStatus.values.byName(row['status']! as String),
        ),
    ];
  }

  Future<void> _save(DatabaseExecutor db, LeaveRequest request) =>
      db.insert(_table, {
        'request_id': request.requestId,
        'type': request.type.name,
        'start_date': '${request.startDate}',
        'end_date': '${request.endDate}',
        'reason': request.reason,
        'status': request.status.name,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
}
