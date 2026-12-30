import 'package:flutter/material.dart';
import 'package:teqbae_task/core/constants/constants.dart';
import 'package:teqbae_task/core/extension/theme_extension.dart';

class LeaveSearchField extends StatelessWidget {
  const LeaveSearchField({super.key, required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(paddingXL),
      borderSide: BorderSide.none,
    );
    return TextField(
      controller: controller,
      textInputAction: TextInputAction.search,
      onTapOutside: (_) => FocusScope.of(context).unfocus(),
      decoration: InputDecoration(
        hintText: 'Search here..',
        hintStyle: context.textTheme.bodyMedium?.copyWith(
          color: context.textSecondary.withValues(alpha: opacityStrong),
        ),
        fillColor: context.borderColor,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: paddingLarge,
        ),
        border: border,
        enabledBorder: border,
        focusedBorder: border,
        suffixIcon: controller.text.isEmpty
            ? const Icon(Icons.search_rounded)
            : IconButton(
                tooltip: 'Clear search',
                onPressed: controller.clear,
                icon: const Icon(Icons.close_rounded),
              ),
      ),
    );
  }
}
