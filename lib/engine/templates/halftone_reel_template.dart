import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../forge_3d.dart';
import '../forge_effects_text.dart';
import '../forge_effects_visuals.dart';
import '../forge_grid.dart';
import '../forge_palettes.dart';
import '../forge_physics.dart';
import '../forge_scene_document.dart';
import '../forge_sfx_synth.dart';
import 'template_helpers.dart';

/// Halftone Reel template (`monocromo`, 14.0s):
/// Strict 1-bit monochrome (`#FFFFFF` <-> `#000000`) chronicle with 2-frame
/// polarity strobe flashes:
/// Singularity dot -> 3D Helix morphing to wave field -> Halftone orbital globe ->
/// Retro 1-bit browser streaming to isometric desktop -> Radial circuit flood ->
/// Starfield + closing label + CTA.
abstract final class HalftoneReelTemplate {
  static const double defaultDuration = 14.0;
  static const String defaultPalette = 'monocromo';

  static const Map<String, bool> defaultTextures = {
    'dotGrid': false,
    'gridPulse': false,
    'scanlines': false,
    'filmNoise': false,
    'crtVignette': false,
  };

  static const Map<String, dynamic> defaultData = {
    'openingLabel': '01 // SINGULARITY',
    'chapter1': '02 // SIGNAL FIELD',
    'chapter2': '03 // ORBITAL MESH',
    'chapter3': '04 // PROTOCOL',
    'browserUrl': 'http://mesh.local/v1',
    'closingLabel': 'THE NEXT LAYER.',
    'cta': 'MOTION FORGE',
  };

  static List<ForgeSfxEvent> buildSfxEvents(ForgeSceneDocument scene) {
    return const [
      ForgeSfxEvent(time: 0.15, type: 'relay-tick', gain: 0.60),
      ForgeSfxEvent(time: 2.00, type: 'relay-tick', gain: 0.65),
      ForgeSfxEvent(time: 4.80, type: 'glitch-burst', gain: 0.60),
      ForgeSfxEvent(time: 5.02, type: 'terminal-beep', gain: 0.70),
      ForgeSfxEvent(time: 7.90, type: 'glitch-burst', gain: 0.60),
      ForgeSfxEvent(time: 8.08, type: 'key-click', gain: 0.55),
      ForgeSfxEvent(time: 10.50, type: 'glitch-burst', gain: 0.65),
      ForgeSfxEvent(time: 10.68, type: 'relay-tick', gain: 0.72),
      ForgeSfxEvent(time: 12.65, type: 'terminal-beep', gain: 0.75),
    ];
  }

  static void paint(
    Canvas canvas,
    Size size,
    ForgeGrid grid,
    ForgePalette palette,
    ForgeSceneDocument scene,
    double t,
  ) {
    final data = {...defaultData, ...scene.data};
    final openingLabel = TemplateHelpers.str(
      data,
      'openingLabel',
      '01 // SINGULARITY',
    );
    final chapter1 = TemplateHelpers.str(data, 'chapter1', '02 // SIGNAL FIELD');
    final chapter2 = TemplateHelpers.str(data, 'chapter2', '03 // ORBITAL MESH');
    final chapter3 = TemplateHelpers.str(data, 'chapter3', '04 // PROTOCOL');
    final browserUrl = TemplateHelpers.str(
      data,
      'browserUrl',
      'http://mesh.local/v1',
    );
    final closingLabel = TemplateHelpers.str(
      data,
      'closingLabel',
      'THE NEXT LAYER.',
    );
    final cta = TemplateHelpers.str(data, 'cta', 'MOTION FORGE');

    final isLight = _isLightPolarity(t);
    final bgColor = isLight ? const Color(0xFFFFFFFF) : const Color(0xFF000000);
    final fgColor = isLight ? const Color(0xFF000000) : const Color(0xFFFFFFFF);

    // Pure 1-bit backdrop.
    canvas.drawRect(Offset.zero & size, Paint()..color = bgColor);

    if (t < 2.0) {
      _paintSingularityChapter(
        canvas,
        grid: grid,
        palette: palette,
        t: t,
        fg: fgColor,
        label: openingLabel,
      );
    } else if (t < 5.0) {
      _paintHelixChapter(
        canvas,
        grid: grid,
        palette: palette,
        t: t,
        fg: fgColor,
        label: chapter1,
      );
    } else if (t < 8.0) {
      _paintOrbitalGlobeChapter(
        canvas,
        grid: grid,
        palette: palette,
        t: t,
        fg: fgColor,
        label: chapter2,
      );
    } else if (t < 10.6) {
      _paintBrowserChapter(
        canvas,
        grid: grid,
        palette: palette,
        t: t,
        bg: bgColor,
        fg: fgColor,
        label: chapter3,
        browserUrl: browserUrl,
      );
    } else {
      _paintCircuitClosingChapter(
        canvas,
        grid: grid,
        palette: palette,
        t: t,
        bg: bgColor,
        fg: fgColor,
        closingLabel: closingLabel,
        cta: cta,
      );
    }
  }

  /// Strict 1-bit polarity schedule with 2-frame strobe flashes on chapter flips.
  static bool _isLightPolarity(double t) {
    final strobeToggle = ((t * 30.0).floor() % 2) == 0;
    if (t < 4.80) return true;
    if (t < 5.00) return strobeToggle;
    if (t < 7.90) return false;
    if (t < 8.05) return strobeToggle;
    if (t < 10.50) return true;
    if (t < 10.65) return strobeToggle;
    return false;
  }

  static void _paintChapterEyebrow(
    Canvas canvas, {
    required ForgeGrid grid,
    required ForgePalette palette,
    required Color fg,
    required String label,
    required double progress,
  }) {
    final s = grid.scale;
    final ts = grid.typeScale;
    final pos = Offset(
      grid.colX(0),
      grid.isVertical ? grid.rowY(0.12) : grid.yFrac(0.01),
    );
    drawTypewriter(
      canvas,
      label,
      pos,
      palette.monoStyle(
        fontSize: math.max(13.0, 19.0 * ts),
        fontWeight: FontWeight.w700,
        color: fg,
        letterSpacing: 1.8 * s,
      ),
      progress,
    );
  }

  static void _paintSingularityChapter(
    Canvas canvas, {
    required ForgeGrid grid,
    required ForgePalette palette,
    required double t,
    required Color fg,
    required String label,
  }) {
    final s = grid.scale;
    final safe = grid.safeRect;
    _paintChapterEyebrow(
      canvas,
      grid: grid,
      palette: palette,
      fg: fg,
      label: label,
      progress: subProgress(t, 0.15, 1.05),
    );

    final grow = dampedSettle(subProgress(t, 0.05, 1.15), duration: 1.0, overshoot: 0.08);
    final minDim = math.min(safe.width, safe.height);
    final baseR = minDim * 0.082;
    final breathe = 1.0 + 0.045 * math.sin(t * 4.2);
    final r = math.max(1.0, baseR * grow * breathe);

    canvas.drawCircle(safe.center, r, Paint()..color = fg);

    // Subtle concentric 1-bit pulse ring.
    final ringP = subProgress(t, 0.7, 1.9);
    if (ringP > 0.01 && ringP < 0.99) {
      canvas.drawCircle(
        safe.center,
        baseR + ringP * minDim * 0.16,
        Paint()
          ..color = fg.withValues(alpha: (1.0 - ringP) * 0.55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.0, 1.8 * s),
      );
    }
  }

  static void _paintHelixChapter(
    Canvas canvas, {
    required ForgeGrid grid,
    required ForgePalette palette,
    required double t,
    required Color fg,
    required String label,
  }) {
    final s = grid.scale;
    final safe = grid.safeRect;
    _paintChapterEyebrow(
      canvas,
      grid: grid,
      palette: palette,
      fg: fg,
      label: label,
      progress: subProgress(t, 2.05, 2.75),
    );

    final fullBounds = Rect.fromCenter(
      center: safe.center,
      width: safe.width * (grid.isHorizontal ? 0.76 : 0.88),
      height: safe.height * (grid.isVertical ? 0.68 : 0.74),
    );

    // Smooth collapse back to center singularity dot in the final 0.55s.
    final collapseP = easeInOutQuart(subProgress(t, 4.30, 4.85));
    final activeBounds = Rect.lerp(
      fullBounds,
      Rect.fromCenter(
        center: safe.center,
        width: 24.0 * s,
        height: 24.0 * s,
      ),
      collapseP,
    )!;

    if (collapseP < 0.94) {
      drawHelix3DField(
        canvas,
        activeBounds,
        phase: (t - 2.0) * 0.75,
        tileMorph: subProgress(t, 2.95, 4.15),
        dotColor: fg.withValues(alpha: 1.0 - collapseP * 0.6),
        scale: s * (1.0 - collapseP * 0.45),
      );
    }
    if (collapseP > 0.55) {
      final dotT = subProgress(collapseP, 0.55, 1.0);
      canvas.drawCircle(
        safe.center,
        lerpNum(4.0 * s, 26.0 * s, dotT),
        Paint()..color = fg,
      );
    }
  }

  static void _paintOrbitalGlobeChapter(
    Canvas canvas, {
    required ForgeGrid grid,
    required ForgePalette palette,
    required double t,
    required Color fg,
    required String label,
  }) {
    final s = grid.scale;
    final safe = grid.safeRect;
    _paintChapterEyebrow(
      canvas,
      grid: grid,
      palette: palette,
      fg: fg,
      label: label,
      progress: subProgress(t, 5.05, 5.75),
    );

    final enter = dampedSettle(subProgress(t, 5.02, 5.65), duration: 0.6);
    final radius = math.min(safe.width, safe.height) *
        (grid.isVertical ? 0.29 : 0.31) *
        clamp01(enter);

    drawHalftoneSphere3D(
      canvas,
      safe.center,
      radius,
      rotationY: (t - 5.0) * 1.45,
      tiltX: 0.25,
      dotColor: fg,
      latSteps: 14,
      lonSteps: 28,
      maxDotRadius: math.max(2.5, 4.5 * s),
    );

    // Tilted 1-bit orbital ring + orbiting satellite node.
    const orbitTilt = -0.34;
    final rx = radius * 1.52;
    final ry = radius * 0.46;
    final orbitAngle = (t - 5.0) * 2.4;

    canvas.save();
    canvas.translate(safe.center.dx, safe.center.dy);
    canvas.rotate(orbitTilt);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: rx * 2, height: ry * 2),
      Paint()
        ..color = fg.withValues(alpha: 0.85 * clamp01(enter))
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.2, 1.8 * s),
    );
    final satPos = Offset(math.cos(orbitAngle) * rx, math.sin(orbitAngle) * ry);
    canvas.drawCircle(satPos, math.max(4.0, 6.5 * s), Paint()..color = fg);
    canvas.restore();
  }

  static void _paintBrowserChapter(
    Canvas canvas, {
    required ForgeGrid grid,
    required ForgePalette palette,
    required double t,
    required Color bg,
    required Color fg,
    required String label,
    required String browserUrl,
  }) {
    final s = grid.scale;
    final ts = grid.typeScale;
    final safe = grid.safeRect;

    _paintChapterEyebrow(
      canvas,
      grid: grid,
      palette: palette,
      fg: fg,
      label: label,
      progress: subProgress(t, 8.05, 8.65),
    );

    final pop = easeOutCubic(subProgress(t, 8.05, 8.45));
    final frameW = safe.width * (grid.isHorizontal ? 0.86 : 0.96);
    final frameH = grid.isVertical
        ? grid.hFrac(0.54)
        : (grid.isSquare ? grid.hFrac(0.64) : grid.hFrac(0.70));
    final frameRect = Rect.fromCenter(
      center: Offset(safe.center.dx, safe.center.dy + 12.0 * s),
      width: frameW,
      height: frameH,
    );

    canvas.save();
    canvas.clipRect(
      Rect.fromCenter(
        center: frameRect.center,
        width: frameRect.width * pop + 4.0,
        height: frameRect.height * pop + 4.0,
      ),
    );

    final strokePaint = Paint()
      ..color = fg
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.8, 2.4 * s);

    // Outer 1-bit browser frame.
    canvas.drawRect(frameRect, Paint()..color = bg);
    canvas.drawRect(frameRect, strokePaint);

    final barH = math.max(38.0 * s, frameRect.height * 0.13);
    final barRect = Rect.fromLTWH(frameRect.left, frameRect.top, frameRect.width, barH);
    canvas.drawLine(
      Offset(barRect.left, barRect.bottom),
      Offset(barRect.right, barRect.bottom),
      strokePaint,
    );

    // 3 retro 1-bit window control boxes.
    final ctrlSize = math.min(12.0 * s, barH * 0.34);
    for (var i = 0; i < 3; i++) {
      final ctrlRect = Rect.fromCenter(
        center: Offset(
          barRect.left + 20.0 * s + i * (ctrlSize + 8.0 * s),
          barRect.center.dy,
        ),
        width: ctrlSize,
        height: ctrlSize,
      );
      canvas.drawRect(
        ctrlRect,
        i == 0 ? (Paint()..color = fg) : strokePaint,
      );
    }

    // URL input bar.
    final urlLeft = barRect.left + 20.0 * s + 3 * (ctrlSize + 8.0 * s) + 12.0 * s;
    final urlBox = Rect.fromLTRB(
      urlLeft,
      barRect.top + 7.0 * s,
      barRect.right - 12.0 * s,
      barRect.bottom - 7.0 * s,
    );
    canvas.drawRect(
      urlBox,
      Paint()
        ..color = fg
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.2, 1.6 * s),
    );
    drawTypewriter(
      canvas,
      browserUrl,
      Offset(urlBox.left + 10.0 * s, urlBox.center.dy - 10.0 * ts),
      palette.monoStyle(
        fontSize: math.max(11.0, 15.0 * ts),
        fontWeight: FontWeight.w700,
        color: fg,
      ),
      subProgress(t, 8.18, 9.05),
      maxWidth: math.max(20.0, urlBox.width - 20.0 * s),
    );

    // Viewport: Rotating globe on left -> dot stream -> Isometric desktop on right.
    final viewport = Rect.fromLTRB(
      frameRect.left + 20.0 * s,
      barRect.bottom + 20.0 * s,
      frameRect.right - 20.0 * s,
      frameRect.bottom - 20.0 * s,
    );

    final globeRadius = math.min(viewport.width * 0.16, viewport.height * 0.32);
    final globeCenter = Offset(
      viewport.left + globeRadius * 1.45,
      viewport.center.dy,
    );
    drawHalftoneSphere3D(
      canvas,
      globeCenter,
      globeRadius,
      rotationY: (t - 8.0) * 1.8,
      tiltX: 0.22,
      dotColor: fg,
      latSteps: 10,
      lonSteps: 18,
      maxDotRadius: math.max(2.0, 3.6 * s),
    );

    // Isometric wireframe desktop on right.
    final deskUnit = math.min(viewport.width * 0.14, viewport.height * 0.28);
    final deskOrigin = Offset(
      viewport.right - deskUnit * 1.25,
      viewport.center.dy + deskUnit * 0.45,
    );
    // Desktop base pedestal + monitor + keyboard slab.
    drawIsometricBox(
      canvas,
      deskOrigin + Offset(0.0, deskUnit * 0.36),
      deskUnit * 0.85,
      deskUnit * 0.55,
      deskUnit * 0.14,
      wireframe: true,
      strokeColor: fg,
      strokeWidth: math.max(1.2, 1.7 * s),
    );
    drawIsometricBox(
      canvas,
      deskOrigin,
      deskUnit * 1.0,
      deskUnit * 0.24,
      deskUnit * 0.88,
      wireframe: true,
      strokeColor: fg,
      strokeWidth: math.max(1.4, 2.0 * s),
    );
    drawIsometricBox(
      canvas,
      deskOrigin + Offset(-deskUnit * 0.32, deskUnit * 0.58),
      deskUnit * 0.72,
      deskUnit * 0.28,
      deskUnit * 0.08,
      wireframe: true,
      strokeColor: fg,
      strokeWidth: math.max(1.0, 1.4 * s),
    );

    // Discrete 1-bit dot packet stream from globe to desktop.
    final streamStart = Offset(globeCenter.dx + globeRadius + 16.0 * s, viewport.center.dy);
    final streamEnd = Offset(deskOrigin.dx - deskUnit * 0.95, viewport.center.dy);
    if (streamEnd.dx > streamStart.dx + 12.0 * s) {
      canvas.drawLine(
        streamStart,
        streamEnd,
        Paint()
          ..color = fg.withValues(alpha: 0.35)
          ..strokeWidth = math.max(1.0, 1.5 * s),
      );
      const packetCount = 6;
      for (var i = 0; i < packetCount; i++) {
        final u = (((t - 8.0) * 0.75) + i / packetCount) % 1.0;
        final pos = Offset.lerp(streamStart, streamEnd, u)!;
        final sizeSquare = (i.isEven ? 6.0 : 4.5) * s;
        canvas.drawRect(
          Rect.fromCenter(center: pos, width: sizeSquare, height: sizeSquare),
          Paint()..color = fg,
        );
      }
    }

    canvas.restore();
  }

  static void _paintCircuitClosingChapter(
    Canvas canvas, {
    required ForgeGrid grid,
    required ForgePalette palette,
    required double t,
    required Color bg,
    required Color fg,
    required String closingLabel,
    required String cta,
  }) {
    final s = grid.scale;
    final ts = grid.typeScale;
    final safe = grid.safeRect;

    drawRadialCircuitFlood(
      canvas,
      safe,
      progress: subProgress(t, 10.65, 11.95),
      dissolve: subProgress(t, 12.0, 12.95),
      color: fg,
      cellSize: (grid.isVertical ? 22.0 : 24.0) * s,
    );

    if (t >= 12.35) {
      final closeP = subProgress(t, 12.35, 13.05);
      final closeStyle = palette.headingStyle(
        fontSize: (grid.isVertical ? 64.0 : (grid.isSquare ? 54.0 : 66.0)) * ts,
        fontWeight: FontWeight.w800,
        color: fg,
        height: 1.04,
        letterSpacing: -1.6 * ts,
      );
      final closeTp = TextPainter(
        text: TextSpan(text: closingLabel, style: closeStyle),
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center,
      )..layout(maxWidth: safe.width * 0.9);

      final closePos = Offset(
        safe.center.dx - closeTp.width * 0.5,
        safe.center.dy - closeTp.height * 0.75,
      );
      drawMaskReveal(
        canvas,
        closingLabel,
        closePos,
        closeStyle,
        closeP,
        maxWidth: safe.width * 0.9,
        textAlign: TextAlign.center,
      );

      final ctaP = easeOutCubic(subProgress(t, 12.75, 13.4));
      if (ctaP > 0.02) {
        final ctaTp = TextPainter(
          text: TextSpan(
            text: cta,
            style: palette.monoStyle(
              fontSize: (grid.isVertical ? 22.0 : 20.0) * ts,
              fontWeight: FontWeight.w700,
              color: bg.withValues(alpha: ctaP),
              letterSpacing: 2.2 * ts,
            ),
          ),
          textDirection: TextDirection.ltr,
          maxLines: 1,
        )..layout(maxWidth: safe.width * 0.85);

        final padX = 22.0 * s;
        final padY = 10.0 * s;
        final ctaRect = Rect.fromCenter(
          center: Offset(safe.center.dx, closePos.dy + closeTp.height + 52.0 * s),
          width: ctaTp.width + padX * 2,
          height: ctaTp.height + padY * 2,
        );
        canvas.drawRect(ctaRect, Paint()..color = fg.withValues(alpha: ctaP));
        ctaTp.paint(
          canvas,
          Offset(
            ctaRect.center.dx - ctaTp.width * 0.5,
            ctaRect.center.dy - ctaTp.height * 0.5,
          ),
        );
      }
    }
  }
}
