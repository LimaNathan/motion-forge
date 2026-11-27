import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../forge_camera.dart';
import '../forge_effects_text.dart';
import '../forge_grid.dart';
import '../forge_palettes.dart';
import '../forge_physics.dart';
import '../forge_scene_document.dart';
import '../forge_sfx_synth.dart';
import '../forge_transitions.dart';
import 'template_helpers.dart';

/// Commit template (`papel-tecnico` + visible grid, 14.0s):
/// Title (`maskReveal` + `highlightSweep`) -> `shutter` (6 bars) ->
/// Steps `01` / `02` / `03` (large outline numeral + mono cmd + desc, `tab-switch`) ->
/// Stacked summary (`staggerCascade` + `snap-zoom` out).
abstract final class CommitTemplate {
  static const double defaultDuration = 14.0;
  static const String defaultPalette = 'papel-tecnico';

  static const Map<String, bool> defaultTextures = {
    'dotGrid': true,
    'scanlines': false,
    'filmNoise': true,
    'crtVignette': false,
    'gridPulse': false,
  };

  static List<ForgeSfxEvent> buildSfxEvents(ForgeSceneDocument scene) {
    return const [
      ForgeSfxEvent(time: 0.2, type: 'relay-tick', gain: 0.6),
      ForgeSfxEvent(time: 2.6, type: 'relay-tick', gain: 0.7),
      ForgeSfxEvent(time: 3.3, type: 'key-click', gain: 0.55),
      ForgeSfxEvent(time: 5.5, type: 'relay-tick', gain: 0.65),
      ForgeSfxEvent(time: 6.1, type: 'key-click', gain: 0.55),
      ForgeSfxEvent(time: 8.3, type: 'relay-tick', gain: 0.65),
      ForgeSfxEvent(time: 8.9, type: 'key-click', gain: 0.55),
      ForgeSfxEvent(time: 11.2, type: 'terminal-beep', gain: 0.75),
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
    final defaults = ForgeSceneDocument.forTemplate('commit').data;
    final data = {...defaults, ...scene.data};
    final s = grid.scale;
    final ts = grid.typeScale;

    final tag = TemplateHelpers.str(data, 'tag', '[ 02 / GIT WORKFLOW ]');
    final title =
        TemplateHelpers.str(data, 'title', '3 comandos que salvam\nseu git');
    final summaryTitle =
        TemplateHelpers.str(data, 'summaryTitle', 'Checklist antes do push');
    final steps = TemplateHelpers.mapList(data, 'steps');

    // Papel técnico features prominent technical grid overlay.
    grid.drawOverlay(canvas, palette, opacity: 1.0);

    final left = grid.colX(0);
    final width = grid.colW(grid.columns);

    canvas.save();
    if (t >= 11.0) {
      // Snap-zoom out effect for stacked summary.
      final settle = dampedSettle(subProgress(t, 11.0, 11.6), duration: 0.6);
      final scaleOut = lerpNum(1.06, 1.0, settle.clamp(0.0, 1.0));
      final center = size.center(Offset.zero);
      canvas.translate(center.dx, center.dy);
      canvas.scale(scaleOut, scaleOut);
      canvas.translate(-center.dx, -center.dy);
    } else {
      applyForgeCamera(
        canvas,
        size,
        t,
        const ForgeCameraSpec(type: 'handheld-noise', strength: 0.35),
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

    // ACT 1 (0.0 .. 2.7): Hero title maskReveal + highlightSweep.
    if (t < 2.8) {
      final lines = title.split('\n');
      final firstLine = lines.first;
      final rest = lines.length > 1 ? lines.sublist(1).join('\n') : '';

      final firstY = grid.isVertical
          ? grid.rowY(2.2)
          : (grid.isHorizontal ? grid.yFrac(0.28) : grid.yFrac(0.22));
      final firstFontSize =
          (grid.isVertical ? 66 : (grid.isHorizontal ? 68 : 64)) * ts;
      final restFontSize =
          (grid.isVertical ? 70 : (grid.isHorizontal ? 72 : 68)) * ts;

      final firstRect = drawMaskReveal(
        canvas,
        firstLine,
        Offset(left, firstY),
        palette.headingStyle(fontSize: firstFontSize, color: palette.fg),
        subProgress(t, 0.2, 0.9),
        maxWidth: width,
      );

      if (rest.isNotEmpty) {
        drawHighlightSweep(
          canvas,
          rest,
          Offset(left, firstRect.bottom + (grid.isHorizontal ? 20 : 18) * s),
          palette.headingStyle(fontSize: restFontSize, color: palette.fg),
          subProgress(t, 0.95, 1.85),
          palette.accent,
          maxWidth: width,
          textColorOnHighlight: palette.bg,
          padX: 12 * s,
          padY: 4 * s,
        );
      }
    }

    // ACT 2 (2.8 .. 11.0): Steps 01 / 02 / 03 interleaved with tab-switch.
    if (t >= 2.75 && t < 11.15 && steps.isNotEmpty) {
      final stepWindows = const [
        (2.8, 5.6),
        (5.55, 8.35),
        (8.3, 11.1),
      ];
      for (var i = 0; i < math.min(steps.length, stepWindows.length); i++) {
        final (start, end) = stepWindows[i];
        if (t < start || t > end) continue;
        final step = steps[i];
        final localT = t - start;

        final numLabel = (step['num'] as String?) ?? '0${i + 1}';
        final cmd = (step['command'] as String?) ?? 'git status';
        final desc = (step['desc'] as String?) ?? '';

        if (grid.isHorizontal) {
          // 2-column step layout: large outline number on left (col 0..2),
          // command card + description on right (col 3..11).
          final rightX = grid.colX(3);
          final rightW = grid.colW(9);

          _drawOutlineStepNumber(
            canvas,
            numLabel,
            Offset(grid.colX(0), grid.yFrac(0.22)),
            palette,
            subProgress(localT, 0.05, 0.65),
            s,
            fontSize: 195 * ts,
          );

          final cmdCard = grid.clampRectToSafe(
            Rect.fromLTWH(rightX, grid.yFrac(0.22), rightW, grid.hFrac(0.22)),
          );
          TemplateHelpers.drawTerminalFrame(
            canvas,
            cmdCard,
            palette,
            s,
            borderColor: palette.accent,
          );
          drawTypewriter(
            canvas,
            '\$ $cmd',
            Offset(
              cmdCard.left + 26 * s,
              cmdCard.top + (cmdCard.height - 30 * ts) * 0.45,
            ),
            palette.monoStyle(
              fontSize: 30 * ts,
              fontWeight: FontWeight.w700,
              color: palette.fg,
            ),
            subProgress(localT, 0.25, 1.15),
            maxWidth: cmdCard.width - 52 * s,
            showCaret: true,
            caretColor: palette.accent,
            t: t,
          );

          drawMaskReveal(
            canvas,
            desc,
            Offset(rightX, grid.yFrac(0.50)),
            palette.headingStyle(
              fontSize: 42 * ts,
              fontWeight: FontWeight.w600,
              color: palette.fg,
            ),
            subProgress(localT, 0.75, 1.45),
            maxWidth: rightW,
          );
        } else {
          final numY = grid.isVertical ? grid.rowY(1.4) : grid.yFrac(0.12);
          final numFontSize = grid.isVertical ? 190 * s : 155 * ts;
          final cmdCard = grid.isVertical
              ? Rect.fromLTWH(
                  left,
                  grid.rowY(4.2),
                  width,
                  grid.rowHeight * 1.45,
                )
              : grid.clampRectToSafe(
                  Rect.fromLTWH(
                    left,
                    grid.yFrac(0.36),
                    width,
                    grid.hFrac(0.18),
                  ),
                );
          final descY = grid.isVertical ? grid.rowY(6.1) : grid.yFrac(0.62);
          final cmdFontSize = (grid.isVertical ? 28 : 27) * ts;

          _drawOutlineStepNumber(
            canvas,
            numLabel,
            Offset(left, numY),
            palette,
            subProgress(localT, 0.05, 0.65),
            s,
            fontSize: numFontSize,
          );

          TemplateHelpers.drawTerminalFrame(
            canvas,
            cmdCard,
            palette,
            s,
            borderColor: palette.accent,
          );
          drawTypewriter(
            canvas,
            '\$ $cmd',
            Offset(
              cmdCard.left + 22 * s,
              grid.isVertical
                  ? cmdCard.top + 38 * s
                  : cmdCard.top + (cmdCard.height - cmdFontSize * 1.1) * 0.45,
            ),
            palette.monoStyle(
              fontSize: cmdFontSize,
              fontWeight: FontWeight.w700,
              color: palette.fg,
            ),
            subProgress(localT, 0.25, 1.15),
            maxWidth: cmdCard.width - 44 * s,
            showCaret: true,
            caretColor: palette.accent,
            t: t,
          );

          drawMaskReveal(
            canvas,
            desc,
            Offset(left, descY),
            palette.headingStyle(
              fontSize: 38 * ts,
              fontWeight: FontWeight.w600,
              color: palette.fg,
            ),
            subProgress(localT, 0.75, 1.45),
            maxWidth: width,
          );
        }
      }
    }

    // ACT 3 (11.0 .. 14.0): Stacked summary via staggerCascade (or 3-column grid in horizontal).
    if (t >= 10.95) {
      final summaryY = grid.isVertical
          ? grid.rowY(1.2)
          : (grid.isHorizontal ? grid.yFrac(0.14) : grid.yFrac(0.12));
      final summarySize =
          (grid.isVertical ? 52 : (grid.isHorizontal ? 52 : 48)) * ts;
      drawMaskReveal(
        canvas,
        summaryTitle,
        Offset(left, summaryY),
        palette.headingStyle(fontSize: summarySize, color: palette.fg),
        subProgress(t, 11.0, 11.6),
        maxWidth: width,
      );

      final localT = t - 11.2;
      if (grid.isHorizontal) {
        // 3 cards side by side: col 0..3, col 4..7, col 8..11.
        for (var i = 0; i < steps.length; i++) {
          final itemT = staggerCascade(i, localT, step: 0.14, duration: 0.45)
              .clamp(0.0, 1.0);
          if (itemT <= 0.001) continue;
          final step = steps[i];
          final numLabel = (step['num'] as String?) ?? '0${i + 1}';
          final cmd = (step['command'] as String?) ?? '';
          final desc = (step['desc'] as String?) ?? '';

          final colIndex = (i % 3) * 4;
          final rowIndex = i ~/ 3;
          final cardRect = grid.clampRectToSafe(
            Rect.fromLTWH(
              grid.colX(colIndex),
              grid.yFrac(0.32) +
                  rowIndex * grid.hFrac(0.28) +
                  (1.0 - itemT) * 28 * s,
              grid.colW(4),
              grid.hFrac(0.46),
            ),
          );

          canvas.save();
          canvas.clipRect(cardRect.inflate(2));
          TemplateHelpers.drawTerminalFrame(
            canvas,
            cardRect,
            palette,
            s,
            borderColor: palette.fg.withValues(alpha: 0.35),
          );
          final numPainter = TextPainter(
            text: TextSpan(
              text: numLabel,
              style: palette.monoStyle(
                fontSize: 34 * ts,
                fontWeight: FontWeight.w700,
                color: palette.accent,
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          numPainter.paint(
            canvas,
            Offset(cardRect.left + 24 * s, cardRect.top + 28 * s),
          );

          final cmdPainter = TextPainter(
            text: TextSpan(
              text: cmd,
              style: palette.monoStyle(
                fontSize: 25 * ts,
                fontWeight: FontWeight.w700,
                color: palette.fg,
              ),
            ),
            textDirection: TextDirection.ltr,
            maxLines: 2,
          )..layout(maxWidth: cardRect.width - 48 * s);
          cmdPainter.paint(
            canvas,
            Offset(cardRect.left + 24 * s, cardRect.top + 92 * s),
          );

          if (desc.isNotEmpty) {
            final descPainter = TextPainter(
              text: TextSpan(
                text: desc,
                style: palette.headingStyle(
                  fontSize: 23 * ts,
                  fontWeight: FontWeight.w500,
                  color: palette.muted,
                ),
              ),
              textDirection: TextDirection.ltr,
              maxLines: 3,
            )..layout(maxWidth: cardRect.width - 48 * s);
            descPainter.paint(
              canvas,
              Offset(
                cardRect.left + 24 * s,
                cardRect.top + 108 * s + cmdPainter.height + 16 * s,
              ),
            );
          }
          canvas.restore();
        }
      } else {
        for (var i = 0; i < steps.length; i++) {
          final itemT = staggerCascade(i, localT, step: 0.14, duration: 0.45)
              .clamp(0.0, 1.0);
          if (itemT <= 0.001) continue;
          final step = steps[i];
          final numLabel = (step['num'] as String?) ?? '0${i + 1}';
          final cmd = (step['command'] as String?) ?? '';

          final cardTop = grid.isVertical
              ? grid.rowY(2.8 + i * 1.9)
              : grid.yFrac(0.26) + i * grid.hFrac(0.20);
          final cardHeight =
              grid.isVertical ? grid.rowHeight * 1.45 : grid.hFrac(0.16);
          final rawCard = Rect.fromLTWH(
            left,
            cardTop + (1.0 - itemT) * 28 * s,
            width,
            cardHeight,
          );
          final cardRect =
              grid.isVertical ? rawCard : grid.clampRectToSafe(rawCard);

          canvas.save();
          canvas.clipRect(cardRect.inflate(2));
          TemplateHelpers.drawTerminalFrame(
            canvas,
            cardRect,
            palette,
            s,
            borderColor: palette.fg.withValues(alpha: 0.35),
          );
          final numPainter = TextPainter(
            text: TextSpan(
              text: numLabel,
              style: palette.monoStyle(
                fontSize: 28 * ts,
                fontWeight: FontWeight.w700,
                color: palette.accent,
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          numPainter.paint(
            canvas,
            Offset(
              cardRect.left + 20 * s,
              cardRect.center.dy - numPainter.height * 0.5,
            ),
          );

          final cmdPainter = TextPainter(
            text: TextSpan(
              text: cmd,
              style: palette.monoStyle(
                fontSize: 25 * ts,
                fontWeight: FontWeight.w600,
                color: palette.fg,
              ),
            ),
            textDirection: TextDirection.ltr,
            maxLines: 1,
          )..layout(maxWidth: cardRect.width - 105 * s);
          cmdPainter.paint(
            canvas,
            Offset(
              cardRect.left + 84 * s,
              cardRect.center.dy - cmdPainter.height * 0.5,
            ),
          );
          canvas.restore();
        }
      }
    }

    canvas.restore();

    // Transitions: shutter (6 bars) + tab-switch between steps.
    if (t >= 2.5 && t <= 3.05) {
      drawForgeTransition(
        canvas,
        size,
        subProgress(t, 2.5, 3.05),
        'shutter',
        palette,
        scale: s,
      );
    }
    if (t >= 5.35 && t <= 5.85) {
      drawForgeTransition(
        canvas,
        size,
        subProgress(t, 5.35, 5.85),
        'tab-switch',
        palette,
        tabLabel: '02 / HUNK',
        scale: s,
      );
    }
    if (t >= 8.1 && t <= 8.6) {
      drawForgeTransition(
        canvas,
        size,
        subProgress(t, 8.1, 8.6),
        'tab-switch',
        palette,
        tabLabel: '03 / REBASE',
        scale: s,
      );
    }
  }

  static void _drawOutlineStepNumber(
    Canvas canvas,
    String text,
    Offset pos,
    ForgePalette palette,
    double progress,
    double scale, {
    double? fontSize,
  }) {
    final p = clamp01(progress);
    if (p <= 0.001) return;
    final settled = dampedSettle(p, duration: 0.55, overshoot: 0.06);

    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.5, 2.5 * scale)
      ..color = palette.accent.withValues(alpha: clamp01(p * 2.0));

    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: palette.headingStyle(
          fontSize: fontSize ?? 190 * scale,
          fontWeight: FontWeight.w700,
          height: 0.95,
          letterSpacing: -4.0 * scale,
        ).copyWith(foreground: strokePaint),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(pos.dx - 8, pos.dy - 8, tp.width + 16, tp.height + 16));
    tp.paint(canvas, pos + Offset(0, (1.0 - settled) * 60 * scale));
    canvas.restore();
  }
}
