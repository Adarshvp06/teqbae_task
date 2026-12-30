import 'package:teqbae_task/core/exception/custom_exception.dart';
import 'package:teqbae_task/core/utils/mutex.dart';

import 'attendance_api.dart';
import 'attendance_store.dart';

class SyncResult {
  const SyncResult({this.synced = 0, this.rejected = 0, this.error});

  final int synced;
  final int rejected;

  /// Why syncing stopped early. The remaining events are still pending.
  final CustomException? error;
}

/// Sends pending events to the server, one at a time, oldest first.
class SyncService {
  SyncService(this._api, this._store);

  final AttendanceApi _api;
  final AttendanceStore _store;

  /// Sending and refreshing never overlap. Otherwise history fetched just
  /// before a check-in was accepted could overwrite the new record.
  final _mutex = Mutex();

  Future<SyncResult>? _running;
  bool _runAgain = false;

  /// Safe to call at any time. If a sync is already running, this joins it and
  /// makes it check once more for events added in the meantime.
  Future<SyncResult> sync() {
    _runAgain = true;
    return _running ??= _run();
  }

  /// Downloads the given months (`YYYY-MM`) and replaces the cached copies.
  Future<void> refreshHistory(Iterable<String> months) =>
      _mutex.run(() => _refresh(months));

  Future<SyncResult> _run() async {
    var synced = 0;
    var rejected = 0;
    CustomException? error;
    try {
      while (_runAgain && error == null) {
        _runAgain = false;
        final result = await _mutex.run(_sendPending);
        synced += result.synced;
        rejected += result.rejected;
        error = result.error;
      }
      return SyncResult(synced: synced, rejected: rejected, error: error);
    } finally {
      _running = null;
    }
  }

  Future<SyncResult> _sendPending() async {
    var synced = 0;
    final rejectedMonths = <String>[];
    CustomException? error;

    for (final event in await _store.pendingEvents()) {
      try {
        final record = await _api.submit(event);
        await _store.markSynced(event.eventId, record);
        synced++;
      } on CustomException catch (e) {
        if (!_isFinalRejection(e)) {
          // Unknown outcome, or a temporary problem. Stop here, so a check-out
          // can never reach the server before its check-in.
          error = e;
          break;
        }
        await _store.markRejected(
          event.eventId,
          code: e.code,
          message: e.message,
        );
        rejectedMonths.add(event.companyDate.monthKey);
      }
    }

    if (rejectedMonths.isNotEmpty) await _tryRefresh(rejectedMonths);
    return SyncResult(
      synced: synced,
      rejected: rejectedMonths.length,
      error: error,
    );
  }

  /// Only our own API saying "this event is invalid" is final. Anything else
  /// keeps the event, because rejecting a good check-in loses it. For example,
  /// a stopped ngrok tunnel answers 404 with its own page and no error code.
  static bool _isFinalRejection(CustomException e) =>
      e.code != null && const {400, 409, 422}.contains(e.statusCode);

  /// After a rejection the server knows something the phone does not, such as
  /// a check-in from another device, so fetch it.
  Future<void> _tryRefresh(List<String> months) async {
    try {
      await _refresh(months.toSet());
    } on CustomException {
      // The rejection is already saved. The next refresh will catch up.
    }
  }

  Future<void> _refresh(Iterable<String> months) async {
    for (final month in months) {
      await _store.replaceMonth(month, await _api.fetchMonth(month));
    }
  }
}
