import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../constants/app_sizes.dart';

class AppTheme {
  AppTheme._();

  static ThemeData lightTheme = ThemeData(
    useMaterial3: true,
    fontFamily: 'ProximaSoft',
    brightness: Brightness.light,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.primaryBlue,
      brightness: Brightness.light,
      primary: AppColors.primaryBlue,
      surface: AppColors.lightCard,
    ),
    scaffoldBackgroundColor: AppColors.lightBackground,
    appBarTheme: const AppBarTheme(
      elevation: 0,
      centerTitle: false,
      backgroundColor: Colors.transparent,
      foregroundColor: AppColors.lightTextPrimary,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: TextStyle(
        fontFamily: 'ProximaSoft',
        color: AppColors.lightTextPrimary,
        fontSize: 22,
        fontWeight: FontWeight.w800,
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: AppColors.lightCard,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSizes.radiusLarge),
        side: const BorderSide(
          color: AppColors.lightBorder,
        ),
      ),
    ),
    inputDecorationTheme: _inputTheme(
      fillColor: AppColors.lightSurface,
      borderColor: AppColors.lightInnerBorder,
      hintColor: AppColors.lightTextSecondary,
    ),
    filledButtonTheme: _filledButtonTheme(),
    elevatedButtonTheme: _elevatedButtonTheme(),
    textButtonTheme: _textButtonTheme(),
    snackBarTheme: _snackBarTheme(
      backgroundColor: AppColors.lightTextPrimary,
      textColor: Colors.white,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.lightCard,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSizes.radiusLarge),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.lightCard,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSizes.radiusXLarge),
        ),
      ),
    ),
  );

  static final ThemeData darkTheme = _buildDarkTheme(photo: false);
  static final ThemeData _photoDarkTheme = _buildDarkTheme(photo: true);

  static Widget photoTheme(BuildContext context, Widget child) {
    return AppColors.isDark(context)
        ? Theme(data: _photoDarkTheme, child: child)
        : child;
  }

  static ThemeData _buildDarkTheme({required bool photo}) {
    final background =
        photo ? const Color(0xFF090A0F) : AppColors.darkBackground;
    final card = photo ? const Color(0xFF141722) : AppColors.darkCard;
    final surface = photo ? const Color(0xFF171A26) : AppColors.darkSurface;
    final border = photo ? const Color(0xFF2A2D3B) : AppColors.darkBorder;
    final innerBorder =
        photo ? const Color(0xFF222636) : AppColors.darkInnerBorder;
    final text = photo ? Colors.white : AppColors.darkTextPrimary;
    final secondaryText =
        photo ? const Color(0xFFA3A6B2) : AppColors.darkTextSecondary;

    return ThemeData(
      useMaterial3: true,
      fontFamily: 'ProximaSoft',
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primaryBlue,
        brightness: Brightness.dark,
        primary: AppColors.primaryBlue,
        surface: card,
        surfaceContainer: surface,
        onSurface: text,
        onSurfaceVariant: secondaryText,
        outline: border,
        outlineVariant: innerBorder,
        surfaceDim: photo ? null : background,
        surfaceBright: photo ? null : AppColors.darkSelectedSurface,
        surfaceContainerLowest: photo ? null : background,
        surfaceContainerLow: photo ? null : card,
        surfaceContainerHigh: photo ? null : card,
        surfaceContainerHighest: photo ? null : AppColors.darkSelectedSurface,
        surfaceTint: photo ? null : Colors.transparent,
        onPrimary: photo ? null : background,
      ),
      dividerColor: photo ? null : border,
      popupMenuTheme: photo
          ? null
          : PopupMenuThemeData(
              color: card,
              surfaceTintColor: Colors.transparent,
            ),
      menuTheme: photo
          ? null
          : MenuThemeData(
              style: MenuStyle(
                backgroundColor: WidgetStatePropertyAll(card),
                surfaceTintColor:
                    const WidgetStatePropertyAll(Colors.transparent),
              ),
            ),
      scaffoldBackgroundColor: background,
      appBarTheme: AppBarTheme(
        elevation: 0,
        centerTitle: false,
        backgroundColor: Colors.transparent,
        foregroundColor: text,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
          fontFamily: 'ProximaSoft',
          color: text,
          fontSize: 22,
          fontWeight: FontWeight.w800,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSizes.radiusLarge),
          side: BorderSide(
            color: border,
          ),
        ),
      ),
      inputDecorationTheme: _inputTheme(
        fillColor: surface,
        borderColor: innerBorder,
        hintColor: secondaryText,
      ),
      filledButtonTheme:
          _filledButtonTheme(foreground: photo ? Colors.white : background),
      elevatedButtonTheme:
          _elevatedButtonTheme(foreground: photo ? Colors.white : background),
      textButtonTheme: _textButtonTheme(),
      snackBarTheme: _snackBarTheme(
        backgroundColor: card,
        textColor: Colors.white,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSizes.radiusLarge),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppSizes.radiusXLarge),
          ),
        ),
      ),
    );
  }

  static InputDecorationTheme _inputTheme({
    required Color fillColor,
    required Color borderColor,
    required Color hintColor,
  }) {
    return InputDecorationTheme(
      filled: true,
      fillColor: fillColor,
      hintStyle: TextStyle(
        color: hintColor,
        fontWeight: FontWeight.w500,
      ),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 16,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSizes.radiusMedium),
        borderSide: BorderSide(color: borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSizes.radiusMedium),
        borderSide: BorderSide(color: borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSizes.radiusMedium),
        borderSide: const BorderSide(
          color: AppColors.primaryBlue,
          width: 1.4,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSizes.radiusMedium),
        borderSide: const BorderSide(
          color: AppColors.expense,
          width: 1.2,
        ),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSizes.radiusMedium),
        borderSide: const BorderSide(
          color: AppColors.expense,
          width: 1.4,
        ),
      ),
    );
  }

  static FilledButtonThemeData _filledButtonTheme(
      {Color foreground = Colors.white}) {
    return FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.primaryBlue,
        foregroundColor: foreground,
        minimumSize: const Size.fromHeight(AppSizes.buttonHeight),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSizes.radiusMedium),
        ),
        textStyle: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  static ElevatedButtonThemeData _elevatedButtonTheme(
      {Color foreground = Colors.white}) {
    return ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primaryBlue,
        foregroundColor: foreground,
        elevation: 0,
        minimumSize: const Size.fromHeight(AppSizes.buttonHeight),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSizes.radiusMedium),
        ),
        textStyle: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  static TextButtonThemeData _textButtonTheme() {
    return TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.primaryBlue,
        textStyle: const TextStyle(
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  static SnackBarThemeData _snackBarTheme({
    required Color backgroundColor,
    required Color textColor,
  }) {
    return SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: backgroundColor,
      contentTextStyle: TextStyle(
        color: textColor,
        fontWeight: FontWeight.w600,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSizes.radiusMedium),
      ),
    );
  }
}
