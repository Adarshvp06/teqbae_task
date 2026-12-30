import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:teqbae_task/core/exception/custom_exception.dart';
import 'package:teqbae_task/core/time/calendar_date.dart';
import 'package:teqbae_task/core/utils/new_id_provider.dart';
import 'package:teqbae_task/features/dashboard/presentation/dashboard_controller.dart';

import '../data/leave_repository.dart';
import '../domain/leave_draft.dart';
import '../domain/leave_request.dart';
import '../domain/leave_validator.dart';
import 'leave_controller.dart';

class LeaveFormState {
  const LeaveFormState({
    this.isSubmitting = false,
    this.fieldErrors = const {},
    this.formError,
  });

  final bool isSubmitting;

  /// From local validation or from the server. The form shows both the same.
  final Map<LeaveField, String> fieldErrors;

  /// A problem that does not belong to one field.
  final String? formError;
}

class LeaveFormController extends Notifier<LeaveFormState> {
  LeaveDraft? _lastDraft;
  String? _requestId;

  @override
  LeaveFormState build() => const LeaveFormState();

  /// Removes a field's error once the employee starts to fix it.
  void clearError(LeaveField field) {
    if (!state.fieldErrors.containsKey(field)) return;
    state = LeaveFormState(
      isSubmitting: state.isSubmitting,
      fieldErrors: {...state.fieldErrors}..remove(field),
      formError: state.formError,
    );
  }

  /// Returns true if the server has the request.
  Future<bool> submit({
    required LeaveType? type,
    required CalendarDate? startDate,
    required CalendarDate? endDate,
    required String reason,
  }) async {
    final data = ref.read(leaveControllerProvider).value;
    if (state.isSubmitting || data == null) return false;

    // An earlier try may have reached the server even though it timed out, and
    // the list may show it by now. Validating would then say that the request
    // overlaps with itself.
    final isLastDraft =
        _lastDraft ==
        (
          type: type,
          startDate: startDate,
          endDate: endDate,
          reason: reason.trim(),
        );
    if (isLastDraft && data.requests.any((r) => r.requestId == _requestId)) {
      return true;
    }

    final errors = validateLeave(
      type: type,
      startDate: startDate,
      endDate: endDate,
      reason: reason,
      today: data.clock.today,
      balance: data.balance,
      existing: data.requests,
    );
    if (errors.isNotEmpty) {
      state = LeaveFormState(fieldErrors: errors);
      return false;
    }

    // The same content keeps its ID, so a retry cannot create a duplicate.
    // Changed content is a new request and gets a new ID.
    if (!isLastDraft) {
      _requestId = ref.read(newIdProvider)();
      _lastDraft = (
        type: type!,
        startDate: startDate!,
        endDate: endDate!,
        reason: reason.trim(),
      );
    }

    // Read now, because the employee may leave the form while it is sending.
    final leave = ref.read(leaveControllerProvider.notifier);
    final dashboard = ref.read(dashboardControllerProvider.notifier);
    state = const LeaveFormState(isSubmitting: true);
    try {
      await ref
          .read(leaveRepositoryProvider)
          .submit(_lastDraft!, requestId: _requestId!);
    } catch (e) {
      final error = CustomException.fromError(e);
      if (ref.mounted) state = _failure(error);
      // The server refused what looked valid here, so the saved data is old.
      if (error.code != null) unawaited(leave.refreshAfterChange());
      return false;
    }

    // Show the new request at once, then fetch the new balance.
    await leave.reload();
    unawaited(leave.refreshAfterChange().then((_) => dashboard.reload()));
    if (ref.mounted) state = const LeaveFormState();
    return true;
  }

  static LeaveFormState _failure(CustomException error) {
    // Only our API refusing the request is a clear "no". After anything else,
    // such as a lost connection, the server may have saved it.
    final isRefused = error.code != null && (error.statusCode ?? 500) < 500;
    if (!isRefused) {
      return LeaveFormState(
        formError:
            '${error.message} Your request may not have been received. Submit '
            'it again without changes: it will not be sent twice.',
      );
    }
    final fields = {
      for (final field in LeaveField.values)
        field: ?error.fieldErrors[field.name],
    };
    return LeaveFormState(
      fieldErrors: fields,
      formError: fields.isEmpty ? error.message : null,
    );
  }
}

final leaveFormControllerProvider =
    NotifierProvider.autoDispose<LeaveFormController, LeaveFormState>(
      LeaveFormController.new,
    );
