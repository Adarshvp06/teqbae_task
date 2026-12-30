import 'package:flutter/material.dart';
import 'package:teqbae_task/core/constants/app_colors.dart';
import 'package:teqbae_task/core/constants/constants.dart';
import 'package:teqbae_task/core/extension/theme_extension.dart';

class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isLight = context.theme.brightness == Brightness.light;
    // Material, so that tap effects of the content are visible.
    return Material(
      color: isLight ? Colors.white : AppColors.cardDark,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(defaultBorderRadius),
        side: BorderSide(color: context.borderColor),
      ),
      child: SizedBox(
        width: double.infinity,
        child: Padding(
          padding: const EdgeInsets.all(paddingLarge),
          child: child,
        ),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.isLarge = false});

  final String text;

  /// For a title on the page itself, not inside a card.
  final bool isLarge;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style:
        (isLarge
                ? context.textTheme.headlineSmall?.copyWith(fontSize: 18)
                : context.textTheme.bodyLarge)
            ?.copyWith(fontWeight: FontWeight.w700),
  );
}
