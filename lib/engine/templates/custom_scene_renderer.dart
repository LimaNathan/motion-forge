import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../forge_3d.dart';
import '../forge_camera.dart';
import '../forge_effects_code.dart';
import '../forge_effects_data.dart';
import '../forge_effects_text.dart';
import '../forge_effects_visuals.dart';
import '../forge_grid.dart';
import '../forge_palettes.dart';
import '../forge_physics.dart';
import '../forge_scene_document.dart';
import '../forge_sfx_synth.dart';
import '../forge_transitions.dart';
import 'template_helpers.dart';

/// Renders declarative `template == 'custom'` scenes defined via `blocks[]`.
abstract final class CustomSceneRenderer {
  static const double defaultDuration = 10.0;
  static const String defaultPalette = 'fosforo';

  static List<ForgeSfxEvent> buildSfxEvents(ForgeSceneDocument scene) {
    final events = <ForgeSfxEvent>[];
    for (final block in scene.blocks) {
      if (block.sfx != null && block.sfx!.isNotEmpty) {
        events.add(ForgeSfxEvent(time: block.start, type: block.sfx!, gain: 0.65));
      }
    }
    return events;
  }

  static void paint(
    Canvas canvas,
    Size size,
    ForgeGrid grid,
    ForgePalette palette,
    ForgeSceneDocument scene,
    double t,
  ) {
    grid.drawOverlay(canvas, palette, opacity: 0.6);

    final blocks = scene.blocks.isNotEmpty
        ? scene.blocks
        : ForgeSceneDocument.forTemplate('custom').blocks;

    final s = grid.scale;
    final ts = grid.typeScale;

    for (final block in blocks) {
      if (t < block.start || t > block.end) continue;
      final localP = subProgress(
        t,
        block.start,
        block.start + (block.end - block.start).clamp(0.35, 1.4),
      );

      final rawCol = (block.payload['col'] as num?)?.toInt();
      final rawSpan = (block.payload['colSpan'] as num?)?.toInt();
      final col = (rawCol ?? 0).clamp(0, grid.columns - 1);
      final colSpan = (rawSpan ?? (grid.columns - col)).clamp(1, grid.columns - col);
      final blockLeft = grid.colX(col);
      final blockWidth = grid.colW(colSpan);

      final rawYFrac = (block.payload['yFrac'] as num?)?.toDouble();
      final row = (block.payload['row'] as num?)?.toDouble() ?? 1.5;
      final rawY = rawYFrac != null
          ? grid.yFrac(rawYFrac)
          : (grid.isVertical
              ? grid.rowY(row)
              : grid.yFrac((row / 12.0).clamp(0.0, 0.92)));
      final clampedY = rawY
          .clamp(
            grid.safeRect.top,
            math.max(grid.safeRect.top, grid.safeRect.bottom - 36 * s),
          )
          .toDouble();
      final pos = Offset(blockLeft, clampedY);

      canvas.save();
      if (block.camera != null && block.camera != 'none') {
        final focusRect = grid.clampRectToSafe(
          Rect.fromLTWH(
            blockLeft,
            pos.dy,
            blockWidth,
            grid.isVertical ? grid.rowHeight * 2.2 : grid.hFrac(0.28),
          ),
        );
        applyForgeCamera(
          canvas,
          size,
          t,
          ForgeCameraSpec(
            type: block.camera!,
            strength: 0.75,
            progress: localP,
            focusRect: focusRect,
          ),
        );
      }

      switch (block.kind) {
        case 'tag':
          grid.drawMonoTag(
            canvas,
            TemplateHelpers.str(block.payload, 'label', '[ CUSTOM ]'),
            pos,
            palette,
            localP,
            s,
          );
        case 'title':
          final text = TemplateHelpers.str(block.payload, 'text', 'Motion Forge');
          final style = palette.headingStyle(fontSize: 64 * ts, color: palette.fg);
          _paintTextEffect(canvas, text, pos, style, block.effect, localP, blockWidth, t, palette);
        case 'terminal':
          final panelHeight = grid.isVertical ? grid.rowHeight * 2.3 : grid.hFrac(0.28);
          final panel = grid.clampRectToSafe(
            Rect.fromLTWH(blockLeft, pos.dy, blockWidth, panelHeight),
          );
          TemplateHelpers.drawTerminalFrame(
            canvas,
            panel,
            palette,
            s,
            title: TemplateHelpers.str(block.payload, 'title', 'terminal'),
          );
          final cmd = TemplateHelpers.str(block.payload, 'command', r'$ forge');
          final out = TemplateHelpers.str(block.payload, 'output', '');
          drawTypewriter(
            canvas,
            cmd,
            Offset(panel.left + 20 * s, panel.top + 52 * s),
            palette.monoStyle(fontSize: 22 * ts, color: palette.fg),
            subProgress(localP, 0.0, 0.7),
            maxWidth: math.max(40.0, panel.width - 40 * s),
            showCaret: true,
            caretColor: palette.accent,
            t: t,
          );
          if (out.isNotEmpty && localP > 0.6) {
            drawMaskReveal(
              canvas,
              out,
              Offset(panel.left + 20 * s, panel.top + 102 * s),
              palette.monoStyle(fontSize: 20 * ts, color: palette.accent),
              subProgress(localP, 0.6, 1.0),
              maxWidth: math.max(40.0, panel.width - 40 * s),
            );
          }
        case 'diff':
          final minus = TemplateHelpers.strList(block.payload, 'minus', const []);
          final plus = TemplateHelpers.strList(block.payload, 'plus', const []);
          final total = math.max(1, minus.length + plus.length);
          final availH = math.max(40.0 * s, grid.safeRect.bottom - pos.dy);
          final lineH = grid.isVertical
              ? 52 * s
              : math.min(48 * s, availH / total);
          var idx = 0;
          for (final m in minus) {
            drawDiffLineIn(
              canvas,
              '-',
              m,
              Offset(blockLeft, pos.dy + idx * lineH),
              blockWidth,
              lineH,
              palette.monoStyle(fontSize: 20 * ts),
              palette,
              localP,
              strikeOut: true,
            );
            idx++;
          }
          for (final pLine in plus) {
            drawDiffLineIn(
              canvas,
              '+',
              pLine,
              Offset(blockLeft, pos.dy + idx * lineH),
              blockWidth,
              lineH,
              palette.monoStyle(fontSize: 20 * ts),
              palette,
              localP,
            );
            idx++;
          }
        case 'code':
          final lines = TemplateHelpers.strList(
            block.payload,
            'lines',
            const ['const forge = true;'],
          );
          final availH = math.max(36.0 * s, grid.safeRect.bottom - pos.dy);
          final lineH = grid.isVertical
              ? 44 * s
              : math.min(42 * s, availH / math.max(1, lines.length));
          drawSyntaxFade(
            canvas,
            lines,
            pos,
            blockWidth,
            lineH,
            palette.monoStyle(fontSize: 20 * ts),
            palette,
            localP,
            highlightLine: block.payload['highlightLine'] as int?,
          );
        case 'metric':
          final label = TemplateHelpers.str(block.payload, 'label', 'METRIC');
          final fromV = TemplateHelpers.numVal(block.payload, 'from', 100);
          final toV = TemplateHelpers.numVal(block.payload, 'to', 10);
          final suffix = TemplateHelpers.str(block.payload, 'suffix', '');
          drawMaskReveal(
            canvas,
            label,
            pos,
            palette.monoStyle(fontSize: 22 * ts, color: palette.muted),
            localP,
            maxWidth: blockWidth,
          );
          drawOdometer(
            canvas,
            fromV,
            toV,
            Offset(blockLeft, pos.dy + 32 * s),
            palette.headingStyle(fontSize: 88 * ts, color: palette.accent),
            localP,
            suffix: suffix,
            maxWidth: blockWidth,
          );
        case 'bars':
          final raw = TemplateHelpers.mapList(block.payload, 'items');
          final items = raw
              .map(
                (m) => ForgeBarItem(
                  label: (m['label'] as String?) ?? 'Item',
                  value: (m['value'] as num?)?.toDouble() ?? 50,
                  valueText: m['valueText'] as String?,
                ),
              )
              .toList();
          final barsRect = grid.clampRectToSafe(
            Rect.fromLTWH(
              blockLeft,
              pos.dy,
              blockWidth,
              grid.isVertical ? grid.rowHeight * 2.5 : grid.hFrac(0.30),
            ),
          );
          drawBarRace(
            canvas,
            barsRect,
            items,
            palette,
            localP,
            s,
          );
        case 'badge':
          drawDeltaBadge(
            canvas,
            TemplateHelpers.str(block.payload, 'label', 'OK'),
            pos,
            palette,
            localP,
            s,
            isPositive: (block.payload['positive'] as bool?) ?? true,
          );
        case 'cta':
          final text = TemplateHelpers.str(block.payload, 'text', '> _');
          drawTypewriter(
            canvas,
            text,
            pos,
            palette.monoStyle(
              fontSize: 26 * ts,
              fontWeight: FontWeight.w700,
              color: palette.accent,
            ),
            localP,
            maxWidth: blockWidth,
            showCaret: true,
            caretColor: palette.accent,
            t: t,
          );
        case 'line-chart':
          _paintLineChartBlock(
            canvas,
            grid: grid,
            palette: palette,
            payload: block.payload,
            blockLeft: blockLeft,
            blockWidth: blockWidth,
            topY: pos.dy,
            localP: localP,
            scale: s,
          );
        case 'donut':
          _paintDonutBlock(
            canvas,
            grid: grid,
            palette: palette,
            payload: block.payload,
            blockLeft: blockLeft,
            blockWidth: blockWidth,
            topY: pos.dy,
            localP: localP,
            scale: s,
          );
        case 'halftone-sphere':
          _paintHalftoneSphereBlock(
            canvas,
            grid: grid,
            palette: palette,
            payload: block.payload,
            blockLeft: blockLeft,
            blockWidth: blockWidth,
            topY: pos.dy,
            localP: localP,
            elapsed: t - block.start,
            scale: s,
          );
        case 'iso-stack':
          _paintIsoStackBlock(
            canvas,
            grid: grid,
            palette: palette,
            payload: block.payload,
            blockLeft: blockLeft,
            blockWidth: blockWidth,
            topY: pos.dy,
            localP: localP,
            elapsed: t - block.start,
            scale: s,
            typeScale: ts,
          );
        case 'glass-card':
          _paintGlassCardBlock(
            canvas,
            grid: grid,
            palette: palette,
            payload: block.payload,
            blockLeft: blockLeft,
            blockWidth: blockWidth,
            topY: pos.dy,
            localP: localP,
            scale: s,
            typeScale: ts,
          );
      }

      canvas.restore();

      if (block.transition != null && block.transition!.isNotEmpty) {
        final transP = subProgress(t, block.start, block.end);
        drawForgeTransition(
          canvas,
          size,
          transP,
          block.transition!,
          palette,
          scale: s,
        );
      }
    }
  }

  static void _paintTextEffect(
    Canvas canvas,
    String text,
    Offset pos,
    TextStyle style,
    String? effect,
    double p,
    double maxWidth,
    double t,
    ForgePalette palette,
  ) {
    switch (effect) {
      case 'charStagger':
        drawCharStagger(canvas, text, pos, style, p, maxWidth: maxWidth);
      case 'typewriter':
        drawTypewriter(
          canvas,
          text,
          pos,
          style,
          p,
          maxWidth: maxWidth,
          showCaret: true,
          caretColor: palette.accent,
          t: t,
        );
      case 'scrambleDecode':
        drawScrambleDecode(canvas, text, pos, style, p, maxWidth: maxWidth);
      case 'trackingCollapse':
        drawTrackingCollapse(canvas, text, pos, style, p, maxWidth: maxWidth);
      case 'highlightSweep':
        drawHighlightSweep(
          canvas,
          text,
          pos,
          style,
          p,
          palette.accent,
          maxWidth: maxWidth,
          textColorOnHighlight: palette.bg,
        );
      case 'maskReveal':
      default:
        drawMaskReveal(canvas, text, pos, style, p, maxWidth: maxWidth);
    }
  }

  static void _paintLineChartBlock(
    Canvas canvas, {
    required ForgeGrid grid,
    required ForgePalette palette,
    required Map<String, dynamic> payload,
    required double blockLeft,
    required double blockWidth,
    required double topY,
    required double localP,
    required double scale,
  }) {
    final rawValues = payload['values'];
    final parsed = rawValues is List
        ? rawValues.whereType<num>().map((n) => n.toDouble()).toList()
        : const <double>[];
    final values = parsed.isNotEmpty
        ? parsed
        : const <double>[24, 38, 32, 56, 48, 72];
    final labels = TemplateHelpers.strList(
      payload,
      'labels',
      List<String>.generate(values.length, (i) => 'T${i + 1}'),
    );
    final highlightIndex = TemplateHelpers.intVal(
      payload,
      'highlightIndex',
      values.length - 1,
    ).clamp(0, values.length - 1);
    final tooltipValue = TemplateHelpers.str(
      payload,
      'tooltipValue',
      values[highlightIndex].toStringAsFixed(0),
    );
    final tooltipBadge = TemplateHelpers.str(payload, 'tooltipBadge', '');
    final tooltipSub = TemplateHelpers.str(payload, 'tooltipSub', '');

    final chartRect = grid.clampRectToSafe(
      Rect.fromLTWH(
        blockLeft,
        topY,
        blockWidth,
        grid.isVertical ? grid.rowHeight * 2.8 : grid.hFrac(0.34),
      ),
    );
    drawLineChartWithTooltip(
      canvas,
      chartRect,
      values: values,
      labels: labels,
      progress: localP,
      highlightIndex: highlightIndex,
      tooltipValue: tooltipValue,
      tooltipBadge: tooltipBadge,
      tooltipSub: tooltipSub,
      palette: palette,
      scale: scale,
    );
  }

  static void _paintDonutBlock(
    Canvas canvas, {
    required ForgeGrid grid,
    required ForgePalette palette,
    required Map<String, dynamic> payload,
    required double blockLeft,
    required double blockWidth,
    required double topY,
    required double localP,
    required double scale,
  }) {
    final rawSlices = TemplateHelpers.mapList(payload, 'slices');
    final fallbackColors = [
      palette.accent,
      palette.fg,
      palette.muted,
      palette.error,
    ];
    final slices = <(String, double, Color)>[];
    for (var i = 0; i < rawSlices.length; i++) {
      final m = rawSlices[i];
      final label = (m['label'] as String?) ?? 'Item ${i + 1}';
      final value = (m['value'] as num?)?.toDouble() ?? 25.0;
      final fallbackColor = fallbackColors[i % fallbackColors.length];
      final rawColor = m['color'];
      final color = rawColor is String
          ? parseHexColor(rawColor, fallbackColor)
          : (rawColor is int ? Color(rawColor) : fallbackColor);
      slices.add((label, value, color));
    }
    if (slices.isEmpty) {
      slices.addAll([
        ('Core', 55.0, palette.accent),
        ('Edge', 30.0, palette.fg),
        ('Cache', 15.0, palette.muted),
      ]);
    }

    final donutRect = grid.clampRectToSafe(
      Rect.fromLTWH(
        blockLeft,
        topY,
        blockWidth,
        grid.isVertical ? grid.rowHeight * 2.8 : grid.hFrac(0.36),
      ),
    );
    drawDonutChart(
      canvas,
      donutRect,
      slices: slices,
      progress: localP,
      centerValue: TemplateHelpers.str(payload, 'centerValue', '100%'),
      centerLabel: TemplateHelpers.str(payload, 'centerLabel', 'TOTAL'),
      palette: palette,
      scale: scale,
    );
  }

  static void _paintHalftoneSphereBlock(
    Canvas canvas, {
    required ForgeGrid grid,
    required ForgePalette palette,
    required Map<String, dynamic> payload,
    required double blockLeft,
    required double blockWidth,
    required double topY,
    required double localP,
    required double elapsed,
    required double scale,
  }) {
    final sphereRect = grid.clampRectToSafe(
      Rect.fromLTWH(
        blockLeft,
        topY,
        blockWidth,
        grid.isVertical ? grid.rowHeight * 3.0 : grid.hFrac(0.38),
      ),
    );
    final tiltX = TemplateHelpers.numVal(payload, 'tiltX', 0.28);
    final speed = TemplateHelpers.numVal(payload, 'speed', 0.9);
    final radius =
        math.min(sphereRect.width, sphereRect.height) *
        0.42 *
        easeOutCubic(clamp01(localP));

    drawHalftoneSphere3D(
      canvas,
      sphereRect.center,
      radius,
      rotationY: elapsed * speed,
      tiltX: tiltX,
      dotColor: palette.fg,
      accentColor: palette.accent,
      maxDotRadius: 4.2 * scale,
    );
  }

  static void _paintIsoStackBlock(
    Canvas canvas, {
    required ForgeGrid grid,
    required ForgePalette palette,
    required Map<String, dynamic> payload,
    required double blockLeft,
    required double blockWidth,
    required double topY,
    required double localP,
    required double elapsed,
    required double scale,
    required double typeScale,
  }) {
    final rawLayers = payload['layers'];
    var layerLabels = const <String>[];
    var layerCount = 4;
    if (rawLayers is num) {
      layerCount = rawLayers.toInt().clamp(1, 6);
    } else if (rawLayers is List) {
      layerLabels = rawLayers.whereType<String>().toList();
      if (layerLabels.isNotEmpty) {
        layerCount = math.max(1, math.min(6, layerLabels.length));
      }
    }
    final wireframe = (payload['wireframe'] as bool?) ?? false;

    final stackRect = grid.clampRectToSafe(
      Rect.fromLTWH(
        blockLeft,
        topY,
        blockWidth,
        grid.isVertical ? grid.rowHeight * 3.2 : grid.hFrac(0.42),
      ),
    );
    final stackWidth = math.min(
      stackRect.width * (layerLabels.isNotEmpty ? 0.28 : 0.36),
      190.0 * scale,
    );
    final stackDepth = stackWidth * 0.92;
    final stackCenter = Offset(
      layerLabels.isNotEmpty
          ? stackRect.left + stackWidth * 1.05
          : stackRect.center.dx,
      stackRect.center.dy,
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
      explodeProgress: localP,
      layerColors: layerColors,
      wireframe: wireframe,
      glowPhase: elapsed * 0.45,
    );

    if (layerLabels.isNotEmpty) {
      final slabH = math.max(8.0, math.min(stackWidth, stackDepth) * 0.16);
      final gap = lerpNum(slabH * 1.02, slabH * 2.45, easeOutCubic(clamp01(localP)));
      final labelStartX = math.min(
        stackRect.right - 120.0 * scale,
        stackCenter.dx + stackWidth * 1.12,
      );
      for (var i = 0; i < layerCount; i++) {
        final calloutT = staggerCascade(
          i,
          localP,
          step: 0.12,
          duration: 0.45,
        ).clamp(0.0, 1.0);
        if (calloutT <= 0.02) continue;
        final labelText = layerLabels[layerCount - 1 - i];
        final layerY = stackCenter.dy + ((layerCount - 1) * 0.5 - i) * gap;
        final anchor = Offset(stackCenter.dx + stackWidth * 0.62, layerY);
        final lineEnd = Offset(labelStartX - 6.0 * scale, layerY);
        canvas.drawLine(
          anchor,
          Offset.lerp(anchor, lineEnd, calloutT)!,
          Paint()
            ..color = palette.accent.withValues(alpha: 0.72 * calloutT)
            ..strokeWidth = math.max(1.0, 1.3 * scale),
        );
        final tp = TextPainter(
          text: TextSpan(
            text: labelText,
            style: palette.monoStyle(
              fontSize: math.max(11.0, 15.0 * typeScale),
              fontWeight: FontWeight.w600,
              color: palette.fg.withValues(alpha: calloutT),
            ),
          ),
          textDirection: TextDirection.ltr,
          maxLines: 1,
          ellipsis: '…',
        )..layout(maxWidth: math.max(40.0, stackRect.right - labelStartX));
        tp.paint(canvas, Offset(labelStartX, layerY - tp.height * 0.5));
      }
    }
  }

  static void _paintGlassCardBlock(
    Canvas canvas, {
    required ForgeGrid grid,
    required ForgePalette palette,
    required Map<String, dynamic> payload,
    required double blockLeft,
    required double blockWidth,
    required double topY,
    required double localP,
    required double scale,
    required double typeScale,
  }) {
    final enter = easeOutCubic(clamp01(localP));
    if (enter <= 0.01) return;

    final cardRect = grid.clampRectToSafe(
      Rect.fromLTWH(
        blockLeft,
        topY,
        blockWidth,
        grid.isVertical ? grid.rowHeight * 1.9 : grid.hFrac(0.24),
      ),
    ).shift(Offset(0.0, (1.0 - enter) * 18.0 * scale));

    drawFrostedGlassCard(
      canvas,
      cardRect,
      radius: 20.0 * scale,
      tint: palette.isLight ? const Color(0xFFFFFFFF) : palette.fg,
      tintOpacity: (palette.isLight ? 0.52 : 0.14) * enter,
      borderOpacity: 0.30 * enter,
    );

    final pad = 22.0 * scale;
    final maxTextW = math.max(40.0, cardRect.width - pad * 2);
    final title = TemplateHelpers.str(payload, 'title', 'METRIC');
    final value = TemplateHelpers.str(payload, 'value', '99.9%');
    final subtitle = TemplateHelpers.str(payload, 'subtitle', '');

    final titleTp = TextPainter(
      text: TextSpan(
        text: title,
        style: palette.monoStyle(
          fontSize: math.max(11.0, 16.0 * typeScale),
          fontWeight: FontWeight.w600,
          color: palette.muted.withValues(alpha: enter),
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: maxTextW);

    final valueTp = TextPainter(
      text: TextSpan(
        text: value,
        style: palette.headingStyle(
          fontSize: math.max(22.0, 48.0 * typeScale),
          fontWeight: FontWeight.w700,
          color: palette.fg.withValues(alpha: enter),
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: maxTextW);

    TextPainter? subTp;
    if (subtitle.isNotEmpty) {
      subTp = TextPainter(
        text: TextSpan(
          text: subtitle,
          style: palette.monoStyle(
            fontSize: math.max(11.0, 15.0 * typeScale),
            color: palette.accent.withValues(alpha: enter),
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: maxTextW);
    }

    final totalH =
        titleTp.height +
        valueTp.height +
        (subTp != null ? subTp.height + 4.0 * scale : 0.0) +
        4.0 * scale;
    var cursorY = math.max(
      cardRect.top + pad * 0.6,
      cardRect.center.dy - totalH * 0.5,
    );
    titleTp.paint(canvas, Offset(cardRect.left + pad, cursorY));
    cursorY += titleTp.height + 4.0 * scale;
    valueTp.paint(canvas, Offset(cardRect.left + pad, cursorY));
    if (subTp != null) {
      cursorY += valueTp.height + 4.0 * scale;
      subTp.paint(canvas, Offset(cardRect.left + pad, cursorY));
    }
  }
}
