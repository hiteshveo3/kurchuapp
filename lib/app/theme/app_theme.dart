import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_spacing.dart';
import 'app_typography.dart';

abstract final class AppTheme {
  static ThemeData light({
    Color primary = AppColors.primaryBlue,
    Color secondary = AppColors.infoPurple,
  }) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: primary,
      primary: primary,
      secondary: secondary,
      surface: AppColors.white,
      error: AppColors.errorRed,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.lightGray,
      fontFamily: AppTypography.fontFamily,
      textTheme: const TextTheme(
        displayLarge: AppTypography.display,
        headlineMedium: AppTypography.title,
        titleMedium: AppTypography.subtitle,
        bodyMedium: AppTypography.body,
        bodySmall: AppTypography.caption,
        labelSmall: AppTypography.micro,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.white,
        surfaceTintColor: AppColors.white,
        foregroundColor: AppColors.darkNavy,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: AppTypography.subtitle,
        toolbarHeight: AppSpacing.appBarHeight,
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.borderGray,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.lightGray,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 14,
        ),
        hintStyle: AppTypography.body.copyWith(color: AppColors.mediumGray),
        border: _inputBorder(AppColors.borderGray, 1),
        enabledBorder: _inputBorder(AppColors.borderGray, 1),
        focusedBorder: _inputBorder(primary, 1.5),
        errorBorder: _inputBorder(AppColors.errorRed, 1.5),
        focusedErrorBorder: _inputBorder(AppColors.errorRed, 1.5),
      ),
      splashColor: primary.withValues(alpha: 0.08),
      highlightColor: primary.withValues(alpha: 0.04),
    );
  }

  static ThemeData dark({
    Color primary = AppColors.primaryBlue,
    Color secondary = AppColors.successGreen,
  }) {
    const surface = Color(0xFF0F172A);
    const panel = Color(0xFF111827);
    const text = Color(0xFFE5E7EB);
    const muted = Color(0xFF94A3B8);
    const border = Color(0xFF334155);
    final colorScheme = ColorScheme.fromSeed(
      brightness: Brightness.dark,
      seedColor: primary,
      primary: primary,
      secondary: secondary,
      surface: surface,
      error: AppColors.errorRed,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: surface,
      fontFamily: AppTypography.fontFamily,
      textTheme: const TextTheme(
        displayLarge: AppTypography.display,
        headlineMedium: AppTypography.title,
        titleMedium: AppTypography.subtitle,
        bodyMedium: AppTypography.body,
        bodySmall: AppTypography.caption,
        labelSmall: AppTypography.micro,
      ).apply(bodyColor: text, displayColor: text),
      appBarTheme: const AppBarTheme(
        backgroundColor: panel,
        surfaceTintColor: panel,
        foregroundColor: text,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: AppTypography.subtitle,
        toolbarHeight: AppSpacing.appBarHeight,
      ),
      dividerTheme: const DividerThemeData(
        color: border,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: panel,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 14,
        ),
        hintStyle: AppTypography.body.copyWith(color: muted),
        border: _inputBorder(border, 1),
        enabledBorder: _inputBorder(border, 1),
        focusedBorder: _inputBorder(primary, 1.5),
        errorBorder: _inputBorder(AppColors.errorRed, 1.5),
        focusedErrorBorder: _inputBorder(AppColors.errorRed, 1.5),
      ),
      splashColor: primary.withValues(alpha: 0.12),
      highlightColor: primary.withValues(alpha: 0.06),
    );
  }

  static OutlineInputBorder _inputBorder(Color color, double width) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppSpacing.controlRadius),
      borderSide: BorderSide(color: color, width: width),
    );
  }
}
