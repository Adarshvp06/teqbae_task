import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:teqbae_task/core/constants/app_colors.dart';
import 'package:teqbae_task/core/extension/theme_extension.dart';
import '../constants/constants.dart';

class NoItemFound extends StatelessWidget {
  final String title;
  final String message;
  final IconData? icon;
  final bool showPullDownRefresh;
  const NoItemFound({
    super.key,
    this.title = 'No Items Found',
    this.message = 'It looks like there is nothing here yet.',
    this.icon,
    this.showPullDownRefresh = true,
  });

  @override
  Widget build(BuildContext context) {

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: paddingXXL),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null)
              Container(
                padding: const EdgeInsets.all(middlePadding),
                decoration: BoxDecoration(
                  color: AppColors.primaryColor.withValues(alpha: opacityLow),
                  shape: BoxShape.circle,
                ),
                child: icon != null
                    ? Icon(icon, size: 45.r, color: AppColors.primaryColor)
                    : null,
              ),
            gapLarge,
            Text(
              title,
              style: context.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
              textAlign: TextAlign.center,
            ),
            gap,
            Text(
              message,
              style: context.textTheme.bodyMedium?.copyWith(
                color: context.textSecondary,
                height: 1.5,
              ),
              textAlign: TextAlign.center,
            ),
            gapLarge,
            if (showPullDownRefresh)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 18.sp,
                    color: AppColors.primaryColor.withValues(alpha: opacityLow),
                  ),
                  gapSmall,
                  Text(
                    "Pull down to refresh",
                    style: context.textTheme.bodyMedium?.copyWith(
                      color: AppColors.primaryColor.withValues(alpha: opacityMedium),
                      letterSpacing: 0.2,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
