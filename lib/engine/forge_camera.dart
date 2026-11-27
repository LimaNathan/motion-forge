import 'dart:math' as math;

import 'package:flutter/painting.dart';

import 'forge_palettes.dart';
import 'forge_physics.dart';

/// Camera framing specification for [applyForgeCamera].
class ForgeCameraSpec {
  const ForgeCameraSpec({
    this.type = 'none',
    this.strength = 1.0,
    this.focusRect,
    this.panOffset = Offset.zero,
    this.splitRatio = 0.5,
    this.seed = 7,
    this.progress = 1.0,
  });

  final String type;
  final double strength;
  final Rect? focusRect;
  final Offset panOffset;
  final double splitRatio;
  final int seed;
  final double progress;
}

/// Applies subtle, near-static architectural camera motion onto [canvas].
///
/// Callers should wrap the scene draw block in `canvas.save()` / `canvas.restore()`.
void applyForgeCamera(
  Canvas canvas,
  Size size,
  double t,
  ForgeCameraSpec spec,
) {
  final type = spec.type.trim();
  if (type.isEmpty || type == 'none') return;

  final p = clamp01(spec.progress);
  final center = spec.focusRect?.center ?? size.center(Offset.zero);

  switch (type) {
    case 'snap-zoom':
      // Crisp 4–6% spring zoom pulse or hold toward focus center.
      final settle = dampedSettle(p, duration: 0.45, overshoot: 0.05);
      final zoom = 1.0 + 0.055 * spec.strength * settle;
      canvas.translate(center.dx, center.dy);
      canvas.scale(zoom, zoom);
      canvas.translate(-center.dx, -center.dy);
    case 'handheld-noise':
      // Ultra-subtle deterministic micro-drift keeping camera nearly locked.
      final freq = t * 2.2;
      final dx = math.sin(freq * 1.7 + spec.seed) * 2.2 * spec.strength;
      final dy = math.cos(freq * 1.3 + spec.seed * 0.5) * 1.8 * spec.strength;
      canvas.translate(dx, dy);
    case 'pan-lock':
      final settle = dampedSettle(p, duration: 0.55, overshoot: 0.04);
      final targetOffset = spec.focusRect != null
          ? (size.center(Offset.zero) - spec.focusRect!.center) * 0.14
          : spec.panOffset;
      final zoom = 1.0 + 0.04 * spec.strength * settle;
      canvas.translate(size.width * 0.5, size.height * 0.5);
      canvas.scale(zoom, zoom);
      canvas.translate(
        -size.width * 0.5 + targetOffset.dx * settle * spec.strength,
        -size.height * 0.5 + targetOffset.dy * settle * spec.strength,
      );
    case 'focus-pull':
      final settle = easeOutCubic(p);
      final zoom = 1.0 + 0.025 * spec.strength * settle;
      canvas.translate(center.dx, center.dy);
      canvas.scale(zoom, zoom);
      canvas.translate(-center.dx, -center.dy);
    case 'split-view':
    default:
      break;
  }
}

/// Dims everything outside [focusRect] and frames it with a crisp technical hairline.
void drawFocusPull(
  Canvas canvas,
  Size size,
  Rect focusRect,
  double strength,
  Color bg, {
  Color? borderColor,
}) {
  final s = clamp01(strength);
  if (s <= 0.01) return;

  final path = Path.combine(
    PathOperation.difference,
    Path()..addRect(Offset.zero & size),
    Path()..addRect(focusRect),
  );
  canvas.drawPath(
    path,
    Paint()..color = bg.withValues(alpha: 0.68 * s),
  );
  if (borderColor != null) {
    canvas.drawRect(
      focusRect,
      Paint()
        ..color = borderColor.withValues(alpha: 0.85 * s)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
  }
}

/// Draws a crisp vertical split-screen divider at [splitRatio] with optional column labels.
void drawSplitDivider(
  Canvas canvas,
  Size size,
  double splitRatio,
  ForgePalette palette,
  double progress,
  double scale, {
  String? leftLabel,
  String? rightLabel,
  double topY = 0.0,
  double? bottomY,
}) {
  final p = easeOutCubic(clamp01(progress));
  if (p <= 0.01) return;

  final x = size.width * splitRatio.clamp(0.15, 0.85);
  final endY = bottomY ?? size.height;
  final currentY = lerpNum(topY, endY, p);

  canvas.drawLine(
    Offset(x, topY),
    Offset(x, currentY),
    Paint()
      ..color = palette.accent.withValues(alpha: 0.75)
      ..strokeWidth = math.max(1.5, 2.0 * scale),
  );

  // Center calibration tick.
  final midY = (topY + endY) * 0.5;
  if (currentY >= midY) {
    canvas.drawLine(
      Offset(x - 10 * scale, midY),
      Offset(x + 10 * scale, midY),
      Paint()
        ..color = palette.accent
        ..strokeWidth = math.max(1.5, 2.0 * scale),
    );
  }

  void drawHeader(String? text, double alignX, bool isLeft) {
    if (text == null || text.isEmpty) return;
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: palette.monoStyle(
          fontSize: 20.0 * scale,
          fontWeight: FontWeight.w700,
          color: palette.accent,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final tx = isLeft ? alignX - tp.width - 16 * scale : alignX + 16 * scale;
    tp.paint(canvas, Offset(tx, topY + 6 * scale));
  }

  drawHeader(leftLabel, x, true);
  drawHeader(rightLabel, x, false);
}
