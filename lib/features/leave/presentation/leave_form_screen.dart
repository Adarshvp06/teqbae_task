import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:teqbae_task/core/constants/app_colors.dart';
import 'package:teqbae_task/core/constants/constants.dart';
import 'package:teqbae_task/core/extension/theme_extension.dart';
import 'package:teqbae_task/core/time/calendar_date.dart';
import 'package:teqbae_task/core/utils/formatters.dart';
import 'package:teqbae_task/features/attendance/presentation/sync_controller.dart';

import '../domain/leave_data.dart';
import '../domain/leave_request.dart';
import '../domain/leave_validator.dart';
import 'leave_controller.dart';
import 'leave_form_controller.dart';
import 'widgets/leave_labels.dart';

/// Closes with `true` once the server has the request.
class LeaveFormScreen extends ConsumerStatefulWidget {
  const LeaveFormScreen({super.key});

  @override
  ConsumerState<LeaveFormScreen> createState() => _LeaveFormScreenState();
}

class _LeaveFormScreenState extends ConsumerState<LeaveFormScreen> {
  final _reason = TextEditingController();
  final _scroll = ScrollController();
  LeaveType? _type;
  CalendarDate? _startDate;
  CalendarDate? _endDate;

  LeaveFormController get _controller =>
      ref.read(leaveFormControllerProvider.notifier);

  @override
  void dispose() {
    _reason.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(leaveControllerProvider).value;
    return Scaffold(
      appBar: AppBar(title: const Text('Apply for leave')),
      body: data == null
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: _form(context, data),
              ),
            ),
    );
  }

  Widget _form(BuildContext context, LeaveData data) {
    final form = ref.watch(leaveFormControllerProvider);
    final hasNetwork = ref.watch(
      syncControllerProvider.select((s) => s.hasNetwork),
    );
    final errors = form.fieldErrors;
    final start = _startDate;
    final end = _endDate;

    final submit = _SubmitSection(
      error: form.formError,
      hasNetwork: hasNetwork,
      isSubmitting: form.isSubmitting,
      onSubmit: _submit,
    );

    Widget fields({required bool isPinned}) => ListView(
      controller: _scroll,
      padding: const EdgeInsets.all(paddingLarge),
      children: [
        Text('Leave type', style: context.textTheme.bodyMedium),
        gap,
        Wrap(
          spacing: padding,
          runSpacing: padding,
          children: [
            for (final type in LeaveType.values)
              ChoiceChip(
                label: Text(
                  '${type.label} '
                  '(${formatDays(data.balance.availableFor(type))} left)',
                ),
                selected: _type == type,
                onSelected: (_) {
                  setState(() => _type = type);
                  _controller
                    ..clearError(LeaveField.type)
                    // The balance error is shown on the end date.
                    ..clearError(LeaveField.endDate);
                },
              ),
          ],
        ),
        if (errors[LeaveField.type] case final error?) _ErrorText(error),
        gapLarge,
        _DateField(
          label: 'Start date',
          value: start,
          error: errors[LeaveField.startDate],
          onTap: () => _pickDate(
            data,
            initial: start,
            onPicked: (date) {
              _startDate = date;
              // Picking the start again is easier with a sensible end.
              if (end != null && end.isBefore(date)) _endDate = date;
            },
          ),
        ),
        gapLarge,
        _DateField(
          label: 'End date',
          value: end,
          error: errors[LeaveField.endDate],
          onTap: () => _pickDate(
            data,
            initial: end ?? start,
            onPicked: (date) => _endDate = date,
          ),
        ),
        if (start != null && end != null && !end.isBefore(start)) ...[
          gap,
          Text(
            'Total: ${formatDays(leaveDays(start, end))}, counting weekends.',
            style: context.textTheme.bodySmall,
          ),
        ],
        gapLarge,
        TextField(
          controller: _reason,
          minLines: 3,
          maxLines: 5,
          textCapitalization: TextCapitalization.sentences,
          onChanged: (_) => _controller.clearError(LeaveField.reason),
          decoration: InputDecoration(
            labelText: 'Reason',
            alignLabelWithHint: true,
            helperText: 'At least $minReasonLength characters',
            errorText: errors[LeaveField.reason],
            errorMaxLines: 3,
          ),
        ),
        if (!isPinned) ...[gapLarge, submit],
      ],
    );

    // Submit stays below the scrolling fields, so the keyboard cannot cover
    // it. In landscape the keyboard leaves no room, so there it scrolls too.
    return LayoutBuilder(
      builder: (context, constraints) {
        final isPinned = constraints.maxHeight >= 200;
        return Column(
          children: [
            Expanded(child: fields(isPinned: isPinned)),
            if (isPinned)
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: constraints.maxHeight * 0.6,
                ),
                child: SingleChildScrollView(
                  reverse: true, // the button first, if a message is long
                  padding: const EdgeInsets.fromLTRB(
                    paddingLarge,
                    padding,
                    paddingLarge,
                    paddingLarge,
                  ),
                  child: submit,
                ),
              ),
          ],
        );
      },
    );
  }

  Future<void> _pickDate(
    LeaveData data, {
    required CalendarDate? initial,
    required void Function(CalendarDate date) onPicked,
  }) async {
    DateTime local(CalendarDate d) => DateTime(d.year, d.month, d.day);
    FocusScope.of(context).unfocus();

    final today = data.clock.today;
    final picked = await showDatePicker(
      context: context,
      currentDate: local(today),
      firstDate: local(today),
      lastDate: local(today.addDays(365)),
      initialDate: local(
        initial == null || initial.isBefore(today) ? today : initial,
      ),
    );
    if (picked == null || !mounted) return;
    setState(() => onPicked(CalendarDate.fromDateTime(picked)));
    // Overlap and balance depend on both dates.
    _controller
      ..clearError(LeaveField.startDate)
      ..clearError(LeaveField.endDate);
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final submitted = await _controller.submit(
      type: _type,
      startDate: _startDate,
      endDate: _endDate,
      reason: _reason.text,
    );
    if (!mounted) return;
    if (submitted) return Navigator.of(context).pop(true);

    // The other fields are above the reason, perhaps out of view.
    final errors = ref.read(leaveFormControllerProvider).fieldErrors;
    if (errors.keys.any((field) => field != LeaveField.reason) &&
        _scroll.hasClients) {
      await _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
  }
}

/// The button, and above it why the request failed or cannot be sent.
class _SubmitSection extends StatelessWidget {
  const _SubmitSection({
    required this.error,
    required this.hasNetwork,
    required this.isSubmitting,
    required this.onSubmit,
  });

  final String? error;
  final bool hasNetwork;
  final bool isSubmitting;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (error case final error?) ...[_ErrorText(error), gapLarge],
      if (!hasNetwork) ...[
        Text(
          'You are offline. Connect to the internet to submit.',
          style: context.textTheme.bodyMedium,
        ),
        gapLarge,
      ],
      FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primaryColor,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(buttonHeight),
        ),
        onPressed: hasNetwork && !isSubmitting ? onSubmit : null,
        child: Text(isSubmitting ? 'Submitting…' : 'Submit'),
      ),
    ],
  );
}

class _DateField extends StatelessWidget {
  const _DateField({
    required this.label,
    required this.value,
    required this.error,
    required this.onTap,
  });

  final String label;
  final CalendarDate? value;
  final String? error;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final value = this.value;
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(defaultBorderRadius),
        child: InputDecorator(
          isEmpty: value == null,
          decoration: InputDecoration(
            labelText: label,
            errorText: error,
            errorMaxLines: 3,
            suffixIcon: const Icon(Icons.calendar_today_rounded),
          ),
          child: value == null ? null : Text(formatDay(value)),
        ),
      ),
    );
  }
}

class _ErrorText extends StatelessWidget {
  const _ErrorText(this.message);

  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: padding),
    child: Text(
      message,
      style: context.textTheme.bodySmall?.copyWith(
        color: context.colorScheme.error,
      ),
    ),
  );
}
