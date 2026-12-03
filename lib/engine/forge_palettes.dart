import 'package:flutter/painting.dart';

import '../services/skill_config_parser.dart';

/// Parses a `#RRGGBB`, `#AARRGGBB`, or `0xAARRGGBB` hex string into a [Color].
///
/// Returns [fallback] when [hex] cannot be parsed.
Color parseHexColor(String hex, Color fallback) {
  var cleaned = hex.trim();
  if (cleaned.isEmpty) return fallback;
  if (cleaned.startsWith('#')) {
    cleaned = cleaned.substring(1);
  } else if (cleaned.startsWith('0x') || cleaned.startsWith('0X')) {
    cleaned = cleaned.substring(2);
  }
  if (cleaned.length == 6) {
    cleaned = 'FF$cleaned';
  }
  if (cleaned.length != 8) return fallback;
  final value = int.tryParse(cleaned, radix: 16);
  if (value == null) return fallback;
  return Color(value);
}

/// Complete visual palette used by the Motion Forge canvas engine.
class ForgePalette {
  const ForgePalette({
    required this.id,
    required this.label,
    required this.bg,
    required this.fg,
    required this.accent,
    required this.error,
    required this.muted,
    required this.grid,
    this.headingFont = 'Space Grotesk',
    this.monoFont = 'JetBrains Mono',
  });

  final String id;
  final String label;
  final Color bg;
  final Color fg;
  final Color accent;
  final Color error;
  final Color muted;
  final Color grid;
  final String headingFont;
  final String monoFont;

  bool get isLight => bg.computeLuminance() > 0.5;

  /// Elevated panel surface derived cleanly from [bg] and [fg].
  Color get surface =>
      Color.lerp(bg, fg, isLight ? 0.05 : 0.06) ?? bg;

  /// Hairline architectural border color.
  Color get border =>
      Color.lerp(bg, fg, isLight ? 0.18 : 0.16) ?? muted;

  /// Subtle tinted accent fill for active cards and bars.
  Color get accentSoft => accent.withValues(alpha: isLight ? 0.14 : 0.16);

  /// Subtle tinted error fill for diagnostics and diff removals.
  Color get errorSoft => error.withValues(alpha: isLight ? 0.12 : 0.16);

  /// Builds a heading [TextStyle] using [headingFont] with safe local fallbacks.
  TextStyle headingStyle({
    double fontSize = 48,
    FontWeight fontWeight = FontWeight.w700,
    Color? color,
    double height = 1.1,
    double letterSpacing = -0.8,
  }) {
    return TextStyle(
      fontFamily: headingFont,
      fontFamilyFallback: const ['Space Grotesk', 'Sora', 'Segoe UI', 'sans-serif'],
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color ?? fg,
      height: height,
      letterSpacing: letterSpacing,
    );
  }

  /// Builds a monospace [TextStyle] using [monoFont] with safe local fallbacks.
  TextStyle monoStyle({
    double fontSize = 22,
    FontWeight fontWeight = FontWeight.w500,
    Color? color,
    double height = 1.35,
    double letterSpacing = 0.0,
  }) {
    return TextStyle(
      fontFamily: monoFont,
      fontFamilyFallback: const ['JetBrains Mono', 'Fira Code', 'Consolas', 'monospace'],
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color ?? fg,
      height: height,
      letterSpacing: letterSpacing,
    );
  }

  /// Resolves a [ForgePalette] from a [ForgeThemeConfig].
  factory ForgePalette.fromThemeConfig(ForgeThemeConfig config) {
    final base = ForgePalettes.byId(config.palette);
    final bg = parseHexColor(config.background, base.bg);
    final fg = parseHexColor(config.foreground, base.fg);
    final accent = parseHexColor(config.accent, base.accent);
    final error = parseHexColor(config.error, base.error);

    final gridColor = accent != base.accent
        ? accent.withValues(alpha: 0.10)
        : base.grid;
    final mutedColor = (bg != base.bg || fg != base.fg)
        ? (Color.lerp(bg, fg, 0.52) ?? base.muted)
        : base.muted;

    return ForgePalette(
      id: base.id,
      label: base.label,
      bg: bg,
      fg: fg,
      accent: accent,
      error: error,
      muted: mutedColor,
      grid: gridColor,
      headingFont: config.headingFont,
      monoFont: config.monoFont,
    );
  }

  ForgePalette copyWith({
    String? id,
    String? label,
    Color? bg,
    Color? fg,
    Color? accent,
    Color? error,
    Color? muted,
    Color? grid,
    String? headingFont,
    String? monoFont,
  }) {
    return ForgePalette(
      id: id ?? this.id,
      label: label ?? this.label,
      bg: bg ?? this.bg,
      fg: fg ?? this.fg,
      accent: accent ?? this.accent,
      error: error ?? this.error,
      muted: muted ?? this.muted,
      grid: grid ?? this.grid,
      headingFont: headingFont ?? this.headingFont,
      monoFont: monoFont ?? this.monoFont,
    );
  }
}

/// Official Motion Forge color palettes.
abstract final class ForgePalettes {
  static const ForgePalette fosforo = ForgePalette(
    id: 'fosforo',
    label: 'Fósforo',
    bg: Color(0xFF0A0F0A),
    fg: Color(0xFFD8F5D0),
    accent: Color(0xFF39FF88),
    error: Color(0xFFFF4D4D),
    muted: Color(0xFF6A8A68),
    grid: Color(0x1A39FF88),
  );

  static const ForgePalette ambar = ForgePalette(
    id: 'ambar',
    label: 'Âmbar',
    bg: Color(0xFF120D06),
    fg: Color(0xFFF5E6CC),
    accent: Color(0xFFFFB020),
    error: Color(0xFFFF4D4D),
    muted: Color(0xFF9C8260),
    grid: Color(0x1AFFB020),
  );

  static const ForgePalette papelTecnico = ForgePalette(
    id: 'papel-tecnico',
    label: 'Papel técnico',
    bg: Color(0xFFF3F1EA),
    fg: Color(0xFF141414),
    accent: Color(0xFFFF5B1F),
    error: Color(0xFFD92D20),
    muted: Color(0xFF6E6B63),
    grid: Color(0x17141414),
  );

  static const ForgePalette ciano = ForgePalette(
    id: 'ciano',
    label: 'Ciano',
    bg: Color(0xFF06121A),
    fg: Color(0xFFE6F6FF),
    accent: Color(0xFF22D3EE),
    error: Color(0xFFFF4D4D),
    muted: Color(0xFF6B94A8),
    grid: Color(0x1A22D3EE),
  );

  static const ForgePalette acido = ForgePalette(
    id: 'acido',
    label: 'Ácido Brutal',
    bg: Color(0xFF5DFF7A),
    fg: Color(0xFF061409),
    accent: Color(0xFF061409),
    error: Color(0xFFD92D20),
    muted: Color(0xFF21662E),
    grid: Color(0x1A061409),
  );

  static const ForgePalette fogoEditorial = ForgePalette(
    id: 'fogo-editorial',
    label: 'Fogo Editorial',
    bg: Color(0xFF2D0501),
    fg: Color(0xFFFFF6F0),
    accent: Color(0xFFF46B2A),
    error: Color(0xFFFF4D4D),
    muted: Color(0xFFA87B6C),
    grid: Color(0x1AF46B2A),
  );

  static const ForgePalette estudioClaro = ForgePalette(
    id: 'estudio-claro',
    label: 'Estúdio Claro',
    bg: Color(0xFFD8DBE2),
    fg: Color(0xFF111217),
    accent: Color(0xFF6C63FF),
    error: Color(0xFFE53935),
    muted: Color(0xFF5A5E6B),
    grid: Color(0x17111217),
  );

  static const ForgePalette monocromo = ForgePalette(
    id: 'monocromo',
    label: 'Monocromo 1-Bit',
    bg: Color(0xFF050507),
    fg: Color(0xFFFFFFFF),
    accent: Color(0xFF00FF90),
    error: Color(0xFFFF4D4D),
    muted: Color(0xFF88888F),
    grid: Color(0x1A00FF90),
  );

  static const Map<String, ForgePalette> all = {
    'fosforo': fosforo,
    'ambar': ambar,
    'papel-tecnico': papelTecnico,
    'ciano': ciano,
    'acido': acido,
    'fogo-editorial': fogoEditorial,
    'estudio-claro': estudioClaro,
    'monocromo': monocromo,
  };

  /// Returns the palette matching [id], defaulting to [fosforo].
  static ForgePalette byId(String id) {
    return all[id.trim()] ?? fosforo;
  }
}
