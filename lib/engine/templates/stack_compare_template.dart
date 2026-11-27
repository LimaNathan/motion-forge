import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/painting.dart';

import '../forge_camera.dart';
import '../forge_effects_data.dart';
import '../forge_effects_text.dart';
import '../forge_grid.dart';
import '../forge_palettes.dart';
import '../forge_physics.dart';
import '../forge_scene_document.dart';
import '../forge_sfx_synth.dart';
import '../forge_transitions.dart';
import 'template_helpers.dart';

/// Stack-compare template (`ciano`, split screen, 13.0s):
/// `split-slide` -> Tool A vs B (`charStagger`) + `drawSplitDivider` ->
/// 4 criteria (`barRace`, `odometer`, `highlightSweep`) ->
/// `pan-lock` + `focus-pull` on winner -> `"Use B quando…"` (`maskReveal`) ->
/// `[ salve pra comparar depois ]` (`typewriter`, `caretBlink`).
abstract final class StackCompareTemplate {
  static const double defaultDuration = 13.0;
  static const String defaultPalette = 'ciano';

  static const Map<String, bool> defaultTextures = {
    'dotGrid': true,
    'scanlines': false,
    'filmNoise': true,
    'crtVignette': false,
    'gridPulse': true,
  };

  static List<ForgeSfxEvent> buildSfxEvents(ForgeSceneDocument scene) {
    return const [
      ForgeSfxEvent(time: 0.15, type: 'relay-tick', gain: 0.65),
      ForgeSfxEvent(time: 1.00, type: 'key-click', gain: 0.50),
      ForgeSfxEvent(time: 2.30, type: 'relay-tick', gain: 0.55),
      ForgeSfxEvent(time: 3.60, type: 'relay-tick', gain: 0.55),
      ForgeSfxEvent(time: 4.90, type: 'relay-tick', gain: 0.55),
      ForgeSfxEvent(time: 6.20, type: 'relay-tick', gain: 0.55),
      ForgeSfxEvent(time: 7.40, type: 'terminal-beep', gain: 0.75),
      ForgeSfxEvent(time: 10.60, type: 'key-click', gain: 0.45),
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
    final defaults = ForgeSceneDocument.forTemplate('stack-compare').data;
    final data = {...defaults, ...scene.data};
    final s = grid.scale;
    final ts = grid.typeScale;

    final tag = TemplateHelpers.str(data, 'tag', '[ 04 / STACK COMPARE ]');
    final leftName = TemplateHelpers.str(data, 'leftName', 'REST');
    final rightName = TemplateHelpers.str(data, 'rightName', 'gRPC');
    final winnerSide = TemplateHelpers.str(data, 'winner', 'right');
    final recommendation = TemplateHelpers.str(
      data,
      'recommendation',
      'Use B quando latência e contrato importam',
    );
    final cta =
        TemplateHelpers.str(data, 'cta', '[ salve pra comparar depois ]');
    final criteria = TemplateHelpers.mapList(data, 'criteria');

    grid.drawOverlay(canvas, palette, opacity: 0.55);

    final left = grid.colX(0);
    final width = grid.colW(grid.columns);
    final halfWidth = (width - grid.gutter) * 0.5;
    final rightColX = left + halfWidth + grid.gutter;

    final splitTop = grid.isVertical ? grid.rowY(1.1) : grid.yFrac(0.08);
    final splitBottom = grid.safeRect.bottom - 16 * s;
    final criteriaStartY = grid.yFrac(0.26);
    final count = math.min(4, criteria.length);
    final maxCriteriaBottom = grid.yFrac(0.84);
    final rowStep = count > 0
        ? math.min(
            grid.isVertical ? grid.rowHeight * 1.32 : 156.0 * s,
            (maxCriteriaBottom - criteriaStartY) / count,
          )
        : 120.0 * s;

    final winnerRect = grid.clampRectToSafe(
      Rect.fromLTWH(
        winnerSide == 'left' ? left : rightColX,
        splitTop,
        halfWidth,
        math.max(grid.hFrac(0.35), (criteriaStartY + count * rowStep) - splitTop),
      ),
    );

    canvas.save();
    if (t >= 7.2 && t < 10.0) {
      applyForgeCamera(
        canvas,
        size,
        t,
        ForgeCameraSpec(
          type: 'pan-lock',
          strength: 0.85,
          progress: subProgress(t, 7.2, 8.0),
          focusRect: winnerRect,
        ),
      );
    }

    grid.drawMonoTag(
      canvas,
      tag,
      Offset(left, grid.isVertical ? grid.rowY(0.15) : grid.yFrac(0.01)),
      palette,
      subProgress(t, 0.0, 0.5),
      s,
    );

    // Split screen content (0.3 .. 10.0).
    if (t < 10.0) {
      drawSplitDivider(
        canvas,
        size,
        0.5,
        palette,
        subProgress(t, 0.35, 1.1),
        s,
        leftLabel: 'A',
        rightLabel: 'B',
        topY: splitTop,
        bottomY: splitBottom,
      );

      // Tool A vs Tool B headers with charStagger.
      final headerY = grid.isVertical ? grid.rowY(1.45) : grid.yFrac(0.11);
      final headerSize = (grid.isVertical ? 54 : 48) * ts;
      drawCharStagger(
        canvas,
        leftName,
        Offset(left, headerY),
        palette.headingStyle(fontSize: headerSize, color: palette.fg),
        subProgress(t, 0.55, 1.4),
        maxWidth: halfWidth,
      );
      drawCharStagger(
        canvas,
        rightName,
        Offset(rightColX, headerY),
        palette.headingStyle(fontSize: headerSize, color: palette.accent),
        subProgress(t, 0.75, 1.6),
        maxWidth: halfWidth,
      );

      // 4 criteria rows: highlightSweep label + barRace + odometer score.
      final barTopOffset = grid.isVertical ? 32 * s : 28 * s;
      final barBoxH = grid.isVertical
          ? 48 * s
          : math.max(52 * s, math.min(68 * s, rowStep - barTopOffset - 8 * s));
      final barScale = grid.isHorizontal ? s * 0.92 : s * 0.88;

      for (var i = 0; i < count; i++) {
        final c = criteria[i];
        final cLabel = (c['label'] as String?) ?? 'Critério ${i + 1}';
        final aVal = (c['a'] as num?)?.toDouble() ?? 50.0;
        final bVal = (c['b'] as num?)?.toDouble() ?? 80.0;
        final rowStart = 1.9 + i * 1.1;
        final rowTop = criteriaStartY + i * rowStep;

        if (t < rowStart) continue;
        final rowT = subProgress(t, rowStart, rowStart + 0.9);

        drawHighlightSweep(
          canvas,
          cLabel.toUpperCase(),
          Offset(left, rowTop),
          palette.monoStyle(
            fontSize: 18 * ts,
            fontWeight: FontWeight.w700,
            color: palette.fg,
          ),
          subProgress(t, rowStart, rowStart + 0.55),
          palette.accentSoft,
          maxWidth: halfWidth,
          padX: 6 * s,
          padY: 2 * s,
        );

        drawBarRace(
          canvas,
          Rect.fromLTWH(left, rowTop + barTopOffset, halfWidth - 12 * s, barBoxH),
          [
            ForgeBarItem(
              label: leftName,
              value: aVal,
              maxValue: 100,
              color: palette.muted,
              valueText: '${aVal.round()}',
            ),
          ],
          palette,
          rowT,
          barScale,
        );

        drawOdometer(
          canvas,
          0,
          bVal,
          Offset(rightColX, rowTop - 2 * s),
          palette.monoStyle(
            fontSize: 22 * ts,
            fontWeight: FontWeight.w700,
            color: palette.accent,
          ),
          rowT,
          suffix: ' pts',
        );

        drawBarRace(
          canvas,
          Rect.fromLTWH(rightColX, rowTop + barTopOffset, halfWidth - 12 * s, barBoxH),
          [
            ForgeBarItem(
              label: rightName,
              value: bVal,
              maxValue: 100,
              color: palette.accent,
              valueText: '${bVal.round()}',
            ),
          ],
          palette,
          rowT,
          barScale,
        );
      }

      if (t >= 7.3) {
        drawFocusPull(
          canvas,
          size,
          winnerRect.inflate(10 * s),
          subProgress(t, 7.3, 8.0) * 0.85,
          palette.bg,
          borderColor: palette.accent,
        );
      }
    }

    // Verdict + CTA (9.6 .. 13.0).
    if (t >= 9.6) {
      final recY = t >= 10.0 ? grid.yFrac(0.24) : grid.yFrac(0.85);
      final recSize = t >= 10.0
          ? (grid.isVertical ? 52 : 48) * ts
          : (grid.isVertical ? 40 : 32) * ts;
      drawMaskReveal(
        canvas,
        recommendation,
        Offset(left, recY),
        palette.headingStyle(fontSize: recSize, color: palette.fg),
        subProgress(t, 9.6, 10.6),
        maxWidth: width,
      );
    }

    if (t >= 10.5) {
      drawTypewriter(
        canvas,
        cta,
        Offset(left, grid.yFrac(0.82)),
        palette.monoStyle(
          fontSize: 27 * ts,
          fontWeight: FontWeight.w700,
          color: palette.accent,
        ),
        subProgress(t, 10.5, 11.9),
        maxWidth: width,
        showCaret: true,
        caretColor: palette.accent,
        t: t,
      );
    }

    canvas.restore();

    if (t <= 0.65) {
      drawForgeTransition(
        canvas,
        size,
        subProgress(t, 0.0, 0.65),
        'split-slide',
        palette,
        scale: s,
      );
    }
  }
}
