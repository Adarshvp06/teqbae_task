import 'package:sqflite/sqflite.dart';

/// Opens the app database, creating it on first use. Tests pass the desktop
/// [factory] and a temporary [path].
Future<Database> openAppDatabase({
  required DatabaseFactory factory,
  required String path,
}) => factory.openDatabase(
  path,
  options: OpenDatabaseOptions(version: 1, onCreate: _create),
);

Future<void> _create(Database db, int version) async {
  final batch = db.batch();

  // The outbox. `seq` gives the sending order. It never depends on the phone's
  // clock, and AUTOINCREMENT never reuses a number.
  batch.execute('''
    CREATE TABLE attendance_events (
      seq INTEGER PRIMARY KEY AUTOINCREMENT,
      event_id TEXT NOT NULL UNIQUE,
      type TEXT NOT NULL CHECK (type IN ('check_in', 'check_out')),
      company_date TEXT NOT NULL,
      occurred_at TEXT NOT NULL,
      latitude REAL NOT NULL,
      longitude REAL NOT NULL,
      accuracy_metres REAL NOT NULL,
      is_mocked INTEGER NOT NULL,
      status TEXT NOT NULL CHECK (status IN ('pending', 'synced', 'rejected')),
      rejection_code TEXT,
      rejection_message TEXT
    )
  ''');

  // The last line of defence against double taps: at most one waiting event of
  // each type per day. Synced days are guarded by attendance_records.
  batch.execute('''
    CREATE UNIQUE INDEX one_pending_event_per_day_and_type
    ON attendance_events (company_date, type) WHERE status = 'pending'
  ''');

  // The server's version of each day.
  batch.execute('''
    CREATE TABLE attendance_records (
      date TEXT PRIMARY KEY,
      check_in_at TEXT NOT NULL,
      check_out_at TEXT
    )
  ''');

  batch.execute('''
    CREATE TABLE leave_requests (
      request_id TEXT PRIMARY KEY,
      type TEXT NOT NULL,
      start_date TEXT NOT NULL,
      end_date TEXT NOT NULL,
      reason TEXT NOT NULL,
      status TEXT NOT NULL
    )
  ''');

  // Single JSON documents, such as the employee and the leave balance.
  batch.execute('''
    CREATE TABLE cache_entries (
      key TEXT PRIMARY KEY,
      json TEXT NOT NULL,
      fetched_at TEXT NOT NULL
    )
  ''');

  await batch.commit(noResult: true);
}
