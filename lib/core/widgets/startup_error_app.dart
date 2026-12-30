import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:teqbae_task/core/constants/constants.dart';
import 'package:teqbae_task/core/theme/app_theme.dart';

/// Shown instead of the app if its database cannot be opened. Without this,
/// the employee would see only a blank screen.
class StartupErrorApp extends StatelessWidget {
  const StartupErrorApp({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  // The theme's text sizes need ScreenUtil.
  Widget build(BuildContext context) => ScreenUtilInit(
    minTextAdapt: true,
    designSize: const Size(375, 812),
    builder: (_, _) => MaterialApp(
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(paddingXL),
              child: Builder(
                builder: (context) => Column(
                  children: [
                    const Icon(Icons.storage_rounded, size: 64),
                    gapLarge,
                    Text(
                      'The app could not start',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    gap,
                    Text(
                      'It could not open the data saved on this phone. Check '
                      'that the phone has free storage, then try again.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    gapLarge,
                    FilledButton(
                      onPressed: onRetry,
                      child: const Text('Try again'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
