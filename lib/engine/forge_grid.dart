import 'dart:math' as math;

import 'package:flutter/painting.dart';

import 'forge_palettes.dart';
import 'forge_physics.dart';

/// Output aspect format supported by Motion Forge.
enum ForgeFormat {
  vertical(
    id: 'vertical',
    baseSize: Size(1080, 1920),
    draftSize: Size(720, 1280),
    columns: 6,
    rows: 12,
  ),
  horizontal(
    id: 'horizontal',
    baseSize: Size(1920, 1080),
    draftSize: Size(1280, 720),
    columns: 12,
    rows: 6,
  ),
  square(
    id: 'square',
    baseSize: Size(1080, 1080),
    draftSize: Size(720, 720),
    columns: 8,
    rows: 8,
  );

  const ForgeFormat({
    required this.id,
    required this.baseSize,
    required this.draftSize,
    required this.columns,
    required this.rows,
  });

  final String id;
  final Size baseSize;
  final Size draftSize;
  final int columns;
  final int rows;

  /// Resolves a [ForgeFormat] from a serialized string, defaulting to [vertical].
  static ForgeFormat fromString(String? value) {
    switch (value?.trim()) {
      case 'horizontal':
        return ForgeFormat.horizontal;
      case 'square':
        return ForgeFormat.square;
      case 'vertical':
      default:
        return ForgeFormat.vertical;
    }
  }
}

/// Architectural layout grid with proportional Reels-safe margins.
class ForgeGrid {
  const ForgeGrid._({
    required this.size,
    required this.format,
    required this.scale,
    required this.safeRect,
    required this.columns,
    required this.rows,
    required this.gutter,
  });

  final Size size;
  final ForgeFormat format;
  final double scale;
  final Rect safeRect;
  final int columns;
  final int rows;
  final double gutter;

  /// Builds a [ForgeGrid] scaled proportionally to [size] for [format].
  ///
  /// For [ForgeFormat.vertical] on base `1080x1920`, uses safe margins
  /// top=180, bottom=320, left=72, right=72.
  factory ForgeGrid.fromSize(Size size, ForgeFormat format) {
    final scaleX = size.width / format.baseSize.width;
    final scaleY = size.height / format.baseSize.height;
    final scale = math.min(scaleX, scaleY);

    final double topInset;
    final double bottomInset;
    final double leftInset;
    final double rightInset;

    switch (format) {
      case ForgeFormat.vertical:
        topInset = 180.0 * scale;
        bottomInset = 320.0 * scale;
        leftInset = 72.0 * scale;
        rightInset = 72.0 * scale;
      case ForgeFormat.horizontal:
        topInset = 72.0 * scale;
        bottomInset = 88.0 * scale;
        leftInset = 96.0 * scale;
        rightInset = 96.0 * scale;
      case ForgeFormat.square:
        topInset = 88.0 * scale;
        bottomInset = 112.0 * scale;
        leftInset = 72.0 * scale;
        rightInset = 72.0 * scale;
    }

    final safeRect = Rect.fromLTRB(
      leftInset,
      topInset,
      math.max(leftInset + 1, size.width - rightInset),
      math.max(topInset + 1, size.height - bottomInset),
    );

    return ForgeGrid._(
      size: size,
      format: format,
      scale: scale,
      safeRect: safeRect,
      columns: format.columns,
      rows: format.rows,
      gutter: 20.0 * scale,
    );
  }

  double get singleColWidth =>
      (safeRect.width - gutter * (columns - 1)) / columns;

  double get rowHeight => safeRect.height / rows;

  bool get isVertical => format == ForgeFormat.vertical;
  bool get isSquare => format == ForgeFormat.square;
  bool get isHorizontal => format == ForgeFormat.horizontal;

  /// Proportional vertical Y coordinate inside [safeRect] for [fraction] (`0..1`).
  double yFrac(double fraction) =>
      safeRect.top + safeRect.height * fraction.clamp(0.0, 1.0);

  /// Proportional height relative to [safeRect.height] for [fraction] (`0..1`).
  double hFrac(double fraction) =>
      safeRect.height * fraction.clamp(0.0, 1.0);

  /// Format-aware typography scale factor to keep headlines balanced across ratios.
  double get typeScale =>
      scale * (isVertical ? 1.0 : (isSquare ? 0.82 : 0.84));

  /// Clamps [rect] so it stays completely inside [safeRect] bounds.
  Rect clampRectToSafe(Rect rect) {
    final left = rect.left.clamp(safeRect.left, safeRect.right);
    final top = rect.top.clamp(safeRect.top, safeRect.bottom);
    final right = rect.right.clamp(left, safeRect.right);
    final bottom = rect.bottom.clamp(top, safeRect.bottom);
    return Rect.fromLTRB(left, top, right, bottom);
  }

  /// Left X coordinate for 0-based column [col].
  double colX(int col) => safeRect.left + col * (singleColWidth + gutter);

  /// Width spanning [span] columns including interior gutters.
  double colW(int span) {
    if (span <= 0) return 0.0;
    return span * singleColWidth + (span - 1) * gutter;
  }

  /// Top Y coordinate for fractional [row] within [safeRect].
  double rowY(double row) => safeRect.top + row * rowHeight;

  /// Draws subtle architectural grid rules and safe-area corner markers.
  void drawOverlay(
    Canvas canvas,
    ForgePalette palette, {
    double opacity = 1.0,
    bool showSafeBounds = true,
  }) {
    final linePaint = Paint()
      ..color = palette.grid.withValues(alpha: palette.grid.a * opacity)
      ..strokeWidth = math.max(1.0, 1.0 * scale)
      ..style = PaintingStyle.stroke;

    for (var c = 0; c <= columns; c++) {
      final x = c < columns ? colX(c) : safeRect.right;
      canvas.drawLine(
        Offset(x, safeRect.top),
        Offset(x, safeRect.bottom),
        linePaint,
      );
      if (c < columns) {
        final colRight = x + singleColWidth;
        canvas.drawLine(
          Offset(colRight, safeRect.top),
          Offset(colRight, safeRect.bottom),
          linePaint,
        );
      }
    }

    for (var r = 0; r <= rows; r++) {
      final y = rowY(r.toDouble());
      canvas.drawLine(
        Offset(safeRect.left, y),
        Offset(safeRect.right, y),
        linePaint,
      );
    }

    if (showSafeBounds) {
      drawCrosshairCorners(
        canvas,
        safeRect,
        16.0 * scale,
        palette.muted.withValues(alpha: 0.45 * opacity),
        math.max(1.0, 1.5 * scale),
      );
    }
  }

  /// Draws 4 technical L-bracket crosshair corners framing [rect].
  void drawCrosshairCorners(
    Canvas canvas,
    Rect rect,
    double size,
    Color color,
    double strokeWidth,
  ) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.square;

    final s = math.min(size, math.min(rect.width, rect.height) * 0.45);
    // Top-left
    canvas.drawLine(rect.topLeft, rect.topLeft + Offset(s, 0), paint);
    canvas.drawLine(rect.topLeft, rect.topLeft + Offset(0, s), paint);
    // Top-right
    canvas.drawLine(rect.topRight, rect.topRight + Offset(-s, 0), paint);
    canvas.drawLine(rect.topRight, rect.topRight + Offset(0, s), paint);
    // Bottom-left
    canvas.drawLine(rect.bottomLeft, rect.bottomLeft + Offset(s, 0), paint);
    canvas.drawLine(rect.bottomLeft, rect.bottomLeft + Offset(0, -s), paint);
    // Bottom-right
    canvas.drawLine(rect.bottomRight, rect.bottomRight + Offset(-s, 0), paint);
    canvas.drawLine(rect.bottomRight, rect.bottomRight + Offset(0, -s), paint);
  }

  /// Draws a monospace technical tag such as `[ 01 / PERFORMANCE ]` at [pos].
  void drawMonoTag(
    Canvas canvas,
    String label,
    Offset pos,
    ForgePalette palette,
    double progress,
    double scale,
  ) {
    final p = clamp01(progress);
    if (p <= 0.001) return;

    final painter = TextPainter(
      text: TextSpan(
        text: label,
        style: palette.monoStyle(
          fontSize: 22.0 * scale,
          fontWeight: FontWeight.w600,
          color: palette.accent,
          letterSpacing: 1.4 * scale,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();

    final padX = 16.0 * scale;
    final padY = 8.0 * scale;
    final box = Rect.fromLTWH(
      pos.dx,
      pos.dy,
      painter.width + padX * 2,
      painter.height + padY * 2,
    );

    final wipe = dampedSettle(p, duration: 0.6, overshoot: 0.04).clamp(0.0, 1.0);
    canvas.save();
    canvas.clipRect(
      Rect.fromLTWH(
        box.left - 2,
        box.top - 2,
        (box.width + 4) * wipe,
        box.height + 4,
      ),
    );

    canvas.drawRect(
      box,
      Paint()..color = palette.accentSoft,
    );
    canvas.drawRect(
      box,
      Paint()
        ..color = palette.accent.withValues(alpha: 0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.0, 1.5 * scale),
    );

    painter.paint(canvas, Offset(box.left + padX, box.top + padY));
    canvas.restore();
  }
}
