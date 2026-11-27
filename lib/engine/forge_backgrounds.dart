import 'dart:math' as math;

import 'package:flutter/painting.dart';

import 'forge_grid.dart';
import 'forge_palettes.dart';
import 'forge_physics.dart';

/// Paints the Motion Forge background layer and deterministic technical textures.
///
/// Supported texture flags in [textures]:
/// `dotGrid`, `scanlines`, `filmNoise`, `crtVignette`, `gridPulse`.
void drawForgeBackground(
  Canvas canvas,
  Size size,
  double t,
  ForgePalette palette,
  Map<String, bool> textures, {
  double? scaleOverride,
  ForgeGrid? grid,
}) {
  canvas.drawRect(
    Offset.zero & size,
    Paint()..color = palette.bg,
  );

  final scale = scaleOverride ??
      grid?.scale ??
      math.min(size.width / 1080.0, size.height / 1920.0);
  final dotGrid = textures['dotGrid'] ?? false;
  final gridPulse = textures['gridPulse'] ?? false;
  final scanlines = textures['scanlines'] ?? false;
  final filmNoise = textures['filmNoise'] ?? false;
  final crtVignette = textures['crtVignette'] ?? false;

  if (dotGrid || gridPulse) {
    _drawDotGrid(
      canvas,
      size,
      scale,
      t,
      palette,
      drawBaseDots: dotGrid,
      pulse: gridPulse,
    );
  }

  if (scanlines) {
    _drawScanlines(canvas, size, scale, palette);
  }

  if (filmNoise) {
    _drawFilmNoise(canvas, size, scale, t, palette);
  }

  if (crtVignette) {
    _drawCrtVignette(canvas, size, palette);
  }
}

void _drawDotGrid(
  Canvas canvas,
  Size size,
  double scale,
  double t,
  ForgePalette palette, {
  required bool drawBaseDots,
  required bool pulse,
}) {
  final spacing = math.max(16.0, 44.0 * scale);
  final dotRadius = math.max(1.0, 1.6 * scale);
  final baseColor = palette.grid.withValues(
    alpha: math.max(0.10, palette.grid.a * 1.4),
  );
  final basePaint = Paint()..color = baseColor;
  final pulsePaint = Paint();

  // Horizontal scan wave across Y for subtle architectural pulse.
  final pulseY = ((t * 0.22) % 1.0) * size.height;
  final band = spacing * 3.5;

  for (var y = spacing * 0.5; y < size.height; y += spacing) {
    final dy = (y - pulseY).abs();
    final pulseFactor = pulse && dy < band
        ? math.cos((dy / band) * math.pi * 0.5)
        : 0.0;

    if (pulseFactor > 0.02) {
      pulsePaint.color = palette.accent.withValues(alpha: 0.24 * pulseFactor);
    }

    for (var x = spacing * 0.5; x < size.width; x += spacing) {
      if (drawBaseDots) {
        canvas.drawRect(
          Rect.fromCenter(
            center: Offset(x, y),
            width: dotRadius * 2,
            height: dotRadius * 2,
          ),
          basePaint,
        );
      }
      if (pulseFactor > 0.02) {
        final r = dotRadius * (1.0 + 0.9 * pulseFactor);
        canvas.drawRect(
          Rect.fromCenter(center: Offset(x, y), width: r * 2, height: r * 2),
          pulsePaint,
        );
      }
    }
  }
}

void _drawScanlines(
  Canvas canvas,
  Size size,
  double scale,
  ForgePalette palette,
) {
  final step = math.max(3.0, 5.0 * scale);
  final lineHeight = math.max(1.0, 1.5 * scale);
  final color = (palette.isLight ? palette.fg : const Color(0xFF000000))
      .withValues(alpha: palette.isLight ? 0.05 : 0.14);
  final paint = Paint()..color = color;

  for (var y = 0.0; y < size.height; y += step) {
    canvas.drawRect(Rect.fromLTWH(0, y, size.width, lineHeight), paint);
  }
}

void _drawFilmNoise(
  Canvas canvas,
  Size size,
  double scale,
  double t,
  ForgePalette palette,
) {
  final frameIndex = (t * 30.0).floor();
  final prng = ForgePrng(frameIndex ^ 0x5F3759DF);
  final grainSize = math.max(1.2, 2.0 * scale);
  final lightGrain = palette.fg.withValues(alpha: palette.isLight ? 0.05 : 0.045);
  final darkGrain = (palette.isLight ? palette.fg : const Color(0xFF000000))
      .withValues(alpha: 0.05);
  final lightPaint = Paint()..color = lightGrain;
  final darkPaint = Paint()..color = darkGrain;

  const count = 360;
  for (var i = 0; i < count; i++) {
    final x = prng.nextDouble() * size.width;
    final y = prng.nextDouble() * size.height;
    canvas.drawRect(
      Rect.fromLTWH(x, y, grainSize, grainSize),
      i.isEven ? lightPaint : darkPaint,
    );
  }
}

void _drawCrtVignette(
  Canvas canvas,
  Size size,
  ForgePalette palette,
) {
  final edgeColor = (palette.isLight ? palette.fg : const Color(0xFF000000))
      .withValues(alpha: palette.isLight ? 0.14 : 0.42);
  final rect = Offset.zero & size;
  final paint = Paint()
    ..shader = RadialGradient(
      center: Alignment.center,
      radius: 0.92,
      colors: [
        const Color(0x00000000),
        const Color(0x00000000),
        edgeColor,
      ],
      stops: const [0.0, 0.58, 1.0],
    ).createShader(rect);
  canvas.drawRect(rect, paint);
}
