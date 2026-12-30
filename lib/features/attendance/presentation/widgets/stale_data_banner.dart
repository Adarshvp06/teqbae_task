import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:teqbae_task/core/constants/constants.dart';
import 'package:teqbae_task/core/exception/custom_exception.dart';
import 'package:teqbae_task/core/extension/theme_extension.dart';
import 'package:teqbae_task/core/time/company_clock.dart';
import 'package:teqbae_task/core/utils/formatters.dart';

import '../sync_controller.dart';

/// Says that saved data is being shown, why, and how old it is. Takes no space
/// when the data is up to date.
class StaleDataBanner extends ConsumerWidget {
  const StaleDataBanner({
    super.key,
    required this.updatedAt,
    required this.clock,
    required this.error,
  });

  final DateTime updatedAt;
  final CompanyClock clock;

  /// Why the latest download failed, if it did.
  final CustomException? error;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasNetwork = ref.watch(
      syncControllerProvider.select((s) => s.hasNetwork),
    );
    final error = this.error;
    if (hasNetwork && error == null) return const SizedBox.shrink();

    final reason = hasNetwork ? error!.message : 'You are offline.';
    final updated = formatDateTime(clock.toCompanyTime(updatedAt));
    return Container(
      width: double.infinity,
      color: Colors.amber.withValues(alpha: opacityMedium),
      padding: const EdgeInsets.symmetric(
        horizontal: paddingLarge,
        vertical: padding,
      ),
      child: Row(
        children: [
          Icon(
            hasNetwork ? Icons.cloud_off_rounded : Icons.wifi_off_rounded,
            size: 18,
          ),
          gap,
          Expanded(
            child: Text(
              '$reason Showing data from $updated.',
              style: context.textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}
