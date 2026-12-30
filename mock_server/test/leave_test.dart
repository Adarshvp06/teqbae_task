import 'package:test/test.dart';

import 'helpers.dart';

void main() {
  late TestApi api;
  setUp(() => api = TestApi());

  // Seeded: approved casual 9-10 Jan, rejected casual 14-15 Jan,
  // pending sick 19 Jan. Available: casual 10, sick 7.
  Future<ApiResult> send(Object? body) => api.post('/leave/requests', body);

  Future<int> available(String type) async =>
      (await api.get('/leave/balance')).body[type]['available'] as int;

  test('lists requests with all three statuses', () async {
    final body = (await api.get('/leave/requests')).body;
    expect(
      body['requests'].map((r) => r['status']),
      unorderedEquals(['pending', 'approved', 'rejected']),
    );
  });

  test('a valid request is pending and reduces that balance only', () async {
    expect(await available('casual'), 10);
    final result = await send(leave());

    expect(result.status, 201);
    expect(result.body['request'], containsPair('status', 'pending'));
    expect(result.body['request'], containsPair('days', 2));
    expect(await available('casual'), 8);
    expect(await available('sick'), 7);
  });

  test('a retry with the same requestId does not create a second', () async {
    await send(leave());
    final retry = await send(leave());

    expect(retry.status, 200);
    expect(retry.body['replayed'], isTrue);
    expect(await available('casual'), 8);
  });

  test('reusing a requestId for different content is refused', () async {
    await send(leave());
    final result = await send(leave(end: '2027-01-04'));
    expect(result.errorCode, 'IDEMPOTENCY_KEY_REUSED');
  });

  test('start date may be today but not yesterday', () async {
    final past = await send(leave(start: '2026-12-29', end: '2026-12-31'));
    expect(past.status, 422);
    expect(past.errorCode, 'LEAVE_START_IN_PAST');
    expect(past.fields.keys, ['startDate']);

    expect((await send(leave(start: today, end: today))).status, 201);
  });

  test('end date cannot be before start date', () async {
    final result = await send(leave(end: '2027-01-01'));
    expect(result.errorCode, 'LEAVE_END_BEFORE_START');
  });

  test('reason counts only non-whitespace characters', () async {
    final short = await send(leave(reason: 'a b c d e f g h i')); // 9
    expect(short.errorCode, 'LEAVE_REASON_TOO_SHORT');
    expect((await send(leave(reason: 'a b c d e f g h i j'))).status, 201);
  });

  test('can use the whole balance but not one day more', () async {
    final over = await send(
      leave(type: 'sick', start: '2026-12-30', end: '2027-01-06'), // 8 days
    );
    expect(over.errorCode, 'LEAVE_BALANCE_EXCEEDED');

    final exact = await send(
      leave(type: 'sick', start: '2026-12-30', end: '2027-01-05'), // 7 days
    );
    expect(exact.status, 201);
    expect(await available('sick'), 0);
  });

  test('overlap covers shared edges, containment and other types', () async {
    for (final (type, start, end) in [
      ('casual', '2027-01-08', '2027-01-09'), // shares the first day
      ('casual', '2027-01-10', '2027-01-11'), // shares the last day
      ('casual', '2027-01-08', '2027-01-11'), // contains it
      ('sick', '2027-01-09', '2027-01-09'), // different type
      ('casual', '2027-01-19', '2027-01-19'), // pending also blocks
    ]) {
      final result = await send(leave(type: type, start: start, end: end));
      expect(result.errorCode, 'LEAVE_OVERLAP', reason: '$type $start-$end');
    }
  });

  test('adjacent dates and rejected requests do not overlap', () async {
    final adjacent = await send(leave(start: '2027-01-11', end: '2027-01-11'));
    expect(adjacent.status, 201);

    final onRejected = await send(
      leave(id: 'leave-2', start: '2027-01-14', end: '2027-01-15'),
    );
    expect(onRejected.status, 201);
  });

  test('malformed requests list every invalid field', () async {
    final result = await send({'type': 'annual', 'startDate': '2027-02-31'});
    expect(result.status, 422);
    expect(
      result.fields.keys,
      unorderedEquals(['requestId', 'type', 'startDate', 'endDate', 'reason']),
    );
  });
}
