import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'colors.dart';

class AppTheme {
  static TextStyle mono({
    double fontSize = 13,
    FontWeight fontWeight = FontWeight.w600,
    Color? color,
    TextDecoration? decoration,
  }) {
    return GoogleFonts.jetBrainsMono(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      decoration: decoration,
      fontFeatures: const [FontFeature.tabularFigures()],
      letterSpacing: -0.3,
    );
  }

  static ThemeData dark() {
    final baseText = GoogleFonts.manropeTextTheme(ThemeData.dark().textTheme).apply(
      bodyColor: AppColors.textMain,
      displayColor: AppColors.textMain,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppColors.canvas,
      primaryColor: AppColors.brand,
      textTheme: baseText,
      colorScheme: const ColorScheme.dark(
        primary: AppColors.brand,
        secondary: AppColors.brandLight,
        surface: AppColors.surface,
        error: AppColors.discount,
      ),
      dividerTheme: const DividerThemeData(color: AppColors.border, thickness: 0.9),
      cardTheme: const CardTheme(color: AppColors.surface, elevation: 0, margin: EdgeInsets.zero),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.canvas,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        iconTheme: const IconThemeData(color: AppColors.textMain),
        titleTextStyle: GoogleFonts.manrope(
          color: AppColors.textMain,
          fontSize: 17,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.surfaceElevated,
        contentTextStyle: GoogleFonts.manrope(color: AppColors.textMain, fontSize: 13),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: AppColors.borderSubtle),
        ),
      ),
    );
  }

  static ThemeData light() {
    final baseText = GoogleFonts.manropeTextTheme(ThemeData.light().textTheme).apply(
      bodyColor: AppColors.lightTextMain,
      displayColor: AppColors.lightTextMain,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: AppColors.lightCanvas,
      primaryColor: AppColors.brand,
      textTheme: baseText,
      colorScheme: const ColorScheme.light(
        primary: AppColors.brand,
        secondary: AppColors.brand,
        surface: AppColors.lightSurface,
        error: AppColors.discount,
      ),
      dividerTheme: const DividerThemeData(color: AppColors.lightBorder, thickness: 0.9),
      cardTheme: const CardTheme(color: AppColors.lightSurface, elevation: 0, margin: EdgeInsets.zero),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.lightSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        iconTheme: const IconThemeData(color: AppColors.lightTextMain),
        titleTextStyle: GoogleFonts.manrope(
          color: AppColors.lightTextMain,
          fontSize: 17,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.lightTextMain,
        contentTextStyle: GoogleFonts.manrope(color: Colors.white, fontSize: 13),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }
}
