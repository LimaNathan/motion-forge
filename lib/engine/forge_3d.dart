import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'forge_physics.dart';

const double _cos30 = 0.8660254037844386;
const double _sin30 = 0.5;

/// Paints [paintContent] onto a 3D perspective-tilted plane centered at [rect.center].
///
/// Optionally draws a soft projected drop shadow and clips content to
/// [cornerRadius] when positive.
void paintTiltedPlane3D(
  Canvas canvas,
  Rect rect, {
  required double rotateX,
  required double rotateY,
  double rotateZ = 0,
  double perspective = 0.0012,
  double cornerRadius = 0,
  bool drawShadow = true,
  Color? shadowColor,
  required void Function(Canvas canvas, Rect localRect) paintContent,
}) {
  if (rect.isEmpty) return;

  final safePerspective = perspective.isFinite
      ? math.min(
          math.max(0.0, perspective),
          0.55 / math.max(1.0, math.max(rect.width, rect.height) * 0.5),
        )
      : 0.0012;

  final matrix = Matrix4.identity()
    ..setEntry(3, 2, safePerspective)
    ..rotateX(rotateX)
    ..rotateY(rotateY)
    ..rotateZ(rotateZ);

  canvas.save();
  canvas.translate(rect.center.dx, rect.center.dy);
  canvas.transform(matrix.storage);
  canvas.translate(-rect.center.dx, -rect.center.dy);

  if (drawShadow) {
    final shadowRect = rect.shift(
      Offset(rotateY * 16.0, 12.0 + rotateX.abs() * 10.0),
    );
    final shadowPaint = Paint()
      ..color = shadowColor ?? const Color(0x42000000)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18.0);
    if (cornerRadius > 0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(shadowRect, Radius.circular(cornerRadius)),
        shadowPaint,
      );
    } else {
      canvas.drawRect(shadowRect, shadowPaint);
    }
  }

  if (cornerRadius > 0) {
    canvas.clipRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(cornerRadius)),
    );
  }

  paintContent(canvas, rect);
  canvas.restore();
}

/// Smoothly rotates a 3D cube in Y from `0` to `pi / 2` across [progress].
///
/// The front face pivots from `0` to `pi / 2` (turning away to the left) around
/// the cube center at depth `halfW = rect.width / 2`, while the right side face
/// pivots from `-pi / 2` to `0` into front view, staying geometrically joined
/// along their shared vertical edge with clean backface culling.
void paintCubeTurn3D(
  Canvas canvas,
  Rect rect, {
  required double progress,
  double perspective = 0.0011,
  required void Function(Canvas canvas, Rect rect) paintFront,
  required void Function(Canvas canvas, Rect rect) paintSide,
}) {
  if (rect.width <= 0 || rect.height <= 0) return;

  final p = clamp01(progress);
  final angle = p * (math.pi / 2.0);
  final halfW = rect.width / 2.0;

  final safePersp = perspective.isFinite
      ? math.min(math.max(0.0, perspective), 0.5 / math.max(1.0, halfW))
      : 0.0011;

  final frontCos = math.cos(angle);
  final sideAngle = angle - (math.pi / 2.0);
  final sideCos = math.cos(sideAngle);

  void drawFace(
    double faceAngle,
    double facingCos,
    void Function(Canvas canvas, Rect rect) painter,
  ) {
    if (!facingCos.isFinite || facingCos <= 0.02) return;

    final matrix = Matrix4.identity()
      ..setEntry(3, 2, safePersp)
      ..multiply(Matrix4.translationValues(0.0, 0.0, halfW))
      ..rotateY(faceAngle)
      ..multiply(Matrix4.translationValues(0.0, 0.0, -halfW));

    canvas.save();
    canvas.translate(rect.center.dx, rect.center.dy);
    canvas.transform(matrix.storage);
    canvas.translate(-rect.center.dx, -rect.center.dy);
    canvas.clipRect(rect);

    painter(canvas, rect);

    final shadeAlpha = clamp01((1.0 - facingCos) * 0.42);
    if (shadeAlpha > 0.005) {
      canvas.drawRect(
        rect,
        Paint()..color = const Color(0xFF000000).withValues(alpha: shadeAlpha),
      );
    }

    canvas.restore();
  }

  // Draw the more oblique face first, then the face closer to front view.
  if (frontCos <= sideCos) {
    drawFace(angle, frontCos, paintFront);
    drawFace(sideAngle, sideCos, paintSide);
  } else {
    drawFace(sideAngle, sideCos, paintSide);
    drawFace(angle, frontCos, paintFront);
  }
}

/// Draws a 3D rotating halftone sphere of latitude/longitude dots.
///
/// Dots are projected with [rotationY] and [tiltX], culled when `z < -0.15`,
/// scaled by Lambert directional lighting and depth, and optionally colored
/// with [accentColor] past [accentSplit].
void drawHalftoneSphere3D(
  Canvas canvas,
  Offset center,
  double radius, {
  required double rotationY,
  double tiltX = 0.28,
  required Color dotColor,
  Color? accentColor,
  double accentSplit = 0.35,
  int latSteps = 14,
  int lonSteps = 26,
  double maxDotRadius = 4.2,
}) {
  if (radius <= 0 || latSteps <= 0 || lonSteps <= 0 || maxDotRadius <= 0) {
    return;
  }

  final cosY = math.cos(rotationY);
  final sinY = math.sin(rotationY);
  final cosX = math.cos(tiltX);
  final sinX = math.sin(tiltX);

  // Normalized top-left-front directional light vector.
  const rawLx = -0.45;
  const rawLy = -0.55;
  const rawLz = 0.70;
  final lLen = math.sqrt(rawLx * rawLx + rawLy * rawLy + rawLz * rawLz);
  final lx = rawLx / lLen;
  final ly = rawLy / lLen;
  final lz = rawLz / lLen;

  final paint = Paint()..style = PaintingStyle.fill;

  for (var i = 0; i < latSteps; i++) {
    final phi = -math.pi * 0.5 + ((i + 0.5) / latSteps) * math.pi;
    final cosPhi = math.cos(phi);
    final sinPhi = math.sin(phi);

    for (var j = 0; j < lonSteps; j++) {
      final theta = (j / lonSteps) * 2.0 * math.pi;
      final x0 = cosPhi * math.sin(theta);
      final y0 = sinPhi;
      final z0 = cosPhi * math.cos(theta);

      // Rotate around Y.
      final x1 = x0 * cosY + z0 * sinY;
      final z1 = -x0 * sinY + z0 * cosY;
      final y1 = y0;

      // Tilt around X.
      final y2 = y1 * cosX - z1 * sinX;
      final z2 = y1 * sinX + z1 * cosX;
      final x2 = x1;

      if (z2 < -0.15) continue;

      final depth = clamp01((z2 + 0.15) / 1.15);
      final lambert = math.max(0.0, x2 * lx + y2 * ly + z2 * lz);
      final dotRadius =
          maxDotRadius * (0.16 + 0.84 * (0.45 * depth + 0.55 * lambert));

      final baseColor = (accentColor != null && x2 >= accentSplit)
          ? accentColor
          : dotColor;
      final alpha = clamp01(0.24 + 0.76 * depth);
      paint.color = baseColor.withValues(alpha: baseColor.a * alpha);

      final screenPos = Offset(
        center.dx + x2 * radius,
        center.dy + y2 * radius,
      );
      canvas.drawCircle(screenPos, dotRadius, paint);
    }
  }
}

/// Draws an orthographic isometric box anchored at its bottom-front vertex [origin].
///
/// Supports both crisp wireframe rendering (with faint occluded back edges)
/// and 3-tone flat shading.
void drawIsometricBox(
  Canvas canvas,
  Offset origin,
  double w,
  double d,
  double h, {
  bool wireframe = false,
  Color? topColor,
  Color? leftColor,
  Color? rightColor,
  Color? strokeColor,
  double strokeWidth = 1.4,
}) {
  if (w <= 0 || d <= 0 || h <= 0) return;

  final p000 = origin;
  final p100 = origin + Offset(w * _cos30, -w * _sin30);
  final p010 = origin + Offset(-d * _cos30, -d * _sin30);
  final p110 = origin + Offset((w - d) * _cos30, -(w + d) * _sin30);

  final up = Offset(0.0, -h);
  final p001 = p000 + up;
  final p101 = p100 + up;
  final p011 = p010 + up;
  final p111 = p110 + up;

  if (wireframe) {
    final baseStroke = strokeColor ?? const Color(0xFF94A3B8);
    final backPaint = Paint()
      ..color = baseStroke.withValues(alpha: baseStroke.a * 0.25)
      ..strokeWidth = math.max(0.8, strokeWidth * 0.85)
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round;

    canvas.drawLine(p110, p100, backPaint);
    canvas.drawLine(p110, p010, backPaint);
    canvas.drawLine(p110, p111, backPaint);

    final frontPaint = Paint()
      ..color = baseStroke
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final frontPath = Path()
      ..moveTo(p001.dx, p001.dy)
      ..lineTo(p101.dx, p101.dy)
      ..lineTo(p111.dx, p111.dy)
      ..lineTo(p011.dx, p011.dy)
      ..close()
      ..moveTo(p000.dx, p000.dy)
      ..lineTo(p001.dx, p001.dy)
      ..moveTo(p010.dx, p010.dy)
      ..lineTo(p011.dx, p011.dy)
      ..moveTo(p100.dx, p100.dy)
      ..lineTo(p101.dx, p101.dy)
      ..moveTo(p010.dx, p010.dy)
      ..lineTo(p000.dx, p000.dy)
      ..lineTo(p100.dx, p100.dy);

    canvas.drawPath(frontPath, frontPaint);
    return;
  }

  final leftPath = Path()
    ..moveTo(p000.dx, p000.dy)
    ..lineTo(p010.dx, p010.dy)
    ..lineTo(p011.dx, p011.dy)
    ..lineTo(p001.dx, p001.dy)
    ..close();

  final rightPath = Path()
    ..moveTo(p000.dx, p000.dy)
    ..lineTo(p100.dx, p100.dy)
    ..lineTo(p101.dx, p101.dy)
    ..lineTo(p001.dx, p001.dy)
    ..close();

  final topPath = Path()
    ..moveTo(p001.dx, p001.dy)
    ..lineTo(p101.dx, p101.dy)
    ..lineTo(p111.dx, p111.dy)
    ..lineTo(p011.dx, p011.dy)
    ..close();

  canvas.drawPath(
    leftPath,
    Paint()..color = leftColor ?? const Color(0xFF475569),
  );
  canvas.drawPath(
    rightPath,
    Paint()..color = rightColor ?? const Color(0xFF334155),
  );
  canvas.drawPath(
    topPath,
    Paint()..color = topColor ?? const Color(0xFF64748B),
  );

  if (strokeColor != null) {
    final edgePaint = Paint()
      ..color = strokeColor
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(leftPath, edgePaint);
    canvas.drawPath(rightPath, edgePaint);
    canvas.drawPath(topPath, edgePaint);
  }
}

/// Draws [layers] stacked isometric slabs separating vertically along Z by [explodeProgress].
void drawIsometricExplodedStack(
  Canvas canvas,
  Offset center,
  double width,
  double depth, {
  required int layers,
  required double explodeProgress,
  required List<Color> layerColors,
  Color? strokeColor,
  bool wireframe = false,
  double glowPhase = 0,
}) {
  if (layers <= 0 || width <= 0 || depth <= 0) return;

  final p = easeOutCubic(clamp01(explodeProgress));
  final slabH = math.max(8.0, math.min(width, depth) * 0.16);
  final gap = lerpNum(slabH * 1.02, slabH * 2.45, p);

  final baseOrigin = Offset(
    center.dx - (width - depth) * _cos30 * 0.5,
    center.dy +
        (layers - 1) * gap * 0.5 +
        (width + depth) * _sin30 * 0.5 +
        slabH * 0.5,
  );

  // Subtle orbital halo rings framing the stack.
  final haloBaseColor = layerColors.isNotEmpty
      ? layerColors.first
      : (strokeColor ?? const Color(0xFF38BDF8));
  final haloPulse = 0.5 + 0.5 * math.sin(glowPhase * 2.0 * math.pi);
  final haloRx = math.max(width, depth) * (0.95 + 0.08 * p);
  final haloRy = haloRx * 0.42;

  for (var ring = 0; ring < 2; ring++) {
    final scaleR = 1.0 + ring * 0.18;
    final haloPaint = Paint()
      ..color = haloBaseColor.withValues(
        alpha: (0.14 - ring * 0.05) * (0.6 + 0.4 * haloPulse),
      )
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate((ring == 0 ? -0.14 : 0.18) + glowPhase * 0.12);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset.zero,
        width: haloRx * 2.0 * scaleR,
        height: haloRy * 2.0 * scaleR,
      ),
      haloPaint,
    );
    canvas.restore();
  }

  for (var i = 0; i < layers; i++) {
    final baseColor = layerColors.isNotEmpty
        ? layerColors[i % layerColors.length]
        : const Color(0xFF38BDF8);
    final layerGlow =
        0.5 + 0.5 * math.sin(glowPhase * 2.0 * math.pi + i * 0.85);
    final origin = baseOrigin - Offset(0.0, i * gap);

    if (!wireframe && glowPhase != 0.0) {
      final glowPaint = Paint()
        ..color = baseColor.withValues(alpha: 0.14 + 0.10 * layerGlow)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14.0);
      final glowCenter = origin +
          Offset(
            (width - depth) * _cos30 * 0.5,
            -(width + depth) * _sin30 * 0.5 - slabH * 0.5,
          );
      canvas.drawOval(
        Rect.fromCenter(
          center: glowCenter,
          width: width * 0.9,
          height: depth * 0.46,
        ),
        glowPaint,
      );
    }

    final topColor = Color.lerp(
      baseColor,
      Colors.white,
      0.22 + 0.10 * layerGlow,
    );
    final leftColor = Color.lerp(baseColor, Colors.black, 0.06);
    final rightColor = Color.lerp(baseColor, Colors.black, 0.28);

    drawIsometricBox(
      canvas,
      origin,
      width,
      depth,
      slabH,
      wireframe: wireframe,
      topColor: topColor,
      leftColor: leftColor,
      rightColor: rightColor,
      strokeColor: strokeColor ??
          (wireframe
              ? baseColor
              : Color.lerp(baseColor, Colors.white, 0.35)
                  ?.withValues(alpha: 0.55)),
      strokeWidth: wireframe ? 1.5 : 1.0,
    );
  }
}

/// Draws a 3D DNA double-helix of depth-scaled dots and connecting rungs that
/// morphs smoothly via [tileMorph] (`0..1`) into a tiled diagonal wave field.
void drawHelix3DField(
  Canvas canvas,
  Rect bounds, {
  required double phase,
  required double tileMorph,
  required Color dotColor,
  double scale = 1.0,
}) {
  if (bounds.isEmpty) return;

  final morph = easeInOutQuart(clamp01(tileMorph));
  const rowCount = 18;
  const colCount = 9;
  final helixAmp = math.min(bounds.width * 0.24, 150.0 * scale);
  final rungPaint = Paint()
    ..strokeWidth = math.max(1.0, 1.5 * scale)
    ..strokeCap = StrokeCap.round;
  final dotPaint = Paint()..style = PaintingStyle.fill;

  final rungAlphaFactor = clamp01(1.0 - morph * 1.45);

  for (var r = 0; r < rowCount; r++) {
    final rowFrac = (r + 0.5) / rowCount;
    final theta = r * 0.42 + phase * 2.0 * math.pi;

    final sinA = math.sin(theta);
    final cosA = math.cos(theta);
    final sinB = math.sin(theta + math.pi);
    final cosB = math.cos(theta + math.pi);

    final yBase = bounds.top + rowFrac * bounds.height;
    final strandA = Offset(bounds.center.dx + helixAmp * sinA, yBase + cosA * 5.0 * scale);
    final strandB = Offset(bounds.center.dx + helixAmp * sinB, yBase + cosB * 5.0 * scale);

    if (rungAlphaFactor > 0.01) {
      final avgDepth = clamp01(0.5 + 0.25 * (cosA + cosB));
      rungPaint.color = dotColor.withValues(
        alpha: dotColor.a * 0.26 * rungAlphaFactor * (0.4 + 0.6 * avgDepth),
      );
      canvas.drawLine(strandA, strandB, rungPaint);
    }

    for (var c = 0; c < colCount; c++) {
      final colFrac = c / (colCount - 1);
      final helixPos = Offset.lerp(strandA, strandB, colFrac)!;
      final helixZ = lerpNum(cosA, cosB, colFrac);

      final waveDiag = math.sin(
        (r * 0.46 + c * 0.55) - phase * 2.0 * math.pi,
      );
      final waveCross = math.cos(
        (r * 0.30 - c * 0.40) + phase * 2.0 * math.pi * 0.5,
      );
      final gridX =
          bounds.left + ((c + 0.5) / colCount) * bounds.width + waveCross * 3.0 * scale;
      final gridY =
          bounds.top + rowFrac * bounds.height + waveDiag * 6.0 * scale;
      final gridPos = Offset(gridX, gridY);

      final pos = Offset.lerp(helixPos, gridPos, morph)!;

      final isBackbone = c == 0 || c == colCount - 1;
      final helixDepth = clamp01((helixZ + 1.0) * 0.5);
      final helixRadius =
          (isBackbone ? 5.2 : 2.3) * scale * (0.42 + 0.72 * helixDepth);

      final waveNorm = clamp01(0.5 + 0.35 * waveDiag + 0.15 * waveCross);
      final gridRadius = (2.0 + 3.6 * waveNorm) * scale;

      final dotRadius = lerpNum(helixRadius, gridRadius, morph);
      final helixAlpha = (isBackbone ? 0.92 : 0.45) * (0.32 + 0.68 * helixDepth);
      final gridAlpha = 0.28 + 0.66 * waveNorm;
      final alpha = clamp01(lerpNum(helixAlpha, gridAlpha, morph));

      dotPaint.color = dotColor.withValues(alpha: dotColor.a * alpha);
      canvas.drawCircle(pos, dotRadius, dotPaint);
    }
  }
}

/// Draws a procedural halftone grid of dots rippling with [phase] and optional
/// radial optical bloom around [bloomCenter].
void drawHalftoneWaveMatrix(
  Canvas canvas,
  Rect bounds, {
  required double phase,
  required Color color,
  double cellSize = 18,
  double maxRadius = 6.5,
  Offset? bloomCenter,
  double bloomRadius = 0,
}) {
  if (bounds.isEmpty || cellSize <= 1.0 || maxRadius <= 0.0) return;

  final cols = math.max(1, (bounds.width / cellSize).floor());
  final rows = math.max(1, (bounds.height / cellSize).floor());
  final startX = bounds.center.dx - (cols - 1) * cellSize * 0.5;
  final startY = bounds.center.dy - (rows - 1) * cellSize * 0.5;

  final hasBloom = bloomCenter != null && bloomRadius > 0.0;
  if (hasBloom) {
    final haloPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          color.withValues(alpha: color.a * 0.14),
          color.withValues(alpha: 0.0),
        ],
      ).createShader(
        Rect.fromCircle(center: bloomCenter, radius: bloomRadius),
      );
    canvas.drawCircle(bloomCenter, bloomRadius, haloPaint);
  }

  final dotPaint = Paint()..style = PaintingStyle.fill;

  for (var r = 0; r < rows; r++) {
    final y = startY + r * cellSize;
    for (var c = 0; c < cols; c++) {
      final x = startX + c * cellSize;
      final pos = Offset(x, y);

      final w1 = math.sin((c * 0.36 + r * 0.28) - phase * 2.0 * math.pi);
      final w2 = math.cos((c * 0.20 - r * 0.32) + phase * math.pi);
      final waveNorm = clamp01(0.5 + 0.32 * w1 + 0.18 * w2);

      var bloomBoost = 0.0;
      if (hasBloom) {
        final dist = (pos - bloomCenter).distance;
        final b = clamp01(1.0 - dist / bloomRadius);
        bloomBoost = b * b;
      }

      final intensity = clamp01(waveNorm * 0.72 + bloomBoost * 0.62);
      final dotRadius = maxRadius * (0.14 + 0.86 * intensity);
      final alpha = clamp01(0.20 + 0.64 * intensity + bloomBoost * 0.16);

      dotPaint.color = color.withValues(alpha: color.a * alpha);
      canvas.drawCircle(pos, dotRadius, dotPaint);
    }
  }
}
