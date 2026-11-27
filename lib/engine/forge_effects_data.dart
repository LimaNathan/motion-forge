import 'dart:math' as math;

import 'package:flutter/painting.dart';

import 'forge_palettes.dart';
import 'forge_physics.dart';

/// Data point for [drawBarRace].
class ForgeBarItem {
  const ForgeBarItem({
    required this.label,
    required this.value,
    this.maxValue,
    this.color,
    this.valueText,
  });

  final String label;
  final double value;
  final double? maxValue;
  final Color? color;
  final String? valueText;
}

/// Draws an interpolated numeric odometer readout with subtle vertical slot motion.
Rect drawOdometer(
  Canvas canvas,
  double fromValue,
  double toValue,
  Offset pos,
  TextStyle style,
  double progress, {
  String prefix = '',
  String suffix = '',
  int decimals = 0,
  double maxWidth = double.infinity,
}) {
  final p = clamp01(progress);
  final eased = easeOutCubic(p);
  final current = lerpNum(fromValue, toValue, eased);
  final formatted = decimals <= 0
      ? current.round().toString()
      : current.toStringAsFixed(decimals);
  final text = '$prefix$formatted$suffix';

  final tabularStyle = style.copyWith(
    fontFeatures: const [FontFeature.tabularFigures()],
  );
  final painter = TextPainter(
    text: TextSpan(text: text, style: tabularStyle),
    textDirection: TextDirection.ltr,
  )..layout(maxWidth: maxWidth);

  final bounds = pos & painter.size;
  final rollOffset = (p > 0.0 && p < 0.98)
      ? math.sin(p * math.pi * 6.0) * (1.0 - p) * (style.fontSize ?? 32) * 0.06
      : 0.0;

  canvas.save();
  canvas.clipRect(bounds.inflate(4.0));
  painter.paint(canvas, pos + Offset(0, rollOffset));
  canvas.restore();
  return bounds;
}

/// Draws horizontal technical comparison bars aligned to the grid left edge.
void drawBarRace(
  Canvas canvas,
  Rect bounds,
  List<ForgeBarItem> items,
  ForgePalette palette,
  double progress,
  double scale,
) {
  if (items.isEmpty) return;
  final p = clamp01(progress);
  final maxVal = items.fold<double>(
    1.0,
    (prev, item) => math.max(prev, item.maxValue ?? item.value),
  );

  final rowStep = bounds.height / items.length;
  final barHeight = math.min(24.0 * scale, rowStep * 0.40);
  final labelSize = math.max(12.0, 20.0 * scale);

  for (var i = 0; i < items.length; i++) {
    final item = items[i];
    final itemT = staggerCascade(i, p * 1.15, step: 0.10, duration: 0.55)
        .clamp(0.0, 1.0);
    final y = bounds.top + i * rowStep;

    final labelPainter = TextPainter(
      text: TextSpan(
        text: item.label,
        style: palette.monoStyle(
          fontSize: labelSize,
          fontWeight: FontWeight.w500,
          color: palette.fg,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: bounds.width * 0.72);
    labelPainter.paint(canvas, Offset(bounds.left, y));

    final valueLabel = item.valueText ??
        (item.value == item.value.roundToDouble()
            ? item.value.round().toString()
            : item.value.toStringAsFixed(1));
    final valuePainter = TextPainter(
      text: TextSpan(
        text: valueLabel,
        style: palette.monoStyle(
          fontSize: labelSize,
          fontWeight: FontWeight.w700,
          color: item.color ?? palette.accent,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    valuePainter.paint(
      canvas,
      Offset(bounds.right - valuePainter.width, y),
    );

    final trackTop = y + labelPainter.height + 6.0 * scale;
    final trackRect = Rect.fromLTWH(bounds.left, trackTop, bounds.width, barHeight);
    canvas.drawRect(trackRect, Paint()..color = palette.surface);
    canvas.drawRect(
      trackRect,
      Paint()
        ..color = palette.border
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.0, 1.0 * scale),
    );

    final ratio = clamp01(item.value / maxVal) * itemT;
    if (ratio > 0.002) {
      final fillRect = Rect.fromLTWH(
        trackRect.left,
        trackRect.top,
        trackRect.width * ratio,
        trackRect.height,
      );
      canvas.drawRect(
        fillRect,
        Paint()..color = item.color ?? palette.accent,
      );
    }
  }
}

/// Draws a crisp geometric delta/status badge such as `-95%` or `✓ 12 passed`.
Rect drawDeltaBadge(
  Canvas canvas,
  String label,
  Offset pos,
  ForgePalette palette,
  double progress,
  double scale, {
  bool isPositive = true,
  Color? color,
}) {
  final p = clamp01(progress);
  final activeColor = color ?? (isPositive ? palette.accent : palette.error);

  final painter = TextPainter(
    text: TextSpan(
      text: label,
      style: palette.monoStyle(
        fontSize: 22.0 * scale,
        fontWeight: FontWeight.w700,
        color: activeColor,
        letterSpacing: 0.6 * scale,
      ),
    ),
    textDirection: TextDirection.ltr,
    maxLines: 1,
  )..layout();

  final padX = 16.0 * scale;
  final padY = 9.0 * scale;
  final box = Rect.fromLTWH(
    pos.dx,
    pos.dy,
    painter.width + padX * 2,
    painter.height + padY * 2,
  );
  if (p <= 0.001) return box;

  final s = dampedSettle(p, duration: 0.5, overshoot: 0.09);
  canvas.save();
  canvas.translate(box.left, box.center.dy);
  canvas.scale(s.clamp(0.0, 1.15), s.clamp(0.0, 1.15));
  canvas.translate(-box.left, -box.center.dy);

  canvas.drawRect(
    box,
    Paint()..color = activeColor.withValues(alpha: palette.isLight ? 0.14 : 0.16),
  );
  canvas.drawRect(
    box,
    Paint()
      ..color = activeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.2, 2.0 * scale),
  );
  painter.paint(canvas, Offset(box.left + padX, box.top + padY));
  canvas.restore();
  return box;
}

/// Draws a progressive left-to-right sparkline across [bounds].
void drawSparklineDraw(
  Canvas canvas,
  Rect bounds,
  List<double> values,
  Color color,
  double progress,
  double strokeWidth, {
  Color? fillColor,
}) {
  if (values.length < 2) return;
  final p = easeOutCubic(clamp01(progress));
  if (p <= 0.001) return;

  var minVal = values.first;
  var maxVal = values.first;
  for (final v in values) {
    if (v < minVal) minVal = v;
    if (v > maxVal) maxVal = v;
  }
  final span = math.max(1e-6, maxVal - minVal);

  final points = <Offset>[];
  for (var i = 0; i < values.length; i++) {
    final x = bounds.left + (i / (values.length - 1)) * bounds.width;
    final norm = (values[i] - minVal) / span;
    final y = bounds.bottom - norm * bounds.height;
    points.add(Offset(x, y));
  }

  final linePath = Path()..moveTo(points.first.dx, points.first.dy);
  for (var i = 1; i < points.length; i++) {
    linePath.lineTo(points[i].dx, points[i].dy);
  }

  canvas.save();
  canvas.clipRect(
    Rect.fromLTWH(
      bounds.left - strokeWidth,
      bounds.top - strokeWidth * 2,
      (bounds.width + strokeWidth * 2) * p,
      bounds.height + strokeWidth * 4,
    ),
  );

  if (fillColor != null) {
    final fillPath = Path.from(linePath)
      ..lineTo(points.last.dx, bounds.bottom)
      ..lineTo(points.first.dx, bounds.bottom)
      ..close();
    canvas.drawPath(fillPath, Paint()..color = fillColor);
  }

  canvas.drawPath(
    linePath,
    Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeJoin = StrokeJoin.miter,
  );
  canvas.restore();

  // Active tip indicator at the leading edge.
  final tipIndex = (p * (points.length - 1)).clamp(0.0, points.length - 1.0);
  final lo = tipIndex.floor();
  final hi = tipIndex.ceil();
  final tip = Offset.lerp(points[lo], points[hi], tipIndex - lo) ?? points.last;
  canvas.drawRect(
    Rect.fromCenter(center: tip, width: strokeWidth * 2.4, height: strokeWidth * 2.4),
    Paint()..color = color,
  );
}
