import 'package:flutter/material.dart';

/// MINT design tokens — single source of truth.
/// Palette is fixed by the brand brief; accent is user-changeable at runtime.
class MintColors {
  static const background = Color(0xFF101413);
  static const surface = Color(0xFF191F1D);
  static const surface2 = Color(0xFF222A27);
  static const mint = Color(0xFF55DDC0);
  static const textPrimary = Color(0xFFF2F5F3);
  static const textSecondary = Color(0xFF929D98);
  static const border = Color(0xFF303A35);
  static const danger = Color(0xFFFF6B6B);
  static const privateBg = Color(0xFF17131F);
  static const privateAccent = Color(0xFFB7A6E8);
}

class MintRadii {
  static const sm = 10.0;
  static const md = 14.0;
  static const lg = 20.0;
  static const xl = 28.0;
}

ThemeData buildMintTheme(Color accent) {
  final scheme = ColorScheme.dark(
    primary: accent,
    onPrimary: const Color(0xFF06231C),
    surface: MintColors.surface,
    onSurface: MintColors.textPrimary,
    secondary: accent,
    error: MintColors.danger,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: MintColors.background,
    fontFamily: 'Roboto',
    splashFactory: InkRipple.splashFactory,
    visualDensity: VisualDensity.compact,
    listTileTheme: const ListTileThemeData(
      iconColor: MintColors.textSecondary,
      contentPadding: EdgeInsets.symmetric(horizontal: 18),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.transparent,
      modalBackgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: MintColors.background,
      foregroundColor: MintColors.textPrimary,
      elevation: 0,
      centerTitle: false,
    ),
    cardTheme: CardTheme(
      color: MintColors.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(MintRadii.md),
        side: const BorderSide(color: MintColors.border, width: 0.6),
      ),
    ),
    dividerTheme: const DividerThemeData(color: MintColors.border, thickness: 0.6),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? const Color(0xFF06231C) : MintColors.textSecondary),
      trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? accent : MintColors.surface2),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: MintColors.surface2,
      contentTextStyle: const TextStyle(color: MintColors.textPrimary),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(MintRadii.md)),
      behavior: SnackBarBehavior.floating,
    ),
    textTheme: const TextTheme(
      headlineSmall: TextStyle(color: MintColors.textPrimary, fontWeight: FontWeight.w700, letterSpacing: -0.3),
      titleLarge: TextStyle(color: MintColors.textPrimary, fontWeight: FontWeight.w700, letterSpacing: -0.2),
      titleMedium: TextStyle(color: MintColors.textPrimary, fontWeight: FontWeight.w600),
      bodyLarge: TextStyle(color: MintColors.textPrimary),
      bodyMedium: TextStyle(color: MintColors.textPrimary),
      bodySmall: TextStyle(color: MintColors.textSecondary),
      labelMedium: TextStyle(color: MintColors.textSecondary),
    ),
  );
}

/// Spring curve used across the app instead of flat slides.
class MintMotion {
  static const spring = Cubic(0.22, 1.2, 0.36, 1.0);
  static const standard = Curves.easeOutCubic;
  static const fast = Duration(milliseconds: 160);
  static const quick = Duration(milliseconds: 120);
  static const medium = Duration(milliseconds: 280);
  static const slow = Duration(milliseconds: 420);
}
