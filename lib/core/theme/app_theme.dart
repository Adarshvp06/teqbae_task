import 'package:flutter/material.dart';
import 'package:teqbae_task/core/constants/constants.dart';
import 'package:teqbae_task/core/constants/app_colors.dart';
import 'package:teqbae_task/core/theme/app_text_theme.dart';
import 'package:teqbae_task/gen/fonts.gen.dart';

class AppTheme {
  AppTheme._();

  static ThemeMode theme = ThemeMode.system;

  static ThemeData get light => _lightTheme;
  static ThemeData get dark => _darkTheme;

  /// One rectangular shape, height and padding for every button.
  static final _buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(defaultBorderRadius),
  );
  static const _buttonSize = Size(64, buttonHeight);

  static final _filledButtonTheme = FilledButtonThemeData(
    style: FilledButton.styleFrom(
      shape: _buttonShape,
      minimumSize: _buttonSize,
      padding: buttonPadding,
    ),
  );
  static final _outlinedButtonTheme = OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      shape: _buttonShape,
      minimumSize: _buttonSize,
      padding: buttonPadding,
    ),
  );
  static final _textButtonTheme = TextButtonThemeData(
    style: TextButton.styleFrom(
      shape: _buttonShape,
      minimumSize: _buttonSize,
      padding: buttonPadding,
    ),
  );
  static final _iconButtonTheme = IconButtonThemeData(
    style: IconButton.styleFrom(shape: _buttonShape),
  );

  static final ThemeData _lightTheme = ThemeData(
    useMaterial3: true,
    fontFamily: FontFamily.inter,
    scaffoldBackgroundColor: AppColors.backgroundLight,

    colorScheme: ColorScheme.light(
      primary: Colors.black,
      onPrimary: AppColors.onPrimaryLight,
      surface: AppColors.surfaceLight,
      onSurface: AppColors.onSurfaceLight,
      secondary: AppColors.textSecondaryLight,
      // Selected chips, such as the leave type.
      secondaryContainer: AppColors.primaryColor,
      onSecondaryContainer: Colors.white,
    ),

    bottomNavigationBarTheme: BottomNavigationBarThemeData(
      backgroundColor: AppColors.backgroundLight,
      selectedItemColor: AppColors.primaryColor,
      unselectedItemColor: const Color(0xff8E8E8E),
      showUnselectedLabels: true,
      selectedLabelStyle: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w500,
      ),
      unselectedLabelStyle: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w500,
      ),
    ),

    textTheme: AppTextTheme.lightTextTheme,

    filledButtonTheme: _filledButtonTheme,
    outlinedButtonTheme: _outlinedButtonTheme,
    textButtonTheme: _textButtonTheme,
    iconButtonTheme: _iconButtonTheme,

    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.inputFillLight,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: paddingLarge,
        vertical: paddingLarge,
      ),
      hintStyle: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        color: AppColors.inputHintLight,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(defaultBorderRadius),
        borderSide: BorderSide(color: AppColors.borderLight),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(defaultBorderRadius),
        borderSide: BorderSide(color: AppColors.borderLight),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(defaultBorderRadius),
        borderSide: const BorderSide(color: Colors.black, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(defaultBorderRadius),
        borderSide: const BorderSide(color: AppColors.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(defaultBorderRadius),
        borderSide: const BorderSide(color: AppColors.error, width: 1.5),
      ),
    ),
  );

  // ==================== DARK THEME ====================
  static final ThemeData _darkTheme = ThemeData(
    useMaterial3: true,
    fontFamily: FontFamily.inter,
    scaffoldBackgroundColor: AppColors.backgroundDark,

    colorScheme: ColorScheme.dark(
      primary: Colors.white,
      onPrimary: AppColors.onPrimaryDark,
      surface: AppColors.surfaceDark,
      onSurface: AppColors.onSurfaceDark,
      secondary: AppColors.textSecondaryDark,
      // Selected chips, such as the leave type.
      secondaryContainer: AppColors.primaryColor,
      onSecondaryContainer: Colors.white,
    ),

    bottomNavigationBarTheme: BottomNavigationBarThemeData(
      backgroundColor: AppColors.backgroundDark,
      selectedItemColor: AppColors.primaryColor,
      unselectedItemColor: const Color(0xff8E8E8E),
      showUnselectedLabels: true,
      selectedLabelStyle: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w500,
      ),
      unselectedLabelStyle: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w500,
      ),
    ),

    textTheme: AppTextTheme.darkTextTheme,

    filledButtonTheme: _filledButtonTheme,
    outlinedButtonTheme: _outlinedButtonTheme,
    textButtonTheme: _textButtonTheme,
    iconButtonTheme: _iconButtonTheme,

    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.inputFillDark,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: paddingLarge,
        vertical: paddingLarge,
      ),
      hintStyle: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        color: AppColors.inputHintDark,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(defaultBorderRadius),
        borderSide: BorderSide(color: AppColors.borderDark),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(defaultBorderRadius),
        borderSide: BorderSide(color: AppColors.borderDark),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(defaultBorderRadius),
        borderSide: const BorderSide(color: Colors.white, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(defaultBorderRadius),
        borderSide: const BorderSide(color: AppColors.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(defaultBorderRadius),
        borderSide: const BorderSide(color: AppColors.error, width: 1.5),
      ),
    ),
  );
}
