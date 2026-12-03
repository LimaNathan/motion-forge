import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../forge_3d.dart';
import '../forge_effects_text.dart';
import '../forge_grid.dart';
import '../forge_palettes.dart';
import '../forge_physics.dart';
import '../forge_scene_document.dart';
import '../forge_sfx_synth.dart';
import 'template_helpers.dart';

/// Kinetic Cube template (`acido`, 9.0s):
/// High-contrast duotone Swiss-brutalist poster with giant wordmark, diagonal
/// optical fold, scramble micro-copy, toggle switches, chips, and halftone wave
/// matrix -> 3D perspective `paintCubeTurn3D` -> minimalist monogram + CTA stinger.
abstract final class KineticCubeTemplate {
  static const double defaultDuration = 9.0;
  static const String defaultPalette = 'acido';

  static const Map<String, bool> defaultTextures = {
    'dotGrid': false,
    'gridPulse': false,
    'scanlines': false,
    'filmNoise': false,
    'crtVignette': false,
  };

  static const Map<String, dynamic> defaultData = {
    'wordmark': 'FORGE',
    'monogram': 'F',
    'subtitle': 'KINETIC\nSYSTEMS',
    'editorialCopy':
        'A MODULAR MOTION LANGUAGE BUILT FOR HIGH-CONTRAST 3D STORYTELLING.',
    'chips': ['3D', 'GRID', 'SPRING'],
    'cta': 'MOTION FORGE',
  };

  static List<ForgeSfxEvent> buildSfxEvents(ForgeSceneDocument scene) {
    return const [
      ForgeSfxEvent(time: 0.15, type: 'relay-tick', gain: 0.60),
      ForgeSfxEvent(time: 0.85, type: 'key-click', gain: 0.50),
      ForgeSfxEvent(time: 1.45, type: 'key-click', gain: 0.50),
      ForgeSfxEvent(time: 2.15, type: 'key-click', gain: 0.45),
      ForgeSfxEvent(time: 4.60, type: 'relay-tick', gain: 0.72),
      ForgeSfxEvent(time: 5.85, type: 'terminal-beep', gain: 0.72),
      ForgeSfxEvent(time: 7.05, type: 'relay-tick', gain: 0.65),
      ForgeSfxEvent(time: 7.45, type: 'key-click', gain: 0.45),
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
    final wordmark = TemplateHelpers.str(data, 'wordmark', 'FORGE');
    final monogram = TemplateHelpers.str(data, 'monogram', 'F');
    final subtitle = TemplateHelpers.str(data, 'subtitle', 'KINETIC\nSYSTEMS');
    final editorialCopy = TemplateHelpers.str(
      data,
      'editorialCopy',
      'A MODULAR MOTION LANGUAGE BUILT FOR HIGH-CONTRAST 3D STORYTELLING.',
    );
    final chips = TemplateHelpers.strList(
      data,
      'chips',
      const ['3D', 'GRID', 'SPRING'],
    );
    final cta = TemplateHelpers.str(data, 'cta', 'MOTION FORGE');

    final fullRect = Offset.zero & size;

    if (t < 4.6) {
      _paintPosterFace(
        canvas,
        fullRect,
        grid: grid,
        palette: palette,
        t: t,
        wordmark: wordmark,
        subtitle: subtitle,
        editorialCopy: editorialCopy,
        chips: chips,
      );
      return;
    }

    if (t < 7.0) {
      // Dark studio void behind the rotating 3D cube edges.
      canvas.drawRect(
        fullRect,
        Paint()..color = Color.lerp(palette.bg, const Color(0xFF000000), 0.88)!,
      );
      final turnProgress = easeInOutQuart(subProgress(t, 4.6, 7.0));
      paintCubeTurn3D(
        canvas,
        fullRect,
        progress: turnProgress,
        perspective: 0.0010,
        paintFront: (c, rect) => _paintPosterFace(
          c,
          rect,
          grid: grid,
          palette: palette,
          t: t,
          wordmark: wordmark,
          subtitle: subtitle,
          editorialCopy: editorialCopy,
          chips: chips,
        ),
        paintSide: (c, rect) => _paintStingerFace(
          c,
          rect,
          grid: grid,
          palette: palette,
          t: t,
          monogram: monogram,
          cta: cta,
          revealProgress: subProgress(t, 5.4, 6.7),
        ),
      );
      return;
    }

    _paintStingerFace(
      canvas,
      fullRect,
      grid: grid,
      palette: palette,
      t: t,
      monogram: monogram,
      cta: cta,
      revealProgress: 1.0,
    );
  }

  static void _paintPosterFace(
    Canvas canvas,
    Rect rect, {
    required ForgeGrid grid,
    required ForgePalette palette,
    required double t,
    required String wordmark,
    required String subtitle,
    required String editorialCopy,
    required List<String> chips,
  }) {
    final s = grid.scale;
    final ts = grid.typeScale;
    final bg = palette.bg;
    final ink = palette.fg;

    canvas.drawRect(rect, Paint()..color = bg);

    final safe = grid.safeRect;
    final borderPaint = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.5, 2.0 * s);

    // Swiss-brutalist top metadata bar.
    final headerH = (grid.isVertical ? 34.0 : 30.0) * s;
    final headerRect = Rect.fromLTWH(safe.left, safe.top, safe.width, headerH);
    _paintMetaRow(
      canvas,
      headerRect,
      ink: ink,
      palette: palette,
      scale: s,
      leftText: 'MF // 01',
      rightText: 'DUOTONE 3D',
    );

    // Top giant wordmark zone with diagonal optical gradient fold accent.
    final wordmarkTop = headerRect.bottom + 14.0 * s;
    final wordmarkHeight = grid.isVertical
        ? grid.hFrac(0.24)
        : (grid.isSquare ? grid.hFrac(0.28) : grid.hFrac(0.30));
    final wordmarkRect = Rect.fromLTWH(
      safe.left,
      wordmarkTop,
      safe.width,
      wordmarkHeight,
    );

    _drawOpticalFoldBand(
      canvas,
      wordmarkRect,
      bg: bg,
      ink: ink,
      phase: t * 0.28,
      scale: s,
    );

    final targetWordmarkSize =
        (grid.isVertical ? 225.0 : (grid.isSquare ? 188.0 : 210.0)) * ts;
    final wordmarkStyle = _fitSingleLineStyle(
      wordmark.toUpperCase(),
      palette.headingStyle(
        fontSize: targetWordmarkSize,
        fontWeight: FontWeight.w900,
        color: ink,
        height: 0.92,
        letterSpacing: -4.5 * ts,
      ),
      maxWidth: wordmarkRect.width,
    );
    final wordmarkTp = TextPainter(
      text: TextSpan(text: wordmark.toUpperCase(), style: wordmarkStyle),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: wordmarkRect.width);
    final wordmarkPos = Offset(
      wordmarkRect.left,
      wordmarkRect.center.dy - wordmarkTp.height * 0.52,
    );
    drawMaskReveal(
      canvas,
      wordmark.toUpperCase(),
      wordmarkPos,
      wordmarkStyle,
      subProgress(t, 0.05, 0.72),
      maxWidth: wordmarkRect.width,
    );

    // Structural horizontal divider rule.
    final bodyTop = wordmarkRect.bottom + 14.0 * s;
    canvas.drawLine(
      Offset(safe.left, bodyTop),
      Offset(safe.right, bodyTop),
      borderPaint,
    );

    final bodyRect = Rect.fromLTRB(
      safe.left,
      bodyTop + 20.0 * s,
      safe.right,
      safe.bottom,
    );

    final colGap = 24.0 * s;
    final leftFrac = grid.isVertical ? 0.53 : (grid.isSquare ? 0.50 : 0.46);
    final leftW = (bodyRect.width - colGap) * leftFrac;
    final leftRect = Rect.fromLTWH(
      bodyRect.left,
      bodyRect.top,
      leftW,
      bodyRect.height,
    );
    final rightRect = Rect.fromLTWH(
      leftRect.right + colGap,
      bodyRect.top,
      bodyRect.width - leftW - colGap,
      bodyRect.height,
    );

    // Center vertical architectural divider.
    final divX = leftRect.right + colGap * 0.5;
    canvas.drawLine(
      Offset(divX, bodyTop),
      Offset(divX, safe.bottom),
      Paint()
        ..color = ink.withValues(alpha: 0.35)
        ..strokeWidth = math.max(1.0, 1.4 * s),
    );

    // Left Column: Subtitle + Scramble Micro-copy + Toggles + Pill Chips.
    _paintLeftColumn(
      canvas,
      leftRect,
      palette: palette,
      bg: bg,
      ink: ink,
      scale: s,
      typeScale: ts,
      t: t,
      subtitle: subtitle,
      editorialCopy: editorialCopy,
      chips: chips,
    );

    // Right Column: Framed Halftone Wave Matrix.
    _paintRightHalftoneColumn(
      canvas,
      rightRect,
      grid: grid,
      palette: palette,
      ink: ink,
      scale: s,
      t: t,
    );
  }

  static void _paintLeftColumn(
    Canvas canvas,
    Rect rect, {
    required ForgePalette palette,
    required Color bg,
    required Color ink,
    required double scale,
    required double typeScale,
    required double t,
    required String subtitle,
    required String editorialCopy,
    required List<String> chips,
  }) {
    final subFontSize = math.min(rect.height * 0.14, 46.0 * typeScale);
    final subStyle = palette.headingStyle(
      fontSize: subFontSize,
      fontWeight: FontWeight.w800,
      color: ink,
      height: 0.98,
      letterSpacing: -1.2 * typeScale,
    );
    final subBounds = drawMaskReveal(
      canvas,
      subtitle.toUpperCase(),
      rect.topLeft,
      subStyle,
      subProgress(t, 0.28, 0.90),
      maxWidth: rect.width,
    );

    // Editorial scramble micro-copy.
    final copyTop = subBounds.bottom + 18.0 * scale;
    final copyStyle = palette.monoStyle(
      fontSize: math.min(18.0 * typeScale, rect.width * 0.046),
      fontWeight: FontWeight.w600,
      color: ink,
      height: 1.32,
      letterSpacing: 0.4 * typeScale,
    );
    final copyBounds = drawScrambleDecode(
      canvas,
      editorialCopy.toUpperCase(),
      Offset(rect.left, copyTop),
      copyStyle,
      subProgress(t, 0.55, 1.95),
      seed: 108,
      maxWidth: rect.width,
      scrambleColor: ink.withValues(alpha: 0.48),
    );

    // Technical ON/OFF toggle switches.
    final toggleTop = math.min(
      copyBounds.bottom + 26.0 * scale,
      rect.bottom - 140.0 * scale,
    );
    final toggleH = math.min(34.0 * scale, rect.height * 0.085);
    final toggleGap = 12.0 * scale;

    final toggle1P = clamp01(
      dampedSettle(subProgress(t, 0.85, 1.35), duration: 0.5, overshoot: 0.08),
    );
    final toggle2P = clamp01(
      dampedSettle(subProgress(t, 1.45, 1.95), duration: 0.5, overshoot: 0.08),
    );

    _drawBrutalistToggle(
      canvas,
      Rect.fromLTWH(rect.left, toggleTop, rect.width, toggleH),
      label: 'PERSPECTIVE 3D',
      onProgress: toggle1P,
      bg: bg,
      ink: ink,
      palette: palette,
      scale: scale,
    );
    _drawBrutalistToggle(
      canvas,
      Rect.fromLTWH(rect.left, toggleTop + toggleH + toggleGap, rect.width, toggleH),
      label: 'OPTICAL HALFTONE',
      onProgress: toggle2P,
      bg: bg,
      ink: ink,
      palette: palette,
      scale: scale,
    );

    // Bottom pill chips.
    final chipTop = math.max(
      toggleTop + (toggleH + toggleGap) * 2 + 18.0 * scale,
      rect.bottom - 42.0 * scale,
    );
    var chipX = rect.left;
    final chipH = math.min(34.0 * scale, math.max(22.0 * scale, rect.bottom - chipTop));
    final activeIdx = ((t * 1.4).floor()) % math.max(1, chips.length);

    for (var i = 0; i < chips.length; i++) {
      final pop = staggerCascade(
        i,
        math.max(0.0, t - 1.95),
        step: 0.14,
        duration: 0.42,
      ).clamp(0.0, 1.0);
      if (pop <= 0.02) continue;

      final label = chips[i].toUpperCase();
      final isInverted = i == activeIdx;
      final tp = TextPainter(
        text: TextSpan(
          text: label,
          style: palette.monoStyle(
            fontSize: math.max(11.0, 14.0 * scale),
            fontWeight: FontWeight.w700,
            color: (isInverted ? bg : ink).withValues(alpha: pop),
            letterSpacing: 1.0 * scale,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();

      final padX = 14.0 * scale;
      final chipW = tp.width + padX * 2;
      if (chipX + chipW > rect.right + 1.0) break;

      final chipRect = Rect.fromLTWH(
        chipX,
        chipTop + (1.0 - pop) * 10.0 * scale,
        chipW,
        chipH,
      );
      final rrect = RRect.fromRectAndRadius(
        chipRect,
        Radius.circular(chipH * 0.5),
      );
      if (isInverted) {
        canvas.drawRRect(rrect, Paint()..color = ink.withValues(alpha: pop));
      }
      canvas.drawRRect(
        rrect,
        Paint()
          ..color = ink.withValues(alpha: pop)
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.2, 1.8 * scale),
      );
      tp.paint(
        canvas,
        Offset(chipRect.left + padX, chipRect.center.dy - tp.height * 0.5),
      );

      chipX += chipW + 10.0 * scale;
    }
  }

  static void _paintRightHalftoneColumn(
    Canvas canvas,
    Rect rect, {
    required ForgeGrid grid,
    required ForgePalette palette,
    required Color ink,
    required double scale,
    required double t,
  }) {
    if (rect.isEmpty) return;

    canvas.drawRect(
      rect,
      Paint()
        ..color = ink.withValues(alpha: 0.25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.0, 1.4 * scale),
    );
    grid.drawCrosshairCorners(
      canvas,
      rect,
      18.0 * scale,
      ink,
      math.max(1.5, 2.2 * scale),
    );

    final inner = rect.deflate(14.0 * scale);
    final introP = easeOutCubic(subProgress(t, 0.2, 1.1));
    if (introP > 0.01 && !inner.isEmpty) {
      final bloomAngle = t * 1.15;
      final bloomCenter = Offset(
        inner.center.dx + math.cos(bloomAngle) * inner.width * 0.26,
        inner.center.dy + math.sin(bloomAngle * 0.85) * inner.height * 0.26,
      );
      final cell = (grid.isVertical ? 20.0 : 22.0) * scale;
      drawHalftoneWaveMatrix(
        canvas,
        inner,
        phase: t * 0.85,
        color: ink.withValues(alpha: introP),
        cellSize: cell,
        maxRadius: cell * 0.38 * introP,
        bloomCenter: bloomCenter,
        bloomRadius: math.min(inner.width, inner.height) * 0.52,
      );
    }

    // Corner index tag inside matrix frame.
    final tagTp = TextPainter(
      text: TextSpan(
        text: 'WAVE // MATRIX',
        style: palette.monoStyle(
          fontSize: math.max(10.0, 13.0 * scale),
          fontWeight: FontWeight.w700,
          color: ink,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final pillRect = Rect.fromLTWH(
      rect.left + 10.0 * scale,
      rect.bottom - tagTp.height - 16.0 * scale,
      tagTp.width + 14.0 * scale,
      tagTp.height + 6.0 * scale,
    );
    canvas.drawRect(pillRect, Paint()..color = palette.bg);
    canvas.drawRect(
      pillRect,
      Paint()
        ..color = ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.0, 1.4 * scale),
    );
    tagTp.paint(
      canvas,
      Offset(pillRect.left + 7.0 * scale, pillRect.top + 3.0 * scale),
    );
  }

  static void _paintStingerFace(
    Canvas canvas,
    Rect rect, {
    required ForgeGrid grid,
    required ForgePalette palette,
    required double t,
    required String monogram,
    required String cta,
    required double revealProgress,
  }) {
    final s = grid.scale;
    final ts = grid.typeScale;
    final bg = palette.bg;
    final ink = palette.fg;

    canvas.drawRect(rect, Paint()..color = bg);

    final safe = grid.safeRect;
    grid.drawCrosshairCorners(
      canvas,
      safe,
      24.0 * s,
      ink.withValues(alpha: 0.7),
      math.max(1.5, 2.0 * s),
    );

    final monoBoxSize =
        math.min(safe.width, safe.height) * (grid.isVertical ? 0.50 : 0.56);
    final monoRect = Rect.fromCenter(
      center: Offset(safe.center.dx, safe.center.dy - 36.0 * s),
      width: monoBoxSize,
      height: monoBoxSize,
    );

    _drawOpticalFoldBand(
      canvas,
      monoRect,
      bg: bg,
      ink: ink,
      phase: t * 0.35 + 0.4,
      scale: s,
    );

    final settle = dampedSettle(
      clamp01(revealProgress),
      duration: 0.75,
      overshoot: 0.05,
    );
    final monoSize = monoBoxSize * 0.88;
    final monoStyle = _fitSingleLineStyle(
      monogram.toUpperCase(),
      palette.headingStyle(
        fontSize: monoSize,
        fontWeight: FontWeight.w900,
        color: ink.withValues(alpha: clamp01(settle * 1.4)),
        height: 0.9,
        letterSpacing: -4.0 * ts,
      ),
      maxWidth: monoRect.width * 0.92,
    );
    final monoTp = TextPainter(
      text: TextSpan(text: monogram.toUpperCase(), style: monoStyle),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    monoTp.paint(
      canvas,
      Offset(
        monoRect.center.dx - monoTp.width * 0.5,
        monoRect.center.dy - monoTp.height * 0.5 + (1.0 - settle) * 18.0 * s,
      ),
    );

    // Crisp CTA tag underneath.
    final ctaP = clamp01(subProgress(t, 7.15, 7.85));
    final ctaAlpha = t < 7.0 ? clamp01(revealProgress) : ctaP;
    if (ctaAlpha > 0.02) {
      final ctaTp = TextPainter(
        text: TextSpan(
          text: cta.toUpperCase(),
          style: palette.monoStyle(
            fontSize: (grid.isVertical ? 26.0 : 24.0) * ts,
            fontWeight: FontWeight.w700,
            color: bg.withValues(alpha: ctaAlpha),
            letterSpacing: 2.6 * ts,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout(maxWidth: safe.width * 0.85);

      final padX = 24.0 * s;
      final padY = 11.0 * s;
      final tagRect = Rect.fromCenter(
        center: Offset(safe.center.dx, monoRect.bottom + 54.0 * s),
        width: ctaTp.width + padX * 2,
        height: ctaTp.height + padY * 2,
      );
      canvas.drawRect(tagRect, Paint()..color = ink.withValues(alpha: ctaAlpha));
      ctaTp.paint(
        canvas,
        Offset(
          tagRect.center.dx - ctaTp.width * 0.5,
          tagRect.center.dy - ctaTp.height * 0.5,
        ),
      );
    }
  }

  static void _drawOpticalFoldBand(
    Canvas canvas,
    Rect bounds, {
    required Color bg,
    required Color ink,
    required double phase,
    required double scale,
  }) {
    if (bounds.isEmpty) return;

    final sweep = 0.5 + 0.14 * math.sin(phase * math.pi);
    final foldRect = Rect.fromLTWH(
      bounds.left + bounds.width * 0.06,
      bounds.top + bounds.height * 0.08,
      bounds.width * 0.88,
      bounds.height * 0.84,
    );

    canvas.save();
    canvas.clipRect(foldRect);

    final gradPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment(-1.0, -0.6),
        end: Alignment(1.0, 0.85),
        colors: [
          bg,
          Color.lerp(bg, ink, 0.30)!,
          Color.lerp(bg, ink, 0.54)!,
          bg,
        ],
        stops: [
          0.0,
          (sweep - 0.16).clamp(0.05, 0.9),
          sweep.clamp(0.1, 0.94),
          (sweep + 0.02).clamp(0.15, 1.0),
        ],
      ).createShader(foldRect);
    canvas.drawRect(foldRect, gradPaint);

    // Crisp diagonal crease edge.
    final creaseTop = Offset(
      foldRect.left + foldRect.width * (sweep - 0.06),
      foldRect.top,
    );
    final creaseBottom = Offset(
      foldRect.left + foldRect.width * (sweep + 0.14),
      foldRect.bottom,
    );
    canvas.drawLine(
      creaseTop,
      creaseBottom,
      Paint()
        ..color = ink.withValues(alpha: 0.42)
        ..strokeWidth = math.max(1.2, 1.8 * scale),
    );
    canvas.restore();
  }

  static void _drawBrutalistToggle(
    Canvas canvas,
    Rect rect, {
    required String label,
    required double onProgress,
    required Color bg,
    required Color ink,
    required ForgePalette palette,
    required double scale,
  }) {
    final p = clamp01(onProgress);
    final isOn = p >= 0.5;
    final stateText = isOn ? 'ON' : 'OFF';

    final switchW = math.min(rect.height * 1.9, 64.0 * scale);
    final switchRect = Rect.fromLTWH(
      rect.right - switchW,
      rect.top,
      switchW,
      rect.height,
    );
    final switchRRect = RRect.fromRectAndRadius(
      switchRect,
      Radius.circular(rect.height * 0.5),
    );

    canvas.drawRRect(
      switchRRect,
      Paint()..color = Color.lerp(bg, ink, p)!,
    );
    canvas.drawRRect(
      switchRRect,
      Paint()
        ..color = ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.2, 1.8 * scale),
    );

    final thumbPad = 4.0 * scale;
    final thumbR = math.max(4.0, (rect.height - thumbPad * 2) * 0.5);
    final thumbX = lerpNum(
      switchRect.left + thumbPad + thumbR,
      switchRect.right - thumbPad - thumbR,
      p,
    );
    canvas.drawCircle(
      Offset(thumbX, switchRect.center.dy),
      thumbR,
      Paint()..color = Color.lerp(ink, bg, p)!,
    );

    final tp = TextPainter(
      text: TextSpan(
        text: '$label  [$stateText]',
        style: palette.monoStyle(
          fontSize: math.max(10.0, 13.5 * scale),
          fontWeight: FontWeight.w700,
          color: ink,
          letterSpacing: 0.5 * scale,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: math.max(10.0, switchRect.left - rect.left - 10.0 * scale));
    tp.paint(
      canvas,
      Offset(rect.left, rect.center.dy - tp.height * 0.5),
    );
  }

  static void _paintMetaRow(
    Canvas canvas,
    Rect rect, {
    required Color ink,
    required ForgePalette palette,
    required double scale,
    required String leftText,
    required String rightText,
  }) {
    final style = palette.monoStyle(
      fontSize: math.max(10.0, 13.5 * scale),
      fontWeight: FontWeight.w700,
      color: ink,
      letterSpacing: 1.4 * scale,
    );
    final leftTp = TextPainter(
      text: TextSpan(text: leftText, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final rightTp = TextPainter(
      text: TextSpan(text: rightText, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();

    leftTp.paint(
      canvas,
      Offset(rect.left, rect.center.dy - leftTp.height * 0.5),
    );
    rightTp.paint(
      canvas,
      Offset(rect.right - rightTp.width, rect.center.dy - rightTp.height * 0.5),
    );
    canvas.drawLine(
      Offset(rect.left, rect.bottom),
      Offset(rect.right, rect.bottom),
      Paint()
        ..color = ink
        ..strokeWidth = math.max(1.2, 1.8 * scale),
    );
  }

  static TextStyle _fitSingleLineStyle(
    String text,
    TextStyle style, {
    required double maxWidth,
  }) {
    final probe = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    if (probe.width <= maxWidth || probe.width <= 0.0) return style;
    final ratio = (maxWidth / probe.width).clamp(0.25, 1.0);
    return style.copyWith(
      fontSize: (style.fontSize ?? 48.0) * ratio,
      letterSpacing: (style.letterSpacing ?? 0.0) * ratio,
    );
  }
}
