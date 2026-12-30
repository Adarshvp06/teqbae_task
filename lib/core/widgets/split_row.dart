import 'package:flutter/material.dart';
import 'package:teqbae_task/core/constants/constants.dart';
import 'package:teqbae_task/core/extension/theme_extension.dart';

/// Text on the left and a badge or button on the right. With large system
/// text there is no room for both, so [trailing] moves below.
class SplitRow extends StatelessWidget {
  const SplitRow({super.key, required this.text, required this.trailing});

  final Widget text;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    if (context.hasLargeText) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [text, gapSmall, trailing],
      );
    }
    return Row(
      children: [
        Expanded(child: text),
        gap,
        trailing,
      ],
    );
  }
}
