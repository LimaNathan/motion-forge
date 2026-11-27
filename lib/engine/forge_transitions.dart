import 'dart:math' as math;

import 'package:flutter/painting.dart';

import 'forge_palettes.dart';
import 'forge_physics.dart';

/// Paints a deterministic technical transition overlay driven by [progress] (`0..1`).
///
/// Supported [type] values:
/// `scan-wipe`, `block-glitch`, `iris-square`, `shutter`,
/// `terminal-clear`, `tab-switch`, `split-slide`.
void drawForgeTransition(
  Canvas canvas,
  Size size,
  double progress,
  String type,
  ForgePalette palette, {
  String? tabLabel,
  double scale = 1.0,
}) {
  final p = clamp01(progress);
  if (p <= 0.001 || p >= 0.999) return;

  switch (type.trim()) {
    case 'scan-wipe':
      _drawScanWipe(canvas, size, p, palette, scale);
    case 'block-glitch':
      _drawBlockGlitch(canvas, size, p, palette, scale);
    case 'iris-square':
      _drawIrisSquare(canvas, size, p, palette, scale);
    case 'shutter':
      _drawShutter(canvas, size, p, palette);
    case 'terminal-clear':
      _drawTerminalClear(canvas, size, p, palette, scale);
    case 'tab-switch':
      _drawTabSwitch(canvas, size, p, palette, tabLabel ?? 'TAB', scale);
    case 'split-slide':
      _drawSplitSlide(canvas, size, p, palette, scale);
    default:
      _drawScanWipe(canvas, size, p, palette, scale);
  }
}

void _drawScanWipe(
  Canvas canvas,
  Size size,
  double p,
  ForgePalette palette,
  double scale,
) {
  final eased = easeInOutQuart(p);
  final barY = size.height * eased;
  final bandHeight = math.max(4.0, 6.0 * scale);

  // Subtle trailing tint behind the scan beam.
  final coverOpacity = math.sin(p * math.pi) * 0.85;
  canvas.drawRect(
    Rect.fromLTWH(0, math.max(0, barY - size.height * 0.28), size.width, size.height * 0.28),
    Paint()..color = palette.bg.withValues(alpha: coverOpacity),
  );
  canvas.drawRect(
    Rect.fromLTWH(0, barY - bandHeight * 0.5, size.width, bandHeight),
    Paint()..color = palette.accent,
  );
}

void _drawBlockGlitch(
  Canvas canvas,
  Size size,
  double p,
  ForgePalette palette,
  double scale,
) {
  final step = (p * 18).floor();
  final prng = ForgePrng(0x474C5443 ^ step * 3571);
  final intensity = math.sin(p * math.pi);

  if (intensity > 0.65) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = palette.bg.withValues(alpha: (intensity - 0.55) * 1.9),
    );
  }

  final blockCount = (10 + 18 * intensity).round();
  for (var i = 0; i < blockCount; i++) {
    final w = prng.nextRange(size.width * 0.14, size.width * 0.72);
    final h = prng.nextRange(10.0 * scale, 42.0 * scale);
    final x = prng.nextRange(0, size.width - w * 0.5);
    final y = prng.nextRange(0, size.height - h);
    final useAccent = prng.nextBool(0.28);
    final color = (useAccent
            ? palette.accent
            : prng.nextBool(0.5)
                ? palette.surface
                : palette.fg)
        .withValues(alpha: (useAccent ? 0.55 : 0.35) * intensity);
    canvas.drawRect(Rect.fromLTWH(x, y, w, h), Paint()..color = color);
  }
}

void _drawIrisSquare(
  Canvas canvas,
  Size size,
  double p,
  ForgePalette palette,
  double scale,
) {
  // Closes to center at p=0.5 then opens cleanly.
  final closeAmount = p < 0.5 ? easeOutCubic(p * 2.0) : easeOutCubic((1.0 - p) * 2.0);
  final holeSize = math.max(0.0, 1.0 - closeAmount);
  final maxDim = math.max(size.width, size.height);
  final apertureSize = maxDim * holeSize;
  final hole = Rect.fromCenter(
    center: size.center(Offset.zero),
    width: apertureSize,
    height: apertureSize,
  );

  final path = Path.combine(
    PathOperation.difference,
    Path()..addRect(Offset.zero & size),
    Path()..addRect(hole),
  );
  canvas.drawPath(path, Paint()..color = palette.bg);
  canvas.drawRect(
    hole,
    Paint()
      ..color = palette.accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(2.0, 3.0 * scale),
  );
}

void _drawShutter(
  Canvas canvas,
  Size size,
  double p,
  ForgePalette palette,
) {
  const slatCount = 6;
  final slatHeight = size.height / slatCount;
  // Closes over 0..0.5, opens over 0.5..1.0.
  final coverage = p < 0.5 ? easeOutCubic(p * 2.0) : 1.0 - easeOutCubic((p - 0.5) * 2.0);

  for (var i = 0; i < slatCount; i++) {
    final top = i * slatHeight;
    final h = slatHeight * coverage;
    final rect = Rect.fromLTWH(0, top, size.width, h);
    canvas.drawRect(rect, Paint()..color = palette.bg);
    canvas.drawLine(
      Offset(0, top + h),
      Offset(size.width, top + h),
      Paint()
        ..color = palette.accent.withValues(alpha: 0.7)
        ..strokeWidth = 2.0,
    );
  }
}

void _drawTerminalClear(
  Canvas canvas,
  Size size,
  double p,
  ForgePalette palette,
  double scale,
) {
  final wipe = easeInOutQuart(p);
  final clearY = size.height * (1.0 - wipe);
  final coverHeight = size.height * math.sin(p * math.pi) * 0.45;
  canvas.drawRect(
    Rect.fromLTWH(0, clearY, size.width, coverHeight),
    Paint()..color = palette.bg.withValues(alpha: 0.94),
  );
  canvas.drawRect(
    Rect.fromLTWH(0, clearY - 2.0 * scale, size.width, 4.0 * scale),
    Paint()..color = palette.accent,
  );

  final labelPainter = TextPainter(
    text: TextSpan(
      text: '> clear',
      style: palette.monoStyle(
        fontSize: 22.0 * scale,
        fontWeight: FontWeight.w700,
        color: palette.accent,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  final leftMargin = size.width > size.height ? 96.0 * scale : 72.0 * scale;
  final topMargin = math.max(24.0 * scale, size.height * 0.04);
  final bottomMargin = size.height - labelPainter.height - 16.0 * scale;
  final labelY = (clearY - labelPainter.height - 10.0 * scale)
      .clamp(topMargin, math.max(topMargin, bottomMargin))
      .toDouble();
  labelPainter.paint(
    canvas,
    Offset(leftMargin, labelY),
  );
}

void _drawTabSwitch(
  Canvas canvas,
  Size size,
  double p,
  ForgePalette palette,
  String tabLabel,
  double scale,
) {
  final slide = easeInOutQuart(p);
  final panelWidth = size.width;
  final x = lerpNum(-panelWidth, panelWidth, slide);
  final panelRect = Rect.fromLTWH(x, 0, panelWidth, size.height);

  canvas.drawRect(panelRect, Paint()..color = palette.surface);
  canvas.drawRect(
    Rect.fromLTWH(panelRect.left, 0, 5.0 * scale, size.height),
    Paint()..color = palette.accent,
  );
  canvas.drawRect(
    Rect.fromLTWH(panelRect.right - 5.0 * scale, 0, 5.0 * scale, size.height),
    Paint()..color = palette.accent,
  );

  final tp = TextPainter(
    text: TextSpan(
      text: '[ $tabLabel ]',
      style: palette.monoStyle(
        fontSize: 28.0 * scale,
        fontWeight: FontWeight.w700,
        color: palette.accent,
        letterSpacing: 2.0 * scale,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  tp.paint(
    canvas,
    Offset(
      panelRect.center.dx - tp.width * 0.5,
      panelRect.center.dy - tp.height * 0.5,
    ),
  );
}

void _drawSplitSlide(
  Canvas canvas,
  Size size,
  double p,
  ForgePalette palette,
  double scale,
) {
  final open = easeOutCubic(p);
  final halfW = size.width * 0.5;
  final offset = halfW * open;

  final leftPanel = Rect.fromLTWH(-offset, 0, halfW, size.height);
  final rightPanel = Rect.fromLTWH(halfW + offset, 0, halfW, size.height);

  canvas.drawRect(leftPanel, Paint()..color = palette.bg);
  canvas.drawRect(rightPanel, Paint()..color = palette.bg);
  canvas.drawLine(
    Offset(leftPanel.right, 0),
    Offset(leftPanel.right, size.height),
    Paint()
      ..color = palette.accent
      ..strokeWidth = 3.0 * scale,
  );
  canvas.drawLine(
    Offset(rightPanel.left, 0),
    Offset(rightPanel.left, size.height),
    Paint()
      ..color = palette.accent
      ..strokeWidth = 3.0 * scale,
  );
}
