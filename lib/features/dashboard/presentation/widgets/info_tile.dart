import 'package:flutter/material.dart';
import 'package:teqbae_task/core/constants/constants.dart';
import 'package:teqbae_task/core/extension/theme_extension.dart';

enum TileTone {
  green(Color(0xFF3E7F60), Color(0xFF2F6149)),
  red(Color(0xFFBF3F3F), Color(0xFF7F2D2D)),
  amber(Color(0xFFFFF3E0), Color(0xFF3D3424)),
  pink(Color(0xFFFFE9E9), Color(0xFF40292B)),
  blush(Color(0xFFFFEAF2), Color(0xFF3B2430));

  const TileTone(this._light, this._dark);

  final Color _light;
  final Color _dark;

  Color background(BuildContext context) =>
      context.theme.brightness == Brightness.light ? _light : _dark;

  Color foreground(BuildContext context) =>
      this == green ||
          this == red ||
          context.theme.brightness == Brightness.dark
      ? Colors.white
      : const Color(0xFF343A56);
}

/// A coloured tile with one large value.
class InfoTile extends StatelessWidget {
  const InfoTile({
    super.key,
    required this.tone,
    required this.icon,
    required this.value,
    required this.label,
    this.backgroundIcon,
  });

  final TileTone tone;
  final IconData icon;
  final String value;
  final String label;

  /// A large, faint picture in the bottom right corner.
  final IconData? backgroundIcon;

  @override
  Widget build(BuildContext context) {
    final foreground = tone.foreground(context);
    return MergeSemantics(
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: tone.background(context),
          borderRadius: BorderRadius.circular(defaultBorderRadius),
        ),
        child: Stack(
          children: [
            if (backgroundIcon != null)
              Positioned(
                right: -14,
                bottom: -14,
                child: Icon(
                  backgroundIcon,
                  size: 110,
                  color: foreground.withValues(alpha: 0.08),
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icon, size: 30, color: foreground),
                  const SizedBox(height: 10),
                  // A fixed height keeps labels level when a long value shrinks.
                  SizedBox(
                    height: MediaQuery.textScalerOf(context).scale(32),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        value,
                        style: context.textTheme.headlineMedium?.copyWith(
                          color: foreground,
                        ),
                      ),
                    ),
                  ),
                  gapSmall,
                  Text(
                    label,
                    style: context.textTheme.bodyLarge?.copyWith(
                      color: foreground,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Two tiles side by side, equally tall.
class TilePair extends StatelessWidget {
  const TilePair(this.first, this.second, {super.key});

  final Widget first;
  final Widget second;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: first),
        const SizedBox(width: 10),
        Expanded(child: second),
      ],
    ),
  );
}
