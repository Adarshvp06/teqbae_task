import 'package:flutter_test/flutter_test.dart';
import 'package:teqbae_task/core/database/cache_store.dart';
import 'package:teqbae_task/core/time/calendar_date.dart';
import 'package:teqbae_task/features/dashboard/domain/workspace.dart';
import 'package:teqbae_task/features/leave/data/leave_store.dart';
import 'package:teqbae_task/features/leave/domain/leave_balance.dart';
import 'package:teqbae_task/features/leave/domain/leave_request.dart';

import '../test_database.dart';

void main() {
  late TestDatabase database;
  setUp(() async => database = await TestDatabase.create());

  final fetchedAt = DateTime.utc(2026, 12, 30, 4);

  test('workspace and balance survive a restart', () async {
    final workspace = {
      'employee': {'id': 'E1', 'name': 'Asha', 'department': 'Eng'},
      'office': {
        'name': 'HQ',
        'latitude': 12.5,
        'longitude': 77, // JSON whole numbers arrive as int
        'radiusMetres': 200,
      },
      'companyTimezone': 'Asia/Kolkata',
    };
    final balance = {
      'casual': {'entitled': 12, 'available': 10},
      'sick': {'entitled': 8, 'available': 7},
    };
    final cache = CacheStore(database.db);
    await cache.save(
      'workspace',
      Workspace.fromJson(workspace).toJson(),
      fetchedAt: fetchedAt,
    );
    await cache.save(
      'balance',
      LeaveBalance.fromJson(balance).toJson(),
      fetchedAt: fetchedAt,
    );
    await database.reopen();

    final reopened = CacheStore(database.db);
    final saved = (await reopened.read('workspace'))!;
    expect(saved.fetchedAt, fetchedAt);
    expect(saved.json, workspace);
    final savedBalance = LeaveBalance.fromJson(
      (await reopened.read('balance'))!.json,
    );
    expect(savedBalance.availableFor(LeaveType.casual), 10);
    expect(savedBalance.availableFor(LeaveType.sick), 7);
  });

  test('a missing key is null and saving again replaces', () async {
    final cache = CacheStore(database.db);
    expect(await cache.read('x'), isNull);
    await cache.save('x', {'v': 1}, fetchedAt: fetchedAt);
    await cache.save('x', {'v': 2}, fetchedAt: fetchedAt);
    expect((await cache.read('x'))!.json, {'v': 2});
  });

  test('leave requests are cached, updated and replaced', () async {
    LeaveRequest request(String id, int day, LeaveStatus status) =>
        LeaveRequest(
          requestId: id,
          type: LeaveType.sick,
          startDate: CalendarDate(2027, 1, day),
          endDate: CalendarDate(2027, 1, day + 1),
          reason: 'Medical check-up',
          status: status,
        );
    await LeaveStore(database.db).replaceAll([
      request('a', 1, LeaveStatus.pending),
      request('b', 5, LeaveStatus.approved),
    ]);
    await database.reopen();

    final store = LeaveStore(database.db);
    await store.save(request('a', 1, LeaveStatus.rejected));
    final all = await store.all();
    expect(all.map((r) => r.requestId), ['b', 'a']);
    expect(all.last.status, LeaveStatus.rejected);
    expect(all.last.days, 2);

    await store.replaceAll([request('c', 9, LeaveStatus.pending)]);
    expect((await store.all()).single.requestId, 'c');
  });
}
