import 'package:flutter/material.dart';

/// Tokens de cores baseados no Leilão Design System (Sobriedade Institucional + Modo Claro/Escuro)
class AppColors {
  // === Dark Mode ===
  static const Color canvas = Color(0xFF090D16);
  static const Color surface = Color(0xFF0F172A);
  static const Color surfaceElevated = Color(0xFF162032);
  static const Color border = Color(0xFF1E293B);
  static const Color borderSubtle = Color(0xFF334155);
  static const Color textMain = Color(0xFFF8FAFC);
  static const Color textMuted = Color(0xFF94A3B8);
  static const Color textDim = Color(0xFF64748B);

  // === Light Mode ===
  static const Color lightCanvas = Color(0xFFF8FAFC);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceElevated = Color(0xFFF1F5F9);
  static const Color lightBorder = Color(0xFFE2E8F0);
  static const Color lightBorderSubtle = Color(0xFFCBD5E1);
  static const Color lightTextMain = Color(0xFF0F172A);
  static const Color lightTextMuted = Color(0xFF475569);
  static const Color lightTextDim = Color(0xFF64748B);

  // === Acentos Funcionais (Zero Roxo / Zero AI Slop) ===
  static const Color brand = Color(0xFF0284C7);       // Sky 600
  static const Color brandLight = Color(0xFF38BDF8);  // Sky 400
  static const Color success = Color(0xFF059669);     // Emerald 600
  static const Color successLight = Color(0xFF34D399);// Emerald 400
  static const Color successBg = Color(0xFF064E3B);
  static const Color discount = Color(0xFFE11D48);    // Rose 600
  static const Color discountLight = Color(0xFFFB7185);// Rose 400
  static const Color discountBg = Color(0xFF4C0519);
  static const Color warning = Color(0xFFD97706);     // Amber 600
  static const Color warningLight = Color(0xFFFBBF24); // Amber 400
  static const Color warningBg = Color(0xFF451A03);

  // === Helpers dinâmicos por Brightness ===
  static bool isDark(BuildContext context) => Theme.of(context).brightness == Brightness.dark;
  static Color canvasOf(BuildContext context) => isDark(context) ? canvas : lightCanvas;
  static Color surfaceOf(BuildContext context) => isDark(context) ? surface : lightSurface;
  static Color elevatedOf(BuildContext context) => isDark(context) ? surfaceElevated : lightSurfaceElevated;
  static Color borderOf(BuildContext context) => isDark(context) ? border : lightBorder;
  static Color borderSubtleOf(BuildContext context) => isDark(context) ? borderSubtle : lightBorderSubtle;
  static Color textMainOf(BuildContext context) => isDark(context) ? textMain : lightTextMain;
  static Color textMutedOf(BuildContext context) => isDark(context) ? textMuted : lightTextMuted;
  static Color textDimOf(BuildContext context) => isDark(context) ? textDim : lightTextDim;
}
