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
import '../forge_transitions.dart';
import 'template_helpers.dart';

/// Iso Edge template (`fosforo`, 14.0s):
/// 3D Halftone Sphere hero -> Progressive reading manifesto over drifting marquee ->
/// 3D Exploded Isometric Stack with leader callouts, ECG + spectrum telemetry,
/// and mini terminal -> Wireframe isometric mesh with pulsing data packets + CTA.
abstract final class IsoEdgeTemplate {
  static const double defaultDuration = 14.0;
  static const String defaultPalette = 'fosforo';

  static const Map<String, bool> defaultTextures = {
    'dotGrid': true,
    'gridPulse': true,
    'scanlines': false,
    'filmNoise': false,
    'crtVignette': true,
  };

  static const Map<String, dynamic> defaultData = {
    'headline': 'Build software that works at the edge',
    'highlightWord': 'edge',
    'manifesto':
        '75% of real-time data is created at the edge. Process it locally with zero cloud latency.',
    'layers': ['Titanium Shell', 'Edge Engine', 'Sensor Array', 'Local Vault'],
    'command': r'$ edge-node start --mesh',
    'output': '✓ 4 peers synced · 0.8ms p99',
    'closing': 'Think Local-First.',
    'cta': 'Deploy Now →',
  };

  static List<ForgeSfxEvent> buildSfxEvents(ForgeSceneDocument scene) {
    return const [
      ForgeSfxEvent(time: 0.15, type: 'relay-tick', gain: 0.60),
      ForgeSfxEvent(time: 1.45, type: 'key-click', gain: 0.45),
      ForgeSfxEvent(time: 3.20, type: 'relay-tick', gain: 0.65),
      ForgeSfxEvent(time: 5.80, type: 'relay-tick', gain: 0.70),
      ForgeSfxEvent(time: 6.75, type: 'key-click', gain: 0.45),
      ForgeSfxEvent(time: 7.45, type: 'key-click', gain: 0.50),
      ForgeSfxEvent(time: 9.05, type: 'terminal-beep', gain: 0.75),
      ForgeSfxEvent(time: 10.50, type: 'relay-tick', gain: 0.68),
      ForgeSfxEvent(time: 11.75, type: 'terminal-beep', gain: 0.75),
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
    final headline = TemplateHelpers.str(
      data,
      'headline',
      'Build software that works at the edge',
    );
    final highlightWord = TemplateHelpers.str(data, 'highlightWord', 'edge');
    final manifesto = TemplateHelpers.str(
      data,
      'manifesto',
      '75% of real-time data is created at the edge. Process it locally with zero cloud latency.',
    );
    final layers = TemplateHelpers.strList(
      data,
      'layers',
      const ['Titanium Shell', 'Edge Engine', 'Sensor Array', 'Local Vault'],
    );
    final command = TemplateHelpers.str(
      data,
      'command',
      r'$ edge-node start --mesh',
    );
    final output = TemplateHelpers.str(
      data,
      'output',
      '✓ 4 peers synced · 0.8ms p99',
    );
    final closing = TemplateHelpers.str(data, 'closing', 'Think Local-First.');
    final cta = TemplateHelpers.str(data, 'cta', 'Deploy Now →');

    final s = grid.scale;
    grid.drawOverlay(canvas, palette, opacity: 0.5);

    grid.drawMonoTag(
      canvas,
      '[ EDGE // ARCHITECTURE ]',
      Offset(grid.colX(0), grid.isVertical ? grid.rowY(0.12) : grid.yFrac(0.01)),
      palette,
      subProgress(t, 0.0, 0.55),
      s,
    );

    if (t < 3.25) {
      _paintHeroSphereAct(
        canvas,
        grid: grid,
        palette: palette,
        t: t,
        headline: headline,
        highlightWord: highlightWord,
        cta: cta,
      );
    } else if (t < 5.85) {
      _paintManifestoAct(
        canvas,
        size,
        grid: grid,
        palette: palette,
        t: t,
        manifesto: manifesto,
      );
    } else if (t < 10.55) {
      _paintExplodedStackAct(
        canvas,
        grid: grid,
        palette: palette,
        t: t,
        layers: layers,
        command: command,
        output: output,
      );
    } else {
      _paintMeshClosingAct(
        canvas,
        grid: grid,
        palette: palette,
        t: t,
        closing: closing,
        cta: cta,
      );
    }

    // Crisp transition overlays between acts.
    if (t >= 3.02 && t <= 3.42) {
      drawForgeTransition(
        canvas,
        size,
        subProgress(t, 3.02, 3.42),
        'scan-wipe',
        palette,
        scale: s,
      );
    } else if (t >= 5.62 && t <= 6.02) {
      drawForgeTransition(
        canvas,
        size,
        subProgress(t, 5.62, 6.02),
        'terminal-clear',
        palette,
        scale: s,
      );
    } else if (t >= 10.32 && t <= 10.72) {
      drawForgeTransition(
        canvas,
        size,
        subProgress(t, 10.32, 10.72),
        'scan-wipe',
        palette,
        scale: s,
      );
    }
  }

  static void _paintHeroSphereAct(
    Canvas canvas, {
    required ForgeGrid grid,
    required ForgePalette palette,
    required double t,
    required String headline,
    required String highlightWord,
    required String cta,
  }) {
    final s = grid.scale;
    final ts = grid.typeScale;
    final safe = grid.safeRect;

    final enter = dampedSettle(subProgress(t, 0.05, 0.95), duration: 0.9);
    final sphereR = grid.isVertical
        ? math.min(safe.width * 0.28, 225.0 * s)
        : (grid.isSquare
            ? math.min(safe.height * 0.25, 195.0 * s)
            : math.min(safe.height * 0.34, 240.0 * s));

    final sphereCenter = grid.isHorizontal
        ? Offset(grid.colX(9) + grid.colW(3) * 0.5, safe.center.dy)
        : Offset(
            safe.center.dx,
            grid.isVertical ? grid.yFrac(0.28) : grid.yFrac(0.30),
          );

    // Subtle orbital halo framing the halftone globe.
    canvas.save();
    canvas.translate(sphereCenter.dx, sphereCenter.dy);
    canvas.rotate(-0.24 + t * 0.14);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset.zero,
        width: sphereR * 2.48 * enter,
        height: sphereR * 0.88 * enter,
      ),
      Paint()
        ..color = palette.accent.withValues(alpha: 0.26 * clamp01(enter))
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.2, 1.5 * s),
    );
    canvas.restore();

    drawHalftoneSphere3D(
      canvas,
      sphereCenter,
      sphereR * clamp01(enter),
      rotationY: t * 1.15,
      tiltX: 0.28,
      dotColor: palette.fg,
      accentColor: palette.accent,
      accentSplit: 0.24,
      latSteps: 14,
      lonSteps: 26,
      maxDotRadius: math.max(2.6, 4.4 * s),
    );

    final textLeft = safe.left;
    final textWidth = grid.isHorizontal ? grid.colW(6) : safe.width;
    final headlineTop = grid.isHorizontal
        ? grid.yFrac(0.22)
        : (grid.isVertical ? grid.yFrac(0.54) : grid.yFrac(0.56));

    final headStyle = palette.headingStyle(
      fontSize: (grid.isVertical ? 68.0 : (grid.isSquare ? 54.0 : 64.0)) * ts,
      fontWeight: FontWeight.w700,
      color: palette.fg,
      height: 1.06,
      letterSpacing: -1.6 * ts,
    );

    final headP = easeOutCubic(subProgress(t, 0.25, 1.05));
    final headTp = _layoutHighlightedHeadline(
      headline,
      highlightWord,
      headStyle,
      palette.accent,
      maxWidth: textWidth,
      textAlign: grid.isHorizontal ? TextAlign.left : TextAlign.center,
    );

    final headPos = Offset(
      grid.isHorizontal ? textLeft : safe.center.dx - headTp.width * 0.5,
      headlineTop + (1.0 - headP) * 24.0 * s,
    );
    canvas.save();
    canvas.clipRect(
      Rect.fromLTWH(
        textLeft - 8.0 * s,
        headlineTop - 6.0 * s,
        textWidth + 16.0 * s,
        headTp.height + 16.0 * s,
      ),
    );
    headTp.paint(canvas, headPos);
    canvas.restore();

    // Accent CTA pill.
    final pillP = clamp01(
      dampedSettle(subProgress(t, 1.15, 1.85), duration: 0.6, overshoot: 0.07),
    );
    if (pillP > 0.02) {
      final pillCenter = grid.isHorizontal
          ? Offset(textLeft + 120.0 * s, headlineTop + headTp.height + 58.0 * s)
          : Offset(safe.center.dx, headlineTop + headTp.height + 54.0 * s);
      _drawAccentPill(
        canvas,
        center: pillCenter,
        label: cta,
        palette: palette,
        scale: s,
        typeScale: ts,
        alpha: clamp01(pillP),
        alignLeft: grid.isHorizontal,
        leftX: textLeft,
      );
    }
  }

  static void _paintManifestoAct(
    Canvas canvas,
    Size size, {
    required ForgeGrid grid,
    required ForgePalette palette,
    required double t,
    required String manifesto,
  }) {
    final s = grid.scale;
    final ts = grid.typeScale;
    final safe = grid.safeRect;

    // Subtle moving typographic marquee lines in the background.
    const marqueeLine =
        'EDGE COMPUTE // LOCAL VAULT // ZERO LATENCY // MESH SYNC // ';
    final marqueeStyle = palette.monoStyle(
      fontSize: 22.0 * ts,
      fontWeight: FontWeight.w700,
      color: palette.fg.withValues(alpha: 0.065),
      letterSpacing: 3.0 * ts,
    );
    final rowCount = grid.isVertical ? 7 : 5;
    for (var i = 0; i < rowCount; i++) {
      final dir = i.isEven ? 1.0 : -1.0;
      final shift = ((t - 3.2) * 75.0 * s * dir + i * 140.0 * s) % (620.0 * s);
      final tp = TextPainter(
        text: TextSpan(text: marqueeLine * 3, style: marqueeStyle),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      final y = safe.top + ((i + 0.5) / rowCount) * safe.height - tp.height * 0.5;
      canvas.save();
      canvas.clipRect(Offset.zero & size);
      tp.paint(canvas, Offset(-420.0 * s + shift, y));
      canvas.restore();
    }

    final textBox = grid.clampRectToSafe(
      Rect.fromCenter(
        center: safe.center,
        width: grid.isHorizontal ? safe.width * 0.86 : safe.width * 0.94,
        height: safe.height * 0.72,
      ),
    );

    drawProgressiveReadingText(
      canvas,
      textBox,
      text: manifesto,
      progress: subProgress(t, 3.35, 5.45),
      style: palette.headingStyle(
        fontSize: (grid.isVertical ? 54.0 : (grid.isSquare ? 46.0 : 56.0)) * ts,
        fontWeight: FontWeight.w700,
        color: palette.fg,
        height: 1.18,
        letterSpacing: -1.1 * ts,
      ),
      dimColor: palette.muted.withValues(alpha: 0.36),
      align: TextAlign.center,
    );
  }

  static void _paintExplodedStackAct(
    Canvas canvas, {
    required ForgeGrid grid,
    required ForgePalette palette,
    required double t,
    required List<String> layers,
    required String command,
    required String output,
  }) {
    final s = grid.scale;
    final ts = grid.typeScale;
    final safe = grid.safeRect;

    final Rect stackZone;
    final Rect telemetryZone;
    final Rect terminalZone;

    if (grid.isHorizontal) {
      stackZone = Rect.fromLTWH(
        safe.left,
        grid.yFrac(0.10),
        grid.colW(6),
        grid.hFrac(0.84),
      );
      telemetryZone = Rect.fromLTWH(
        grid.colX(6),
        grid.yFrac(0.10),
        grid.colW(6),
        grid.hFrac(0.38),
      );
      terminalZone = Rect.fromLTWH(
        grid.colX(6),
        grid.yFrac(0.53),
        grid.colW(6),
        grid.hFrac(0.41),
      );
    } else if (grid.isSquare) {
      stackZone = Rect.fromLTWH(
        safe.left,
        grid.yFrac(0.08),
        grid.colW(4),
        grid.hFrac(0.86),
      );
      telemetryZone = Rect.fromLTWH(
        grid.colX(4),
        grid.yFrac(0.08),
        grid.colW(4),
        grid.hFrac(0.38),
      );
      terminalZone = Rect.fromLTWH(
        grid.colX(4),
        grid.yFrac(0.51),
        grid.colW(4),
        grid.hFrac(0.43),
      );
    } else {
      stackZone = Rect.fromLTWH(
        safe.left,
        grid.yFrac(0.08),
        safe.width,
        grid.hFrac(0.41),
      );
      telemetryZone = Rect.fromLTWH(
        safe.left,
        grid.yFrac(0.52),
        safe.width,
        grid.hFrac(0.19),
      );
      terminalZone = Rect.fromLTWH(
        safe.left,
        grid.yFrac(0.74),
        safe.width,
        grid.hFrac(0.24),
      );
    }

    // 3D Exploded Isometric Stack.
    final layerCount = math.max(1, math.min(5, layers.length));
    final explodeP = subProgress(t, 5.95, 7.25);
    final stackWidth = grid.isVertical
        ? math.min(stackZone.width * 0.28, 220.0 * s)
        : (grid.isSquare
            ? math.min(stackZone.width * 0.38, 155.0 * s)
            : math.min(stackZone.width * 0.28, 210.0 * s));
    final stackDepth = stackWidth * 0.92;
    final stackCenter = Offset(
      stackZone.left + stackWidth * 1.05,
      stackZone.center.dy,
    );

    final layerColors = <Color>[
      palette.muted,
      Color.lerp(palette.muted, palette.accent, 0.45)!,
      palette.accent,
      Color.lerp(palette.accent, palette.fg, 0.55)!,
    ];

    drawIsometricExplodedStack(
      canvas,
      stackCenter,
      stackWidth,
      stackDepth,
      layers: layerCount,
      explodeProgress: explodeP,
      layerColors: layerColors,
      glowPhase: (t - 5.8) * 0.45,
    );

    // Callout labels connected by hairline leader lines.
    final slabH = math.max(8.0, math.min(stackWidth, stackDepth) * 0.16);
    final easedExplode = easeOutCubic(clamp01(explodeP));
    final gap = lerpNum(slabH * 1.02, slabH * 2.45, easedExplode);
    final labelStartX = math.min(
      stackZone.right - 135.0 * s,
      stackCenter.dx + stackWidth * 1.15,
    );

    for (var i = 0; i < layerCount; i++) {
      final calloutT = staggerCascade(
        i,
        math.max(0.0, t - 6.35),
        step: 0.14,
        duration: 0.45,
      ).clamp(0.0, 1.0);
      if (calloutT <= 0.02) continue;

      // Layers in drawIsometricExplodedStack render bottom (0) to top (layerCount-1).
      final labelText = layers[layerCount - 1 - i];
      final layerY = stackCenter.dy +
          ((layerCount - 1) * 0.5 - i) * gap;
      final anchor = Offset(stackCenter.dx + stackWidth * 0.62, layerY);
      final elbow = Offset(labelStartX - 18.0 * s, layerY);
      final lineEnd = Offset(labelStartX - 6.0 * s, layerY);

      final linePaint = Paint()
        ..color = palette.accent.withValues(alpha: 0.72 * calloutT)
        ..strokeWidth = math.max(1.0, 1.4 * s);
      canvas.drawCircle(
        anchor,
        3.2 * s * calloutT,
        Paint()..color = palette.accent.withValues(alpha: calloutT),
      );
      canvas.drawLine(anchor, Offset.lerp(anchor, elbow, calloutT)!, linePaint);
      canvas.drawLine(elbow, Offset.lerp(elbow, lineEnd, calloutT)!, linePaint);

      final tp = TextPainter(
        text: TextSpan(
          text: labelText,
          style: palette.monoStyle(
            fontSize: math.max(11.0, (grid.isSquare ? 13.5 : 16.0) * ts),
            fontWeight: FontWeight.w600,
            color: palette.fg.withValues(alpha: calloutT),
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: math.max(40.0, stackZone.right - labelStartX));
      tp.paint(
        canvas,
        Offset(labelStartX, layerY - tp.height * 0.5),
      );
    }

    // Telemetry box: ECG waveform + Spectrum analyzer bars.
    TemplateHelpers.drawTerminalFrame(
      canvas,
      telemetryZone,
      palette,
      s,
      title: 'telemetry — live stream',
    );
    final telInner = Rect.fromLTRB(
      telemetryZone.left + 14.0 * s,
      telemetryZone.top + 48.0 * s,
      telemetryZone.right - 14.0 * s,
      telemetryZone.bottom - 12.0 * s,
    );
    final ecgRect = Rect.fromLTWH(
      telInner.left,
      telInner.top,
      telInner.width * 0.52,
      telInner.height,
    );
    final specRect = Rect.fromLTWH(
      ecgRect.right + 14.0 * s,
      telInner.top,
      telInner.width * 0.48 - 14.0 * s,
      telInner.height,
    );

    drawEcgWaveform(
      canvas,
      ecgRect,
      progress: subProgress(t, 6.2, 8.2),
      pulsePhase: (t - 6.0) * 1.15,
      color: palette.accent,
      strokeWidth: math.max(1.8, 2.4 * s),
    );
    drawSpectrumBars(
      canvas,
      specRect,
      progress: subProgress(t, 6.35, 8.0),
      phase: (t - 6.0) * 0.9,
      startColor: palette.accent,
      endColor: palette.fg,
      barCount: grid.isSquare ? 14 : 20,
    );

    // Mini Terminal box: command + output.
    TemplateHelpers.drawTerminalFrame(
      canvas,
      terminalZone,
      palette,
      s,
      title: 'edge-daemon',
    );
    final termMonoSize = (grid.isVertical ? 22.0 : (grid.isSquare ? 17.5 : 21.0)) * ts;
    final cmdPos = Offset(
      terminalZone.left + 16.0 * s,
      terminalZone.top + 54.0 * s,
    );
    final cmdBounds = drawTypewriter(
      canvas,
      command,
      cmdPos,
      palette.monoStyle(fontSize: termMonoSize, color: palette.fg),
      subProgress(t, 7.25, 8.55),
      maxWidth: terminalZone.width - 32.0 * s,
      showCaret: t < 8.75,
      caretColor: palette.accent,
      t: t,
    );
    if (t >= 8.7) {
      drawTypewriter(
        canvas,
        output,
        Offset(cmdPos.dx, cmdBounds.bottom + 14.0 * s),
        palette.monoStyle(
          fontSize: termMonoSize,
          fontWeight: FontWeight.w600,
          color: palette.accent,
        ),
        subProgress(t, 8.75, 9.65),
        maxWidth: terminalZone.width - 32.0 * s,
        showCaret: true,
        caretColor: palette.accent,
        t: t,
      );
    }
  }

  static void _paintMeshClosingAct(
    Canvas canvas, {
    required ForgeGrid grid,
    required ForgePalette palette,
    required double t,
    required String closing,
    required String cta,
  }) {
    final s = grid.scale;
    final ts = grid.typeScale;
    final safe = grid.safeRect;

    final meshRect = grid.isHorizontal
        ? Rect.fromLTWH(safe.left, grid.yFrac(0.14), grid.colW(6), grid.hFrac(0.76))
        : Rect.fromLTWH(
            safe.left,
            grid.yFrac(0.08),
            safe.width,
            grid.isVertical ? grid.hFrac(0.46) : grid.hFrac(0.50),
          );

    final nodeReveal = easeOutCubic(subProgress(t, 10.6, 11.45));
    final nodeW = math.min(meshRect.width, meshRect.height) * 0.14;
    final nodeH = nodeW * 0.78;

    // 4-node isometric diamond constellation.
    final c = meshRect.center;
    final dx = meshRect.width * 0.27;
    final dy = meshRect.height * 0.26;
    final nodes = <Offset>[
      c + Offset(0.0, -dy), // top
      c + Offset(dx, 0.0), // right
      c + Offset(0.0, dy), // bottom
      c + Offset(-dx, 0.0), // left
      c, // hub
    ];

    const edges = <(int, int)>[
      (0, 1),
      (1, 2),
      (2, 3),
      (3, 0),
      (0, 4),
      (1, 4),
      (2, 4),
      (3, 4),
    ];

    // Mesh link lines + glowing traveling data pulse packets.
    final linkPaint = Paint()
      ..color = palette.accent.withValues(alpha: 0.34 * nodeReveal)
      ..strokeWidth = math.max(1.2, 1.6 * s);
    for (var i = 0; i < edges.length; i++) {
      final (aIdx, bIdx) = edges[i];
      final a = nodes[aIdx] - Offset(0.0, nodeH * 0.5);
      final b = nodes[bIdx] - Offset(0.0, nodeH * 0.5);
      canvas.drawLine(a, b, linkPaint);

      if (nodeReveal > 0.35) {
        final packetT = ((t - 10.6) * 0.85 + i * 0.23) % 1.0;
        final pos = Offset.lerp(a, b, packetT)!;
        canvas.drawCircle(
          pos,
          8.0 * s,
          Paint()
            ..color = palette.accent.withValues(alpha: 0.38 * nodeReveal)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, 5.0 * s),
        );
        canvas.drawCircle(
          pos,
          3.4 * s,
          Paint()..color = palette.fg.withValues(alpha: nodeReveal),
        );
      }
    }

    for (var i = 0; i < nodes.length; i++) {
      final isHub = i == 4;
      final nScale = nodeReveal;
      if (nScale <= 0.05) continue;
      drawIsometricBox(
        canvas,
        nodes[i],
        nodeW * nScale * (isHub ? 1.18 : 1.0),
        nodeW * nScale * (isHub ? 1.18 : 1.0),
        nodeH * nScale * (isHub ? 1.18 : 1.0),
        wireframe: true,
        strokeColor: (isHub ? palette.accent : palette.fg)
            .withValues(alpha: 0.92 * nodeReveal),
        strokeWidth: math.max(1.2, (isHub ? 2.0 : 1.5) * s),
      );
    }

    // Closing headline + CTA pill.
    final closeLeft = grid.isHorizontal ? grid.colX(6) : safe.left;
    final closeW = grid.isHorizontal ? grid.colW(6) : safe.width;
    final closeTop = grid.isHorizontal
        ? grid.yFrac(0.32)
        : (grid.isVertical ? grid.yFrac(0.60) : grid.yFrac(0.62));

    final closeStyle = palette.headingStyle(
      fontSize: (grid.isVertical ? 66.0 : (grid.isSquare ? 52.0 : 64.0)) * ts,
      fontWeight: FontWeight.w700,
      color: palette.fg,
      height: 1.05,
      letterSpacing: -1.5 * ts,
    );

    final closeBounds = drawMaskReveal(
      canvas,
      closing,
      Offset(closeLeft, closeTop),
      closeStyle,
      subProgress(t, 10.95, 11.7),
      maxWidth: closeW,
      textAlign: grid.isHorizontal ? TextAlign.left : TextAlign.center,
    );

    final ctaP = clamp01(
      dampedSettle(subProgress(t, 11.55, 12.25), duration: 0.6, overshoot: 0.07),
    );
    if (ctaP > 0.02) {
      _drawAccentPill(
        canvas,
        center: Offset(
          grid.isHorizontal ? closeLeft + 120.0 * s : safe.center.dx,
          closeBounds.bottom + 54.0 * s,
        ),
        label: cta,
        palette: palette,
        scale: s,
        typeScale: ts,
        alpha: clamp01(ctaP),
        alignLeft: grid.isHorizontal,
        leftX: closeLeft,
      );
    }
  }

  static TextPainter _layoutHighlightedHeadline(
    String headline,
    String highlightWord,
    TextStyle baseStyle,
    Color highlightColor, {
    required double maxWidth,
    required TextAlign textAlign,
  }) {
    final lowerHead = headline.toLowerCase();
    final lowerWord = highlightWord.toLowerCase();
    final idx = lowerWord.isEmpty ? -1 : lowerHead.indexOf(lowerWord);

    final spans = <InlineSpan>[];
    if (idx < 0) {
      spans.add(TextSpan(text: headline, style: baseStyle));
    } else {
      if (idx > 0) {
        spans.add(TextSpan(text: headline.substring(0, idx), style: baseStyle));
      }
      spans.add(
        TextSpan(
          text: headline.substring(idx, idx + highlightWord.length),
          style: baseStyle.copyWith(color: highlightColor),
        ),
      );
      final tailStart = idx + highlightWord.length;
      if (tailStart < headline.length) {
        spans.add(TextSpan(text: headline.substring(tailStart), style: baseStyle));
      }
    }

    return TextPainter(
      text: TextSpan(children: spans, style: baseStyle),
      textDirection: TextDirection.ltr,
      textAlign: textAlign,
    )..layout(maxWidth: maxWidth);
  }

  static void _drawAccentPill(
    Canvas canvas, {
    required Offset center,
    required String label,
    required ForgePalette palette,
    required double scale,
    required double typeScale,
    required double alpha,
    required bool alignLeft,
    required double leftX,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: label,
        style: palette.monoStyle(
          fontSize: math.max(14.0, 20.0 * typeScale),
          fontWeight: FontWeight.w700,
          color: palette.bg.withValues(alpha: alpha),
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();

    final padX = 24.0 * scale;
    final padY = 12.0 * scale;
    final pillW = tp.width + padX * 2;
    final pillH = tp.height + padY * 2;
    final pillRect = alignLeft
        ? Rect.fromLTWH(leftX, center.dy - pillH * 0.5, pillW, pillH)
        : Rect.fromCenter(center: center, width: pillW, height: pillH);
    final rrect = RRect.fromRectAndRadius(
      pillRect,
      Radius.circular(pillH * 0.5),
    );

    canvas.drawRRect(
      rrect,
      Paint()
        ..color = palette.accent.withValues(alpha: 0.25 * alpha)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 12.0 * scale),
    );
    canvas.drawRRect(
      rrect,
      Paint()..color = palette.accent.withValues(alpha: alpha),
    );
    tp.paint(
      canvas,
      Offset(
        pillRect.center.dx - tp.width * 0.5,
        pillRect.center.dy - tp.height * 0.5,
      ),
    );
  }
}
