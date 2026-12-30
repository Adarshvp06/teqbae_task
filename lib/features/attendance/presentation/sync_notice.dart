import '../data/sync_service.dart';

/// A short message about a finished sync. Every sync that has something to say
/// creates a new one, so the same text can be shown twice.
class SyncNotice {
  SyncNotice(this.message);

  final String message;
}

/// What to tell the employee about [result], or null to stay quiet.
///
/// "Sync Now" always gets an answer. Automatic syncs are often and usually have
/// nothing to do, so they speak up only when an event was sent or refused.
SyncNotice? noticeFor(SyncResult result, {required bool isManual}) {
  final SyncResult(:synced, :rejected, :error) = result;
  if (!isManual && synced == 0 && rejected == 0) return null;

  final finished = [
    if (synced > 0) '${_events(synced)} synced.',
    if (rejected > 0)
      '${_events(rejected)} rejected. See the reason on the Dashboard.',
  ];
  return SyncNotice(
    [
      ...finished,
      if (error != null)
        '${finished.isEmpty ? 'Could not sync.' : 'The rest could not be sent.'} '
            '${error.message} Your attendance is saved on this phone.'
      else if (finished.isEmpty)
        'No attendance is waiting to sync.',
    ].join(' '),
  );
}

String _events(int count) => count == 1 ? '1 event' : '$count events';
