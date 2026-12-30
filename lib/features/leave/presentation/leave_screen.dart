import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:teqbae_task/core/constants/app_colors.dart';
import 'package:teqbae_task/core/constants/constants.dart';
import 'package:teqbae_task/core/routes/route_names.dart';
import 'package:teqbae_task/core/utils/formatters.dart';
import 'package:teqbae_task/core/widgets/back_to_dashboard_button.dart';
import 'package:teqbae_task/core/widgets/data_page.dart';
import 'package:teqbae_task/core/widgets/no_item_found.dart';
import 'package:teqbae_task/features/attendance/presentation/widgets/stale_data_banner.dart';

import '../domain/leave_data.dart';
import '../domain/leave_request.dart';
import 'leave_controller.dart';
import 'widgets/leave_labels.dart';
import 'widgets/leave_request_card.dart';
import 'widgets/leave_search_field.dart';

class LeaveScreen extends ConsumerStatefulWidget {
  const LeaveScreen({super.key});

  @override
  ConsumerState<LeaveScreen> createState() => _LeaveScreenState();
}

class _LeaveScreenState extends ConsumerState<LeaveScreen> {
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => DataPage(
    title: 'Leave Request',
    leading: const BackToDashboardButton(),
    value: ref.watch(leaveControllerProvider),
    onRetry: () => ref.invalidate(leaveControllerProvider),
    onRefresh: ref.read(leaveControllerProvider.notifier).refresh,
    banner: (data) => StaleDataBanner(
      updatedAt: data.updatedAt,
      clock: data.clock,
      error: data.refreshError,
    ),
    floatingActionButton: FloatingActionButton(
      tooltip: 'Apply for leave',
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(defaultBorderRadius),
      ),
      clipBehavior: Clip.antiAlias,
      onPressed: () => _apply(context),
      child: Ink(
        width: 56,
        height: 56,
        decoration: const BoxDecoration(gradient: AppColors.accentGradient),
        child: const Icon(Icons.add_rounded, size: 28, color: Colors.white),
      ),
    ),
    children: (data) => [
      if (data.requests.isNotEmpty) LeaveSearchField(controller: _search),
      ..._requests(data),
      // Keeps the last request clear of the button.
      const SizedBox(height: 72),
    ],
  );

  List<Widget> _requests(LeaveData data) {
    if (data.requests.isEmpty) {
      return const [
        NoItemFound(
          icon: Icons.event_available_rounded,
          title: 'No leave requests',
          message: 'Requests you submit will appear here.',
        ),
      ];
    }
    final found = data.requests.where((r) => _matches(r, _search.text));
    if (found.isEmpty) {
      return const [
        NoItemFound(
          icon: Icons.search_off_rounded,
          title: 'No matching requests',
          message: 'Search by date, type, status or reason.',
          showPullDownRefresh: false,
        ),
      ];
    }
    return [
      for (final request in found)
        LeaveRequestCard(
          key: ValueKey(request.requestId),
          request: request,
          employee: data.employee,
        ),
    ];
  }

  Future<void> _apply(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final submitted = await context.pushNamed<bool>(RouteNames.applyLeave);
    if (submitted ?? false) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Leave request submitted.')),
      );
    }
  }
}

/// Every word has to appear somewhere on the card.
bool _matches(LeaveRequest request, String query) {
  final text = [
    '${request.type.label} leave',
    request.status.name,
    formatDay(request.startDate),
    formatDay(request.endDate),
    request.reason,
  ].join(' ').toLowerCase();
  return query.toLowerCase().trim().split(RegExp(r'\s+')).every(text.contains);
}
