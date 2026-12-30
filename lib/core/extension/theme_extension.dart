import 'package:flutter/material.dart';
import 'package:teqbae_task/core/constants/app_colors.dart';
import 'package:teqbae_task/core/constants/constants.dart';

extension ThemeExtension on BuildContext {
  ThemeData get theme => Theme.of(this);
  TextTheme get textTheme => theme.textTheme;
  ColorScheme get colorScheme => theme.colorScheme;
  Color get textSecondary => colorScheme.secondary;
  Color get textMuted => textSecondary.withValues(alpha: opacityStrong);

  /// Side-by-side layouts have to stack at these system text sizes.
  bool get hasLargeText => MediaQuery.textScalerOf(this).scale(10) > 13;
  Color get borderColor => theme.brightness == Brightness.light
      ? AppColors.borderLight
      : AppColors.borderDark;
}
