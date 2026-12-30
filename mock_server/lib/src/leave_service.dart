import 'api_exception.dart';
import 'company_time.dart';

class LeaveRequest {
  const LeaveRequest({
    required this.requestId,
    required this.type,
    required this.startDate,
    required this.endDate,
    required this.reason,
    required this.status,
  });

  final String requestId;
  final String type;
  final String startDate;
  final String endDate;
  final String reason;
  final String status;

  /// Every calendar day counts, including both ends.
  int get days =>
      parseDate(endDate)!.difference(parseDate(startDate)!).inDays + 1;

  /// Rejected requests hold no dates and use no balance.
  bool get isActive => status != LeaveService.rejected;

  Map<String, Object> toJson() => {
    'requestId': requestId,
    'type': type,
    'startDate': startDate,
    'endDate': endDate,
    'days': days,
    'reason': reason,
    'status': status,
  };
}

class LeaveService {
  LeaveService(this._time, {bool withSampleData = false}) {
    if (withSampleData) _seed();
  }

  static const pending = 'pending';
  static const approved = 'approved';
  static const rejected = 'rejected';

  static const _entitlement = {'casual': 12, 'sick': 8};
  static const _minReasonLength = 10;

  final CompanyTime _time;
  final _requestsById = <String, LeaveRequest>{};

  List<LeaveRequest> get requests =>
      _requestsById.values.toList()
        ..sort((a, b) => b.startDate.compareTo(a.startDate));

  Map<String, Object> get balance => {
    for (final type in _entitlement.keys)
      type: {
        'entitled': _entitlement[type]!,
        'approved': _daysWith(type, approved),
        'pending': _daysWith(type, pending),
        'available': _available(type),
      },
  };

  ({LeaveRequest request, bool replayed}) submit(Map<String, Object?> json) {
    final requestId = json['requestId'];
    final type = json['type'];
    final reason = json['reason'];
    final start = parseDate(json['startDate']);
    final end = parseDate(json['endDate']);

    final shapeErrors = {
      if (requestId is! String || requestId.trim().isEmpty)
        'requestId': 'Required.',
      if (!_entitlement.containsKey(type)) 'type': 'Must be casual or sick.',
      if (start == null) 'startDate': 'Must be a valid YYYY-MM-DD date.',
      if (end == null) 'endDate': 'Must be a valid YYYY-MM-DD date.',
      if (reason is! String) 'reason': 'Required.',
    };
    if (shapeErrors.isNotEmpty) {
      throw ApiException(
        422,
        'VALIDATION_FAILED',
        'The leave request is invalid.',
        fields: shapeErrors,
      );
    }

    final request = LeaveRequest(
      requestId: requestId as String,
      type: type as String,
      startDate: formatDate(start!),
      endDate: formatDate(end!),
      reason: (reason as String).trim(),
      status: pending,
    );

    final known = _requestsById[requestId];
    if (known != null) {
      final same =
          known.type == request.type &&
          known.startDate == request.startDate &&
          known.endDate == request.endDate &&
          known.reason == request.reason;
      if (!same) {
        throw const ApiException(
          409,
          'IDEMPOTENCY_KEY_REUSED',
          'This requestId was already used for a different request.',
        );
      }
      return (request: known, replayed: true);
    }

    _checkRules(request);
    _requestsById[requestId] = request;
    return (request: request, replayed: false);
  }

  /// HR's answer. A decision is final, so two HR users cannot silently
  /// overwrite each other.
  LeaveRequest decide(String requestId, {required bool approve}) {
    final request = _requestsById[requestId];
    if (request == null) {
      throw const ApiException(
        404,
        'LEAVE_NOT_FOUND',
        'This leave request does not exist.',
      );
    }
    if (request.status != pending) {
      throw ApiException(
        409,
        'LEAVE_ALREADY_DECIDED',
        'This request is already ${request.status}.',
      );
    }
    return _requestsById[requestId] = LeaveRequest(
      requestId: request.requestId,
      type: request.type,
      startDate: request.startDate,
      endDate: request.endDate,
      reason: request.reason,
      status: approve ? approved : rejected,
    );
  }

  void _checkRules(LeaveRequest request) {
    Never fail(String code, String field, String message) =>
        throw ApiException(422, code, message, fields: {field: message});

    // YYYY-MM-DD strings sort in date order, so they compare directly.
    if (request.startDate.compareTo(_time.today) < 0) {
      fail(
        'LEAVE_START_IN_PAST',
        'startDate',
        'Start date cannot be before today.',
      );
    }
    if (request.endDate.compareTo(request.startDate) < 0) {
      fail(
        'LEAVE_END_BEFORE_START',
        'endDate',
        'End date cannot be before the start date.',
      );
    }
    if (request.reason.replaceAll(RegExp(r'\s'), '').length <
        _minReasonLength) {
      fail(
        'LEAVE_REASON_TOO_SHORT',
        'reason',
        'Reason needs at least $_minReasonLength non-space characters.',
      );
    }
    final available = _available(request.type);
    if (request.days > available) {
      fail(
        'LEAVE_BALANCE_EXCEEDED',
        'endDate',
        'You asked for ${request.days} ${request.days == 1 ? 'day' : 'days'} '
            'but have $available available.',
      );
    }
    final overlaps = _requestsById.values.any(
      (r) =>
          r.isActive &&
          request.startDate.compareTo(r.endDate) <= 0 &&
          request.endDate.compareTo(r.startDate) >= 0,
    );
    if (overlaps) {
      fail(
        'LEAVE_OVERLAP',
        'startDate',
        'These dates overlap an existing request.',
      );
    }
  }

  int _daysWith(String type, String status) => _requestsById.values
      .where((r) => r.type == type && r.status == status)
      .fold(0, (sum, r) => sum + r.days);

  int _available(String type) =>
      _entitlement[type]! -
      _daysWith(type, approved) -
      _daysWith(type, pending);

  void _seed() {
    void add(String type, int from, int to, String status, String reason) {
      final id = 'seed-leave-${_requestsById.length + 1}';
      _requestsById[id] = LeaveRequest(
        requestId: id,
        type: type,
        startDate: addDays(_time.today, from),
        endDate: addDays(_time.today, to),
        reason: reason,
        status: status,
      );
    }

    add('casual', 10, 11, approved, 'Family function out of town');
    add('casual', 15, 16, rejected, 'Personal work at home');
    add('sick', 20, 20, pending, 'Scheduled medical check-up');
  }
}
