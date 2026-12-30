import 'package:flutter/material.dart';
import 'package:teqbae_task/core/constants/constants.dart';
import 'package:teqbae_task/core/extension/theme_extension.dart';

/// A rounded card with a soft shadow, for one item of a list.
class SoftCard extends StatelessWidget {
  const SoftCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(paddingLarge),
    decoration: BoxDecoration(
      color: context.theme.brightness == Brightness.light
          ? Colors.white
          : const Color(0xFF2A2A2A),
      borderRadius: BorderRadius.circular(20),
      boxShadow: const [
        BoxShadow(
          color: Color(0x14000000),
          offset: Offset(0, 2),
          blurRadius: 12,
        ),
      ],
    ),
    child: child,
  );
}

/// The tinted area inside a [SoftCard] that holds its [Detail]s.
class DetailPanel extends StatelessWidget {
  const DetailPanel({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: context.theme.brightness == Brightness.light
          ? const Color(0xFFFFF5F8)
          : Colors.white.withValues(alpha: 0.05),
      borderRadius: BorderRadius.circular(defaultBorderRadius),
    ),
    child: child,
  );
}

/// A small label with an icon, and its value below.
class Detail extends StatelessWidget {
  const Detail({
    super.key,
    required this.icon,
    required this.color,
    required this.label,
    required this.child,
    this.alignment = CrossAxisAlignment.start,
  });

  final IconData icon;
  final MaterialColor color;
  final String label;
  final Widget child;
  final CrossAxisAlignment alignment;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Column(
      crossAxisAlignment: alignment,
      children: [
        // Shrinks instead of wrapping, so that values stay level.
        SizedBox(
          height: MediaQuery.textScalerOf(context).scale(16),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              children: [
                Icon(icon, size: 14, color: color.shade700),
                gapSmall,
                Text(
                  label,
                  style: context.textTheme.bodySmall?.copyWith(
                    fontSize: 11,
                    color: context.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
        gapSmall,
        DefaultTextStyle.merge(
          style: context.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
          child: child,
        ),
      ],
    ),
  );
}
