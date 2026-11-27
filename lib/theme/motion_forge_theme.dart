import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:xterm/xterm.dart';

/// Core color palette for Motion Forge.
abstract final class MotionForgeColors {
  static const Color bgBase = Color(0xFF0A0C0B);
  static const Color bgSurface = Color(0xFF101312);
  static const Color bgElevated = Color(0xFF161B19);
  static const Color bgHover = Color(0xFF1E2623);

  static const Color border = Color(0xFF202724);
  static const Color borderStrong = Color(0xFF2E3834);

  static const Color accent = Color(0xFF6E9F87);
  static const Color accentDim = Color(0xFF4F7B66);
  static const Color accentGlow = Color(0x336E9F87);

  static const Color success = Color(0xFF52B788);
  static const Color warning = Color(0xFFD4A359);
  static const Color danger = Color(0xFFD96B6B);

  static const Color textPrimary = Color(0xFFF0F3F1);
  static const Color textSecondary = Color(0xFF9BA8A1);
  static const Color textMuted = Color(0xFF64716A);
}

/// Application and terminal themes for Motion Forge.
abstract final class MotionForgeTheme {
  static ThemeData get darkTheme {
    final base = ThemeData.dark(useMaterial3: true);
    final textTheme = GoogleFonts.spaceGroteskTextTheme(base.textTheme).apply(
      bodyColor: MotionForgeColors.textPrimary,
      displayColor: MotionForgeColors.textPrimary,
    );

    return base.copyWith(
      scaffoldBackgroundColor: MotionForgeColors.bgBase,
      canvasColor: MotionForgeColors.bgSurface,
      dividerColor: MotionForgeColors.border,
      colorScheme: const ColorScheme.dark(
        primary: MotionForgeColors.accent,
        onPrimary: MotionForgeColors.textPrimary,
        secondary: MotionForgeColors.accentDim,
        onSecondary: MotionForgeColors.textPrimary,
        surface: MotionForgeColors.bgSurface,
        onSurface: MotionForgeColors.textPrimary,
        error: MotionForgeColors.danger,
        onError: MotionForgeColors.textPrimary,
        outline: MotionForgeColors.border,
      ),
      textTheme: textTheme,
      appBarTheme: const AppBarTheme(
        backgroundColor: MotionForgeColors.bgSurface,
        foregroundColor: MotionForgeColors.textPrimary,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: MotionForgeColors.bgElevated,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: MotionForgeColors.border),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: MotionForgeColors.bgElevated,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: MotionForgeColors.borderStrong),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: MotionForgeColors.bgSurface,
        hintStyle: const TextStyle(color: MotionForgeColors.textMuted),
        labelStyle: const TextStyle(color: MotionForgeColors.textSecondary),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 10,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: MotionForgeColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: MotionForgeColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: MotionForgeColors.accent),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: MotionForgeColors.border,
        thickness: 1,
        space: 1,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: MotionForgeColors.bgHover,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: MotionForgeColors.borderStrong),
        ),
        textStyle: const TextStyle(
          color: MotionForgeColors.textPrimary,
          fontSize: 12,
        ),
      ),
    );
  }

  static const TerminalTheme terminalTheme = TerminalTheme(
    cursor: MotionForgeColors.accent,
    selection: Color(0x446E9F87),
    foreground: MotionForgeColors.textPrimary,
    background: MotionForgeColors.bgBase,
    black: Color(0xFF242B28),
    red: Color(0xFFE56B6F),
    green: Color(0xFF63C794),
    yellow: Color(0xFFE5B567),
    blue: Color(0xFF6BA4E8),
    magenta: Color(0xFFC08FE6),
    cyan: Color(0xFF56C8DC),
    white: Color(0xFFDCE3DF),
    brightBlack: Color(0xFF75857D),
    brightRed: Color(0xFFF28B92),
    brightGreen: Color(0xFF82E0AF),
    brightYellow: Color(0xFFF5D076),
    brightBlue: Color(0xFF8EC0FA),
    brightMagenta: Color(0xFFD6B2F5),
    brightCyan: Color(0xFF7AE0F2),
    brightWhite: Color(0xFFF4F7F5),
    searchHitBackground: Color(0xFF294236),
    searchHitBackgroundCurrent: MotionForgeColors.accent,
    searchHitForeground: MotionForgeColors.textPrimary,
  );
}
