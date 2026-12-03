import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'forge_palettes.dart';
import 'forge_physics.dart';

/// Paints a soft animated diagonal window-blind gobo light/shadow backdrop.
void drawSunlitGoboBackdrop(
  Canvas canvas,
  Size size, {
  required double t,
  Color baseColor = const Color(0xFFE5E8EE),
  Color shadowColor = const Color(0xFFD2D7E2),
  int stripes = 6,
}) {
  if (size.isEmpty) return;

  final fullRect = Offset.zero & size;
  canvas.drawRect(fullRect, Paint()..color = baseColor);

  if (stripes <= 0) return;

  final diag = math.sqrt(size.width * size.width + size.height * size.height);
  final step = diag / stripes;
  final bandWidth = step * 0.46;
  final drift = math.sin(t * 0.45) * step * 0.35 + (t * 14.0) % step;
  final blurSigma = math.max(18.0, size.shortestSide * 0.045);

  final bandPaint = Paint()
    ..color = shadowColor
    ..maskFilter = MaskFilter.blur(BlurStyle.normal, blurSigma);

  canvas.save();
  canvas.clipRect(fullRect);
  canvas.translate(size.width * 0.5, size.height * 0.5);
  canvas.rotate(-0.46); // ~ -26 degrees

  for (var i = -2; i <= stripes + 2; i++) {
    final x = -diag * 0.5 + i * step + drift;
    canvas.drawRect(
      Rect.fromLTWH(x, -diag, bandWidth, diag * 2.0),
      bandPaint,
    );
  }
  canvas.restore();
}

/// Paints a glassmorphism card with subtle vertical sheen gradient and 1px specular border.
void drawFrostedGlassCard(
  Canvas canvas,
  Rect rect, {
  double radius = 20,
  Color tint = Colors.white,
  double tintOpacity = 0.14,
  double borderOpacity = 0.28,
}) {
  if (rect.isEmpty) return;

  final clampedRadius = math.min(
    radius,
    math.min(rect.width, rect.height) * 0.5,
  );
  final rrect = RRect.fromRectAndRadius(rect, Radius.circular(clampedRadius));

  // Soft ambient elevation shadow.
  canvas.drawRRect(
    rrect.shift(const Offset(0.0, 8.0)),
    Paint()
      ..color = const Color(0x1C000000)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 20.0),
  );

  // Subtle vertical sheen glass fill.
  final fillPaint = Paint()
    ..shader = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        tint.withValues(alpha: clamp01(tintOpacity * 1.35)),
        tint.withValues(alpha: clamp01(tintOpacity * 0.85)),
        tint.withValues(alpha: clamp01(tintOpacity * 0.50)),
      ],
      stops: const [0.0, 0.45, 1.0],
    ).createShader(rect);
  canvas.drawRRect(rrect, fillPaint);

  // 1px specular border fading diagonally.
  final borderPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.0
    ..shader = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        tint.withValues(alpha: clamp01(borderOpacity)),
        tint.withValues(alpha: clamp01(borderOpacity * 0.32)),
        tint.withValues(alpha: clamp01(borderOpacity * 0.60)),
      ],
    ).createShader(rect);
  canvas.drawRRect(rrect, borderPaint);
}

/// Draws a smooth animated line chart with a glowing active dot and floating dark tooltip.
void drawLineChartWithTooltip(
  Canvas canvas,
  Rect rect, {
  required List<double> values,
  required List<String> labels,
  required double progress,
  required int highlightIndex,
  required String tooltipValue,
  required String tooltipBadge,
  required String tooltipSub,
  required ForgePalette palette,
  double scale = 1.0,
}) {
  if (values.isEmpty || rect.isEmpty) return;

  final p = easeOutCubic(clamp01(progress));
  final labelHeight = 26.0 * scale;
  final topReserve = 66.0 * scale;
  final sidePad = 14.0 * scale;

  final plotRect = Rect.fromLTRB(
    rect.left + sidePad,
    rect.top + math.min(topReserve, rect.height * 0.32),
    rect.right - sidePad,
    math.max(rect.top + 20.0, rect.bottom - labelHeight),
  );
  if (plotRect.width <= 4 || plotRect.height <= 4) return;

  var minVal = values.first;
  var maxVal = values.first;
  for (final v in values) {
    if (v < minVal) minVal = v;
    if (v > maxVal) maxVal = v;
  }
  final span = math.max(1e-6, maxVal - minVal);
  final padMin = minVal - span * 0.14;
  final padMax = maxVal + span * 0.16;
  final padSpan = math.max(1e-6, padMax - padMin);

  // Horizontal subtle gridlines.
  final gridPaint = Paint()
    ..color = palette.border.withValues(alpha: 0.45)
    ..strokeWidth = math.max(1.0, 1.0 * scale);
  const gridRows = 4;
  for (var i = 0; i <= gridRows; i++) {
    final gy = plotRect.top + (i / gridRows) * plotRect.height;
    canvas.drawLine(
      Offset(plotRect.left, gy),
      Offset(plotRect.right, gy),
      gridPaint,
    );
  }

  final count = values.length;
  final points = <Offset>[];
  for (var i = 0; i < count; i++) {
    final xFrac = count == 1 ? 0.5 : i / (count - 1);
    final yNorm = clamp01((values[i] - padMin) / padSpan);
    points.add(
      Offset(
        plotRect.left + xFrac * plotRect.width,
        plotRect.bottom - yNorm * plotRect.height,
      ),
    );
  }

  // X-axis labels.
  for (var i = 0; i < math.min(count, labels.length); i++) {
    final isHi = i == highlightIndex;
    final tp = TextPainter(
      text: TextSpan(
        text: labels[i],
        style: palette.monoStyle(
          fontSize: math.max(10.0, 13.0 * scale),
          fontWeight: isHi ? FontWeight.w700 : FontWeight.w500,
          color: isHi ? palette.fg : palette.muted,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final lx = (points[i].dx - tp.width * 0.5)
        .clamp(rect.left, math.max(rect.left, rect.right - tp.width))
        .toDouble();
    tp.paint(canvas, Offset(lx, plotRect.bottom + 6.0 * scale));
  }

  if (p <= 0.002) return;

  final fullPath = _buildSmoothCurvePath(points);
  final revealedPath = _extractPathPrefix(fullPath, p);

  // Gradient fill under revealed curve.
  final metrics = revealedPath.computeMetrics().toList();
  if (metrics.isNotEmpty && metrics.first.length > 0) {
    final firstPos = metrics.first.getTangentForOffset(0.0)?.position;
    final lastPos = metrics.first
        .getTangentForOffset(metrics.first.length)
        ?.position;
    if (firstPos != null && lastPos != null) {
      final fillPath = Path.from(revealedPath)
        ..lineTo(lastPos.dx, plotRect.bottom)
        ..lineTo(firstPos.dx, plotRect.bottom)
        ..close();

      canvas.drawPath(
        fillPath,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              palette.accent.withValues(alpha: 0.24),
              palette.accent.withValues(alpha: 0.0),
            ],
          ).createShader(plotRect),
      );
    }
  }

  // Glowing accent stroke.
  canvas.drawPath(
    revealedPath,
    Paint()
      ..color = palette.accent.withValues(alpha: 0.30)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.0 * scale
      ..strokeCap = StrokeCap.round
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 6.0 * scale),
  );
  canvas.drawPath(
    revealedPath,
    Paint()
      ..color = palette.accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6 * scale
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round,
  );

  // Highlight active point + dark pill tooltip.
  final hi = highlightIndex.clamp(0, count - 1);
  final hiProgressThreshold = count == 1 ? 0.3 : (hi / (count - 1)) * 0.85;
  final tipT = easeOutCubic(
    subProgress(clamp01(progress), hiProgressThreshold, hiProgressThreshold + 0.25),
  );

  if (tipT > 0.02) {
    final anchor = points[hi];

    // Vertical guide tick to baseline.
    canvas.drawLine(
      anchor,
      Offset(anchor.dx, plotRect.bottom),
      Paint()
        ..color = palette.accent.withValues(alpha: 0.35 * tipT)
        ..strokeWidth = math.max(1.0, 1.2 * scale),
    );

    // Glowing active dot.
    canvas.drawCircle(
      anchor,
      11.0 * scale * tipT,
      Paint()
        ..color = palette.accent.withValues(alpha: 0.35 * tipT)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 7.0 * scale),
    );
    canvas.drawCircle(
      anchor,
      6.0 * scale * tipT,
      Paint()..color = palette.bg,
    );
    canvas.drawCircle(
      anchor,
      4.2 * scale * tipT,
      Paint()..color = palette.accent,
    );

    _drawChartTooltipPill(
      canvas,
      anchor: anchor - Offset(0.0, 14.0 * scale),
      bounds: rect,
      valueText: tooltipValue,
      badgeText: tooltipBadge,
      subText: tooltipSub,
      accent: palette.accent,
      alpha: tipT,
      scale: scale,
    );
  }
}

/// Draws stacked rounded-square dot columns growing with stagger plus a dark
/// floating tooltip over [highlightIndex].
void drawDotMatrixBarChart(
  Canvas canvas,
  Rect rect, {
  required List<double> values,
  required List<String> labels,
  required int highlightIndex,
  required double progress,
  required String tooltipLabel,
  required String tooltipValue,
  required Color activeColor,
  required Color idleColor,
  required ForgePalette palette,
  double scale = 1.0,
}) {
  if (values.isEmpty || rect.isEmpty) return;

  final p = clamp01(progress);
  final labelHeight = 26.0 * scale;
  final topReserve = 56.0 * scale;
  final plotRect = Rect.fromLTRB(
    rect.left + 8.0 * scale,
    rect.top + math.min(topReserve, rect.height * 0.28),
    rect.right - 8.0 * scale,
    math.max(rect.top + 24.0, rect.bottom - labelHeight),
  );
  if (plotRect.width <= 4 || plotRect.height <= 4) return;

  final count = values.length;
  final maxVal = values.fold<double>(1e-6, math.max);

  final colSpan = plotRect.width / count;
  final dotSize = math.min(colSpan * 0.56, 16.0 * scale);
  final gap = math.max(3.0 * scale, dotSize * 0.28);
  final stepY = dotSize + gap;
  final maxRows = math.max(2, (plotRect.height / stepY).floor());
  final cornerR = Radius.circular(dotSize * 0.26);

  final dotPaint = Paint()..style = PaintingStyle.fill;
  final ghostPaint = Paint()
    ..color = idleColor.withValues(alpha: idleColor.a * 0.14);

  Offset? hiTopCenter;

  for (var i = 0; i < count; i++) {
    final isHi = i == highlightIndex;
    final colCenterX = plotRect.left + (i + 0.5) * colSpan;
    final targetDots =
        ((values[i] / maxVal) * maxRows).round().clamp(1, maxRows);
    final colT = staggerCascade(i, p * 1.15, step: 0.06, duration: 0.52)
        .clamp(0.0, 1.0);
    final visibleExact = targetDots * colT;

    for (var r = 0; r < maxRows; r++) {
      final cy = plotRect.bottom - (r + 0.5) * stepY;
      final dotRect = Rect.fromCenter(
        center: Offset(colCenterX, cy),
        width: dotSize,
        height: dotSize,
      );
      canvas.drawRRect(RRect.fromRectAndRadius(dotRect, cornerR), ghostPaint);

      if (r < targetDots) {
        final dotScale = clamp01(visibleExact - r);
        if (dotScale > 0.02) {
          final scaled = dotSize * (0.45 + 0.55 * easeOutCubic(dotScale));
          final activeRect = Rect.fromCenter(
            center: Offset(colCenterX, cy),
            width: scaled,
            height: scaled,
          );
          final baseCol = isHi ? activeColor : idleColor;
          dotPaint.color = baseCol.withValues(alpha: baseCol.a * dotScale);
          canvas.drawRRect(
            RRect.fromRectAndRadius(activeRect, cornerR),
            dotPaint,
          );
        }
      }
    }

    if (isHi) {
      final topY = plotRect.bottom - targetDots * stepY;
      hiTopCenter = Offset(colCenterX, topY - 6.0 * scale);
    }

    if (i < labels.length) {
      final tp = TextPainter(
        text: TextSpan(
          text: labels[i],
          style: palette.monoStyle(
            fontSize: math.max(10.0, 12.5 * scale),
            fontWeight: isHi ? FontWeight.w700 : FontWeight.w500,
            color: isHi ? palette.fg : palette.muted,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      tp.paint(
        canvas,
        Offset(colCenterX - tp.width * 0.5, plotRect.bottom + 6.0 * scale),
      );
    }
  }

  if (hiTopCenter != null) {
    final hiIndexClamped = highlightIndex.clamp(0, count - 1);
    final tipT = easeOutCubic(
      staggerCascade(hiIndexClamped, p * 1.15, step: 0.06, duration: 0.52)
          .clamp(0.0, 1.0),
    );
    if (tipT > 0.08) {
      _drawChartTooltipPill(
        canvas,
        anchor: hiTopCenter,
        bounds: rect,
        valueText: tooltipValue,
        badgeText: '',
        subText: tooltipLabel,
        accent: activeColor,
        alpha: tipT,
        scale: scale,
      );
    }
  }
}

/// Draws an animated multi-segment donut chart with center KPI and right-side legend.
void drawDonutChart(
  Canvas canvas,
  Rect rect, {
  required List<(String label, double value, Color color)> slices,
  required double progress,
  required String centerValue,
  required String centerLabel,
  required ForgePalette palette,
  double scale = 1.0,
}) {
  if (slices.isEmpty || rect.isEmpty) return;

  final p = easeOutCubic(clamp01(progress));
  final total = slices.fold<double>(
    0.0,
    (sum, s) => sum + math.max(0.0, s.$2),
  );
  if (total <= 0.0) return;

  final sideBySide = rect.width >= rect.height * 1.05;
  final ringBox = sideBySide
      ? Rect.fromLTWH(rect.left, rect.top, rect.width * 0.52, rect.height)
      : Rect.fromLTWH(rect.left, rect.top, rect.width, rect.height * 0.56);
  final legendBox = sideBySide
      ? Rect.fromLTWH(
          ringBox.right + 16.0 * scale,
          rect.top,
          math.max(10.0, rect.width - ringBox.width - 16.0 * scale),
          rect.height,
        )
      : Rect.fromLTWH(
          rect.left,
          ringBox.bottom + 14.0 * scale,
          rect.width,
          math.max(10.0, rect.height - ringBox.height - 14.0 * scale),
        );

  final outerRadius = math.min(ringBox.width, ringBox.height) * 0.44;
  final strokeW = math.max(8.0, outerRadius * 0.28);
  final arcRadius = math.max(4.0, outerRadius - strokeW * 0.5);
  final arcRect = Rect.fromCircle(center: ringBox.center, radius: arcRadius);

  // Subtle background track.
  canvas.drawCircle(
    ringBox.center,
    arcRadius,
    Paint()
      ..color = palette.border.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW,
  );

  final totalAngle = 2.0 * math.pi * p;
  final gapRad = slices.length > 1 ? 0.045 : 0.0;
  var cursorAngle = -math.pi * 0.5;
  var drawnAngle = 0.0;

  for (var i = 0; i < slices.length; i++) {
    final val = math.max(0.0, slices[i].$2);
    final sliceSweepFull = (val / total) * (2.0 * math.pi);
    final remaining = totalAngle - drawnAngle;
    if (remaining <= 0.001) break;

    final rawSweep = math.min(sliceSweepFull, remaining);
    final visibleSweep = math.max(0.0, rawSweep - gapRad);
    if (visibleSweep > 0.005) {
      canvas.drawArc(
        arcRect,
        cursorAngle + gapRad * 0.5,
        visibleSweep,
        false,
        Paint()
          ..color = slices[i].$3
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeW
          ..strokeCap = StrokeCap.butt,
      );
    }

    cursorAngle += sliceSweepFull;
    drawnAngle += sliceSweepFull;
  }

  // Center KPI value + label.
  final valPainter = TextPainter(
    text: TextSpan(
      text: centerValue,
      style: palette.headingStyle(
        fontSize: math.max(16.0, arcRadius * 0.42),
        fontWeight: FontWeight.w700,
        color: palette.fg.withValues(alpha: p),
      ),
    ),
    textDirection: TextDirection.ltr,
    textAlign: TextAlign.center,
    maxLines: 1,
  )..layout(maxWidth: arcRadius * 1.45);

  final lblPainter = TextPainter(
    text: TextSpan(
      text: centerLabel,
      style: palette.monoStyle(
        fontSize: math.max(10.0, arcRadius * 0.17),
        fontWeight: FontWeight.w500,
        color: palette.muted.withValues(alpha: p),
      ),
    ),
    textDirection: TextDirection.ltr,
    textAlign: TextAlign.center,
    maxLines: 1,
  )..layout(maxWidth: arcRadius * 1.45);

  final centerBlockH = valPainter.height + lblPainter.height + 2.0 * scale;
  final startY = ringBox.center.dy - centerBlockH * 0.5;
  valPainter.paint(
    canvas,
    Offset(ringBox.center.dx - valPainter.width * 0.5, startY),
  );
  lblPainter.paint(
    canvas,
    Offset(
      ringBox.center.dx - lblPainter.width * 0.5,
      startY + valPainter.height + 2.0 * scale,
    ),
  );

  // Legend list.
  final rowHeight = math.min(34.0 * scale, legendBox.height / slices.length);
  final legendStartY =
      legendBox.center.dy - (slices.length * rowHeight) * 0.5;
  final swatchSize = math.max(8.0, 11.0 * scale);

  for (var i = 0; i < slices.length; i++) {
    final rowT = staggerCascade(i, clamp01(progress) * 1.1, step: 0.08)
        .clamp(0.0, 1.0);
    if (rowT <= 0.02) continue;

    final (label, value, color) = slices[i];
    final pct = ((math.max(0.0, value) / total) * 100.0).round();
    final cy = legendStartY + (i + 0.5) * rowHeight;
    final xOffset = (1.0 - rowT) * 12.0 * scale;

    final swatchRect = Rect.fromCenter(
      center: Offset(legendBox.left + swatchSize * 0.5 + xOffset, cy),
      width: swatchSize,
      height: swatchSize,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(swatchRect, Radius.circular(3.0 * scale)),
      Paint()..color = color.withValues(alpha: color.a * rowT),
    );

    final rowLabel = TextPainter(
      text: TextSpan(
        text: label,
        style: palette.monoStyle(
          fontSize: math.max(11.0, 14.0 * scale),
          fontWeight: FontWeight.w500,
          color: palette.fg.withValues(alpha: rowT),
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: math.max(20.0, legendBox.width - swatchSize - 56.0 * scale));
    rowLabel.paint(
      canvas,
      Offset(swatchRect.right + 10.0 * scale, cy - rowLabel.height * 0.5),
    );

    final pctLabel = TextPainter(
      text: TextSpan(
        text: '$pct%',
        style: palette.monoStyle(
          fontSize: math.max(11.0, 14.0 * scale),
          fontWeight: FontWeight.w700,
          color: palette.muted.withValues(alpha: rowT),
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    pctLabel.paint(
      canvas,
      Offset(legendBox.right - pctLabel.width, cy - pctLabel.height * 0.5),
    );
  }
}

/// Draws packed translucent circular bubbles popping in with spring scale.
void drawBubbleCluster(
  Canvas canvas,
  Rect rect, {
  required List<(String label, String value, double weight, Color color)> bubbles,
  required double progress,
  required ForgePalette palette,
  double scale = 1.0,
}) {
  if (bubbles.isEmpty || rect.isEmpty) return;

  final p = clamp01(progress);
  final n = bubbles.length;
  final indices = List<int>.generate(n, (i) => i)
    ..sort((a, b) => bubbles[b].$3.compareTo(bubbles[a].$3));

  final maxWeight = bubbles[indices.first].$3.abs().clamp(1e-4, double.infinity);
  final minDim = math.min(rect.width, rect.height);
  final baseMaxR = minDim * (n == 1 ? 0.36 : (n <= 3 ? 0.25 : 0.21));

  final radii = List<double>.filled(n, 0.0);
  final centers = List<Offset>.filled(n, rect.center);
  final goldenAngle = 2.399963229728653;

  for (var rank = 0; rank < n; rank++) {
    final idx = indices[rank];
    final wNorm = (math.max(0.05, bubbles[idx].$3) / maxWeight).clamp(0.15, 1.0);
    radii[idx] = math.max(18.0 * scale, baseMaxR * math.sqrt(wNorm));

    if (rank == 0) {
      centers[idx] = rect.center;
    } else {
      final dist = radii[indices.first] + radii[idx] * 0.85 + rank * 8.0 * scale;
      final theta = rank * goldenAngle;
      centers[idx] = rect.center +
          Offset(math.cos(theta) * dist, math.sin(theta) * dist);
    }
  }

  // Deterministic iterative packing relaxation to remove overlaps & keep inside rect.
  final gap = 8.0 * scale;
  for (var iter = 0; iter < 36; iter++) {
    for (var i = 0; i < n; i++) {
      for (var j = i + 1; j < n; j++) {
        final delta = centers[j] - centers[i];
        final dist = delta.distance;
        final minDist = radii[i] + radii[j] + gap;
        if (dist < minDist) {
          final dir = dist > 0.001
              ? delta / dist
              : Offset(math.cos(j * 1.1), math.sin(j * 1.1));
          final push = (minDist - dist) * 0.5;
          centers[i] -= dir * push;
          centers[j] += dir * push;
        }
      }
    }

    for (var i = 0; i < n; i++) {
      // Gentle pull toward center.
      centers[i] = Offset.lerp(centers[i], rect.center, 0.08)!;
      // Clamp within rect bounds.
      final r = radii[i] + 4.0 * scale;
      final minX = math.min(rect.center.dx, rect.left + r);
      final maxX = math.max(rect.center.dx, rect.right - r);
      final minY = math.min(rect.center.dy, rect.top + r);
      final maxY = math.max(rect.center.dy, rect.bottom - r);
      centers[i] = Offset(
        centers[i].dx.clamp(minX, maxX),
        centers[i].dy.clamp(minY, maxY),
      );
    }
  }

  // Draw bubbles back-to-front by rank.
  for (var rank = 0; rank < n; rank++) {
    final idx = indices[rank];
    final (label, value, _, color) = bubbles[idx];
    final pop = staggerCascade(rank, p * 1.15, step: 0.08, duration: 0.55);
    if (pop <= 0.01) continue;

    final r = radii[idx] * pop.clamp(0.0, 1.12);
    final c = centers[idx];
    final alpha = clamp01(pop);

    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.35),
          colors: [
            color.withValues(alpha: 0.34 * alpha),
            color.withValues(alpha: 0.16 * alpha),
          ],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = color.withValues(alpha: 0.78 * alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.2, 1.6 * scale),
    );

    final valTp = TextPainter(
      text: TextSpan(
        text: value,
        style: palette.headingStyle(
          fontSize: math.max(11.0, r * 0.36),
          fontWeight: FontWeight.w700,
          color: palette.fg.withValues(alpha: alpha),
        ),
      ),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
      maxLines: 1,
    )..layout(maxWidth: r * 1.65);

    final lblTp = TextPainter(
      text: TextSpan(
        text: label,
        style: palette.monoStyle(
          fontSize: math.max(9.0, r * 0.21),
          fontWeight: FontWeight.w500,
          color: palette.muted.withValues(alpha: alpha),
        ),
      ),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: r * 1.65);

    final textH = valTp.height + lblTp.height;
    final topY = c.dy - textH * 0.5;
    valTp.paint(canvas, Offset(c.dx - valTp.width * 0.5, topY));
    lblTp.paint(
      canvas,
      Offset(c.dx - lblTp.width * 0.5, topY + valTp.height),
    );
  }
}

/// Draws a crisp animated ECG heartbeat trace with a glowing leading dot.
void drawEcgWaveform(
  Canvas canvas,
  Rect rect, {
  required double progress,
  required double pulsePhase,
  required Color color,
  double strokeWidth = 2.4,
}) {
  if (rect.isEmpty) return;

  final p = clamp01(progress);
  if (p <= 0.002) return;

  const samples = 180;
  final maxSteps = math.max(1, (samples * p).round());
  final midY = rect.center.dy;
  final amp = rect.height * 0.44;
  final path = Path();

  Offset? leadPoint;
  for (var i = 0; i <= maxSteps; i++) {
    final u = i / samples;
    if (u > p) break;
    final x = rect.left + u * rect.width;
    final beatPhase = (u * 2.25 + pulsePhase * 0.35) % 1.0;
    final y = midY - _sampleEcgBeat(beatPhase) * amp;
    if (i == 0) {
      path.moveTo(x, y);
    } else {
      path.lineTo(x, y);
    }
    leadPoint = Offset(x, y);
  }

  // Ensure exact tip at progress boundary.
  final endX = rect.left + p * rect.width;
  final endBeat = (p * 2.25 + pulsePhase * 0.35) % 1.0;
  final endY = midY - _sampleEcgBeat(endBeat) * amp;
  if (leadPoint != null) {
    path.lineTo(endX, endY);
  }
  leadPoint = Offset(endX, endY);

  // Soft glow pass.
  canvas.drawPath(
    path,
    Paint()
      ..color = color.withValues(alpha: 0.30)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth * 2.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, strokeWidth * 2.2),
  );

  // Main ECG trace.
  canvas.drawPath(
    path,
    Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round,
  );

  // Glowing leading dot.
  final pulse = 0.85 + 0.25 * math.sin(pulsePhase * 2.0 * math.pi);
  canvas.drawCircle(
    leadPoint,
    strokeWidth * 3.6 * pulse,
    Paint()
      ..color = color.withValues(alpha: 0.42)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, strokeWidth * 2.4),
  );
  canvas.drawCircle(
    leadPoint,
    strokeWidth * 1.45,
    Paint()..color = Colors.white,
  );
}

/// Draws vertical spectrum analyzer bars sweeping left-to-right with color gradient.
void drawSpectrumBars(
  Canvas canvas,
  Rect rect, {
  required double progress,
  required double phase,
  required Color startColor,
  required Color endColor,
  int barCount = 28,
}) {
  if (rect.isEmpty || barCount <= 0) return;

  final p = clamp01(progress);
  final step = rect.width / barCount;
  final barW = math.max(2.0, step * 0.56);
  final radius = Radius.circular(barW * 0.5);
  final paint = Paint()..style = PaintingStyle.fill;

  for (var i = 0; i < barCount; i++) {
    final u = barCount == 1 ? 0.5 : i / (barCount - 1);
    final sweepReveal = easeOutCubic(
      subProgress(p, u * 0.55, u * 0.55 + 0.45),
    );
    if (sweepReveal <= 0.01) continue;

    final envelope = 0.45 + 0.55 * math.sin(u * math.pi);
    final waveA = 0.5 + 0.5 * math.sin(i * 0.52 - phase * 2.0 * math.pi);
    final waveB = 0.5 + 0.5 * math.cos(i * 0.94 + phase * 3.0 * math.pi);
    final normH = clamp01((0.18 + 0.82 * (0.60 * waveA + 0.40 * waveB)) * envelope);

    final h = math.max(barW, rect.height * normH * sweepReveal);
    final cx = rect.left + (i + 0.5) * step;
    final barRect = Rect.fromLTWH(
      cx - barW * 0.5,
      rect.bottom - h,
      barW,
      h,
    );

    final barColor = Color.lerp(startColor, endColor, u) ?? startColor;
    paint.color = barColor.withValues(alpha: barColor.a * sweepReveal);
    canvas.drawRRect(RRect.fromRectAndRadius(barRect, radius), paint);
  }
}

/// Draws technical design-system construction guides around [rect].
void drawConstructionGuides(
  Canvas canvas,
  Rect rect, {
  required Color color,
  double alpha = 0.22,
  bool showX = true,
  bool showCircle = true,
  bool showCorners = true,
}) {
  if (rect.isEmpty) return;

  final paint = Paint()
    ..color = color.withValues(alpha: clamp01(color.a * alpha))
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.0;

  canvas.drawRect(rect, paint);

  if (showX) {
    canvas.drawLine(rect.topLeft, rect.bottomRight, paint);
    canvas.drawLine(rect.topRight, rect.bottomLeft, paint);
  }

  if (showCircle) {
    final r = math.min(rect.width, rect.height) * 0.5;
    canvas.drawCircle(rect.center, r, paint);
  }

  if (showCorners) {
    final tick = math.min(18.0, math.min(rect.width, rect.height) * 0.14);
    final cornerPaint = Paint()
      ..color = color.withValues(alpha: clamp01(color.a * alpha * 1.6))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.square;

    // Top-left
    canvas.drawLine(rect.topLeft + Offset(-tick, 0), rect.topLeft + Offset(tick * 0.5, 0), cornerPaint);
    canvas.drawLine(rect.topLeft + Offset(0, -tick), rect.topLeft + Offset(0, tick * 0.5), cornerPaint);
    // Top-right
    canvas.drawLine(rect.topRight + Offset(tick, 0), rect.topRight + Offset(-tick * 0.5, 0), cornerPaint);
    canvas.drawLine(rect.topRight + Offset(0, -tick), rect.topRight + Offset(0, tick * 0.5), cornerPaint);
    // Bottom-left
    canvas.drawLine(rect.bottomLeft + Offset(-tick, 0), rect.bottomLeft + Offset(tick * 0.5, 0), cornerPaint);
    canvas.drawLine(rect.bottomLeft + Offset(0, tick), rect.bottomLeft + Offset(0, -tick * 0.5), cornerPaint);
    // Bottom-right
    canvas.drawLine(rect.bottomRight + Offset(tick, 0), rect.bottomRight + Offset(-tick * 0.5, 0), cornerPaint);
    canvas.drawLine(rect.bottomRight + Offset(0, tick), rect.bottomRight + Offset(0, -tick * 0.5), cornerPaint);
  }
}

/// Draws a crisp vector mouse cursor at [position] with an expanding click ripple
/// when [clickProgress] is positive.
void drawAnimatedCursor(
  Canvas canvas,
  Offset position, {
  double clickProgress = 0,
  double scale = 1.0,
  Color fillColor = const Color(0xFF111217),
  Color strokeColor = Colors.white,
}) {
  final cp = clamp01(clickProgress);
  if (cp > 0.001 && cp < 0.999) {
    final rippleR = (5.0 + 26.0 * easeOutCubic(cp)) * scale;
    final rippleAlpha = (1.0 - cp) * 0.65;
    canvas.drawCircle(
      position,
      rippleR,
      Paint()
        ..color = fillColor.withValues(alpha: rippleAlpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0 * scale,
    );
    canvas.drawCircle(
      position,
      math.max(1.0, rippleR - 2.0 * scale),
      Paint()
        ..color = strokeColor.withValues(alpha: rippleAlpha * 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2 * scale,
    );
  }

  final clickPress = cp > 0.0 ? 1.0 - 0.14 * math.sin(cp * math.pi) : 1.0;
  final s = scale * clickPress;

  final path = Path()
    ..moveTo(0.0, 0.0)
    ..lineTo(0.0, 22.0 * s)
    ..lineTo(5.6 * s, 16.8 * s)
    ..lineTo(9.8 * s, 25.4 * s)
    ..lineTo(13.2 * s, 23.8 * s)
    ..lineTo(9.0 * s, 15.2 * s)
    ..lineTo(16.4 * s, 15.0 * s)
    ..close();

  canvas.save();
  canvas.translate(position.dx, position.dy);

  // Subtle drop shadow.
  canvas.drawPath(
    path.shift(Offset(1.5 * scale, 2.5 * scale)),
    Paint()
      ..color = const Color(0x38000000)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 4.0 * scale),
  );

  canvas.drawPath(path, Paint()..color = fillColor);
  canvas.drawPath(
    path,
    Paint()
      ..color = strokeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8 * scale
      ..strokeJoin = StrokeJoin.round,
  );
  canvas.restore();
}

/// Draws a central hollow square microchip core with orthogonal and diagonal PCB
/// tracks expanding outward across [bounds] via [progress], then dissolving into
/// sparse starlight dots as [dissolve] advances (`0..1`).
void drawRadialCircuitFlood(
  Canvas canvas,
  Rect bounds, {
  required double progress,
  required double dissolve,
  required Color color,
  double cellSize = 18,
}) {
  if (bounds.isEmpty || cellSize <= 1.0) return;

  final p = easeOutCubic(clamp01(progress));
  final d = clamp01(dissolve);
  final circuitFade = clamp01(1.0 - easeOutCubic(d));
  final center = bounds.center;
  final maxR = bounds.size.longestSide * 0.65;
  final floodR = maxR * p;

  // Matrix nodes illuminated by the expanding flood wave, then thinned to starlight.
  final cols = math.max(1, (bounds.width / cellSize).floor());
  final rows = math.max(1, (bounds.height / cellSize).floor());
  final startX = center.dx - (cols - 1) * cellSize * 0.5;
  final startY = center.dy - (rows - 1) * cellSize * 0.5;
  final dotPaint = Paint()..style = PaintingStyle.fill;

  for (var r = 0; r < rows; r++) {
    final y = startY + r * cellSize;
    for (var c = 0; c < cols; c++) {
      final x = startX + c * cellSize;
      final pos = Offset(x, y);
      final dist = (pos - center).distance;
      if (dist > floodR) continue;

      final hash = ((r * 73856093) ^ (c * 19349663)) & 0xFF;
      final keepStar = hash < 34; // ~13% sparse starlight survivors
      final nodeVisibility = d <= 0.001
          ? 1.0
          : (keepStar ? 1.0 - d * 0.25 : clamp01(1.0 - d * 1.45));
      if (nodeVisibility <= 0.02) continue;

      final edgeFade = clamp01((floodR - dist) / (cellSize * 2.5));
      final dotR = lerpNum(
        math.max(1.2, cellSize * 0.11),
        keepStar ? math.max(1.8, cellSize * 0.14) : 1.0,
        d,
      );
      dotPaint.color = color.withValues(
        alpha: color.a * 0.58 * edgeFade * nodeVisibility,
      );
      canvas.drawCircle(pos, dotR, dotPaint);
    }
  }

  if (circuitFade <= 0.01) return;

  // Orthogonal & 45-degree PCB traces radiating from core.
  final coreSize = cellSize * 2.4;
  final coreHalf = coreSize * 0.5;
  final tracePaint = Paint()
    ..color = color.withValues(alpha: color.a * 0.72 * circuitFade)
    ..style = PaintingStyle.stroke
    ..strokeWidth = math.max(1.2, cellSize * 0.09)
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  const dirs = <Offset>[
    Offset(1, 0),
    Offset(-1, 0),
    Offset(0, 1),
    Offset(0, -1),
    Offset(0.7071, 0.7071),
    Offset(-0.7071, 0.7071),
    Offset(0.7071, -0.7071),
    Offset(-0.7071, -0.7071),
  ];

  for (var i = 0; i < dirs.length; i++) {
    final dir = dirs[i];
    final start = center + dir * (coreHalf * 1.15);
    final reach = math.max(0.0, floodR - coreHalf);
    if (reach <= 1.0) continue;

    final elbowDist = math.min(reach, cellSize * (2.5 + (i % 3) * 1.5));
    final elbow = start + dir * elbowDist;
    final tip = start + dir * reach;

    final tracePath = Path()
      ..moveTo(start.dx, start.dy)
      ..lineTo(elbow.dx, elbow.dy);

    if (reach > elbowDist) {
      // Orthogonal/diagonal dogleg branch.
      final ortho = (i % 2 == 0)
          ? Offset(dir.dx == 0 ? 1.0 : dir.dx, 0.0)
          : Offset(0.0, dir.dy == 0 ? 1.0 : dir.dy);
      final legEnd = elbow + ortho * (reach - elbowDist);
      tracePath.lineTo(legEnd.dx, legEnd.dy);
      canvas.drawCircle(
        legEnd,
        math.max(2.0, cellSize * 0.16),
        Paint()..color = color.withValues(alpha: color.a * 0.85 * circuitFade),
      );
    } else {
      canvas.drawCircle(
        tip,
        math.max(2.0, cellSize * 0.16),
        Paint()..color = color.withValues(alpha: color.a * 0.85 * circuitFade),
      );
    }

    canvas.drawPath(tracePath, tracePaint);
  }

  // Hollow square microchip core.
  final coreRect = Rect.fromCenter(
    center: center,
    width: coreSize,
    height: coreSize,
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(coreRect, Radius.circular(cellSize * 0.2)),
    Paint()
      ..color = color.withValues(alpha: color.a * 0.92 * circuitFade)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.8, cellSize * 0.14),
  );
  canvas.drawRect(
    coreRect.deflate(coreSize * 0.28),
    Paint()
      ..color = color.withValues(alpha: color.a * 0.45 * circuitFade)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.0, cellSize * 0.08),
  );
}

/// Renders wrapped text inside [rect] where words progressively illuminate from
/// [dimColor] to `style.color` according to [progress].
void drawProgressiveReadingText(
  Canvas canvas,
  Rect rect, {
  required String text,
  required double progress,
  required TextStyle style,
  Color? dimColor,
  TextAlign align = TextAlign.center,
}) {
  if (text.isEmpty || rect.isEmpty) return;

  final p = clamp01(progress);
  final activeColor = style.color ?? Colors.white;
  final inactiveColor = dimColor ?? activeColor.withValues(alpha: 0.24);

  final tokenMatches = RegExp(r'\S+|\s+').allMatches(text);
  final tokens = <String>[];
  var wordCount = 0;
  for (final m in tokenMatches) {
    final s = m.group(0)!;
    tokens.add(s);
    if (s.trim().isNotEmpty) wordCount++;
  }

  if (wordCount == 0) return;

  final spans = <InlineSpan>[];
  var wordIdx = 0;
  for (final token in tokens) {
    if (token.trim().isEmpty) {
      spans.add(TextSpan(text: token, style: style));
      continue;
    }

    final windowSpan = math.max(0.10, 1.0 / math.max(1, wordCount));
    final start = (wordIdx / wordCount) * (1.0 - windowSpan * 0.6);
    final end = math.min(1.0, start + windowSpan * 1.15);
    final t = easeOutCubic(subProgress(p, start, end));
    final wordColor = Color.lerp(inactiveColor, activeColor, t) ?? activeColor;

    spans.add(TextSpan(text: token, style: style.copyWith(color: wordColor)));
    wordIdx++;
  }

  final tp = TextPainter(
    text: TextSpan(children: spans, style: style),
    textAlign: align,
    textDirection: TextDirection.ltr,
  )..layout(maxWidth: rect.width);

  final y = rect.top + math.max(0.0, (rect.height - tp.height) * 0.5);
  tp.paint(canvas, Offset(rect.left, y));
}

/// Paints a sleek phone or landscape tablet bezel with soft shadow, clipped inner
/// screen, and invokes [paintScreen] with the inner `screenRect`.
void drawDeviceFrame(
  Canvas canvas,
  Rect rect, {
  required bool isPhone,
  Color bezelColor = const Color(0xFF111217),
  Color screenBg = Colors.white,
  double scale = 1.0,
  required void Function(Canvas canvas, Rect screenRect) paintScreen,
}) {
  if (rect.isEmpty) return;

  final maxCorner = math.min(rect.width, rect.height) * 0.26;
  final outerR = math.min((isPhone ? 38.0 : 24.0) * scale, maxCorner);
  final bezel = math.min(
    (isPhone ? 11.0 : 14.0) * scale,
    math.min(rect.width, rect.height) * 0.14,
  );
  final outerRRect = RRect.fromRectAndRadius(rect, Radius.circular(outerR));

  // Soft elevation shadow.
  canvas.drawRRect(
    outerRRect.shift(Offset(0.0, 14.0 * scale)),
    Paint()
      ..color = const Color(0x38000000)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 26.0 * scale),
  );

  // Outer bezel body + subtle metallic highlight rim.
  canvas.drawRRect(outerRRect, Paint()..color = bezelColor);
  canvas.drawRRect(
    outerRRect,
    Paint()
      ..color = Colors.white.withValues(alpha: 0.16)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.0, 1.2 * scale),
  );

  final screenRect = rect.deflate(bezel);
  if (screenRect.isEmpty) return;

  final innerR = math.max(4.0, outerR - bezel * 0.72);
  final screenRRect = RRect.fromRectAndRadius(
    screenRect,
    Radius.circular(innerR),
  );

  canvas.save();
  canvas.clipRRect(screenRRect);
  canvas.drawRect(screenRect, Paint()..color = screenBg);
  paintScreen(canvas, screenRect);

  final isLightScreen = screenBg.computeLuminance() > 0.5;
  final indicatorColor = (isLightScreen ? Colors.black : Colors.white)
      .withValues(alpha: 0.24);

  if (isPhone) {
    // Dynamic Island pill.
    final islandW = math.min(screenRect.width * 0.30, 108.0 * scale);
    final islandH = math.max(10.0, math.min(22.0 * scale, screenRect.height * 0.036));
    final islandRect = Rect.fromCenter(
      center: Offset(
        screenRect.center.dx,
        screenRect.top + islandH * 0.5 + 10.0 * scale,
      ),
      width: islandW,
      height: islandH,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(islandRect, Radius.circular(islandH * 0.5)),
      Paint()..color = bezelColor,
    );

    // Home indicator bar.
    final homeW = math.min(screenRect.width * 0.36, 128.0 * scale);
    final homeH = math.max(3.0, 4.2 * scale);
    final homeRect = Rect.fromCenter(
      center: Offset(
        screenRect.center.dx,
        screenRect.bottom - 9.0 * scale - homeH * 0.5,
      ),
      width: homeW,
      height: homeH,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(homeRect, Radius.circular(homeH * 0.5)),
      Paint()..color = indicatorColor,
    );
  } else {
    // Subtle landscape tablet home bar.
    final homeW = math.min(screenRect.width * 0.24, 160.0 * scale);
    final homeH = math.max(3.0, 4.0 * scale);
    final homeRect = Rect.fromCenter(
      center: Offset(
        screenRect.center.dx,
        screenRect.bottom - 8.0 * scale - homeH * 0.5,
      ),
      width: homeW,
      height: homeH,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(homeRect, Radius.circular(homeH * 0.5)),
      Paint()..color = indicatorColor,
    );
  }

  canvas.restore();

  if (!isPhone) {
    // Subtle front-facing camera dot on top bezel.
    canvas.drawCircle(
      Offset(rect.center.dx, rect.top + bezel * 0.5),
      math.max(2.0, bezel * 0.16),
      Paint()..color = const Color(0xFF2B303B),
    );
  }
}

Path _buildSmoothCurvePath(List<Offset> points) {
  final path = Path();
  if (points.isEmpty) return path;
  path.moveTo(points.first.dx, points.first.dy);
  if (points.length == 1) return path;
  if (points.length == 2) {
    path.lineTo(points[1].dx, points[1].dy);
    return path;
  }

  for (var i = 0; i < points.length - 1; i++) {
    final p0 = i > 0 ? points[i - 1] : points[i];
    final p1 = points[i];
    final p2 = points[i + 1];
    final p3 = i + 2 < points.length ? points[i + 2] : points[i + 1];

    final cp1 = Offset(
      p1.dx + (p2.dx - p0.dx) / 6.0,
      p1.dy + (p2.dy - p0.dy) / 6.0,
    );
    final cp2 = Offset(
      p2.dx - (p3.dx - p1.dx) / 6.0,
      p2.dy - (p3.dy - p1.dy) / 6.0,
    );
    path.cubicTo(cp1.dx, cp1.dy, cp2.dx, cp2.dy, p2.dx, p2.dy);
  }
  return path;
}

Path _extractPathPrefix(Path source, double fraction) {
  final f = clamp01(fraction);
  if (f >= 0.999) return Path.from(source);
  final out = Path();
  for (final metric in source.computeMetrics()) {
    if (metric.length <= 0.0) continue;
    out.addPath(metric.extractPath(0.0, metric.length * f), Offset.zero);
  }
  return out;
}

void _drawChartTooltipPill(
  Canvas canvas, {
  required Offset anchor,
  required Rect bounds,
  required String valueText,
  required String badgeText,
  required String subText,
  required Color accent,
  required double alpha,
  required double scale,
}) {
  final a = clamp01(alpha);
  if (a <= 0.01) return;

  final valTp = TextPainter(
    text: TextSpan(
      text: valueText,
      style: TextStyle(
        fontFamily: 'Space Grotesk',
        fontFamilyFallback: const ['Segoe UI', 'sans-serif'],
        fontSize: math.max(12.0, 15.0 * scale),
        fontWeight: FontWeight.w700,
        color: Colors.white.withValues(alpha: a),
      ),
    ),
    textDirection: TextDirection.ltr,
    maxLines: 1,
  )..layout();

  TextPainter? badgeTp;
  if (badgeText.isNotEmpty) {
    badgeTp = TextPainter(
      text: TextSpan(
        text: badgeText,
        style: TextStyle(
          fontFamily: 'JetBrains Mono',
          fontFamilyFallback: const ['Consolas', 'monospace'],
          fontSize: math.max(9.0, 10.5 * scale),
          fontWeight: FontWeight.w700,
          color: const Color(0xFF0A0F0A).withValues(alpha: a),
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
  }

  TextPainter? subTp;
  if (subText.isNotEmpty) {
    subTp = TextPainter(
      text: TextSpan(
        text: subText,
        style: TextStyle(
          fontFamily: 'JetBrains Mono',
          fontFamilyFallback: const ['Consolas', 'monospace'],
          fontSize: math.max(9.0, 10.5 * scale),
          fontWeight: FontWeight.w500,
          color: const Color(0xFFB3BAC6).withValues(alpha: a),
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
  }

  final padX = 12.0 * scale;
  final padY = 7.0 * scale;
  final badgePadX = 6.0 * scale;
  final badgeW = badgeTp != null ? badgeTp.width + badgePadX * 2 + 6.0 * scale : 0.0;
  final topRowW = valTp.width + badgeW;
  final contentW = math.max(topRowW, subTp?.width ?? 0.0);
  final pillW = contentW + padX * 2;
  final pillH = padY * 2 +
      valTp.height +
      (subTp != null ? subTp.height + 2.0 * scale : 0.0);

  final pillLeft = (anchor.dx - pillW * 0.5)
      .clamp(bounds.left, math.max(bounds.left, bounds.right - pillW))
      .toDouble();
  final pillTop = (anchor.dy - pillH)
      .clamp(bounds.top, math.max(bounds.top, bounds.bottom - pillH))
      .toDouble();
  final pillRect = Rect.fromLTWH(pillLeft, pillTop, pillW, pillH);
  final pillRRect = RRect.fromRectAndRadius(
    pillRect,
    Radius.circular(11.0 * scale),
  );

  canvas.drawRRect(
    pillRRect.shift(Offset(0.0, 4.0 * scale)),
    Paint()
      ..color = Color(0x40000000).withValues(alpha: 0.25 * a)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 8.0 * scale),
  );
  canvas.drawRRect(
    pillRRect,
    Paint()..color = const Color(0xFF14171F).withValues(alpha: 0.94 * a),
  );
  canvas.drawRRect(
    pillRRect,
    Paint()
      ..color = Colors.white.withValues(alpha: 0.14 * a)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0,
  );

  valTp.paint(canvas, Offset(pillRect.left + padX, pillRect.top + padY));

  if (badgeTp != null) {
    final bRect = Rect.fromLTWH(
      pillRect.left + padX + valTp.width + 6.0 * scale,
      pillRect.top + padY + (valTp.height - (badgeTp.height + 4.0 * scale)) * 0.5,
      badgeTp.width + badgePadX * 2,
      badgeTp.height + 4.0 * scale,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(bRect, Radius.circular(6.0 * scale)),
      Paint()..color = accent.withValues(alpha: a),
    );
    badgeTp.paint(canvas, Offset(bRect.left + badgePadX, bRect.top + 2.0 * scale));
  }

  if (subTp != null) {
    subTp.paint(
      canvas,
      Offset(pillRect.left + padX, pillRect.top + padY + valTp.height + 2.0 * scale),
    );
  }
}

double _sampleEcgBeat(double u) {
  // P wave
  if (u >= 0.12 && u < 0.22) {
    final t = (u - 0.12) / 0.10;
    return 0.13 * math.sin(t * math.pi);
  }
  // Q dip
  if (u >= 0.28 && u < 0.32) {
    final t = (u - 0.28) / 0.04;
    return -0.16 * t;
  }
  // Q -> R upstroke
  if (u >= 0.32 && u < 0.36) {
    final t = (u - 0.32) / 0.04;
    return lerpNum(-0.16, 0.92, t);
  }
  // R -> S downstroke
  if (u >= 0.36 && u < 0.41) {
    final t = (u - 0.36) / 0.05;
    return lerpNum(0.92, -0.32, t);
  }
  // S recovery
  if (u >= 0.41 && u < 0.45) {
    final t = (u - 0.41) / 0.04;
    return lerpNum(-0.32, 0.0, t);
  }
  // T wave
  if (u >= 0.56 && u < 0.72) {
    final t = (u - 0.56) / 0.16;
    return 0.24 * math.sin(t * math.pi);
  }
  return 0.0;
}
