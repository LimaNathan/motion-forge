import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/painting.dart';

import '../forge_camera.dart';
import '../forge_effects_code.dart';
import '../forge_effects_data.dart';
import '../forge_effects_text.dart';
import '../forge_grid.dart';
import '../forge_palettes.dart';
import '../forge_physics.dart';
import '../forge_scene_document.dart';
import '../forge_sfx_synth.dart';
import '../forge_transitions.dart';
import 'template_helpers.dart';

/// Benchmark template (`fosforo`, 13.0s):
/// Terminal latency spike -> `terminal-clear` -> SQL diff -> `scan-wipe` ->
/// `840ms` struck through -> `38ms` odometer + barRace + `-95%` badge -> CTA.
abstract final class BenchmarkTemplate {
  static const double defaultDuration = 13.0;
  static const String defaultPalette = 'fosforo';

  static const Map<String, bool> defaultTextures = {
    'dotGrid': true,
    'scanlines': false,
    'filmNoise': true,
    'crtVignette': false,
    'gridPulse': true,
  };

  static List<ForgeSfxEvent> buildSfxEvents(ForgeSceneDocument scene) {
    return const [
      ForgeSfxEvent(time: 0.15, type: 'relay-tick', gain: 0.55),
      ForgeSfxEvent(time: 0.65, type: 'key-click', gain: 0.45),
      ForgeSfxEvent(time: 0.90, type: 'key-click', gain: 0.45),
      ForgeSfxEvent(time: 1.15, type: 'key-click', gain: 0.45),
      ForgeSfxEvent(time: 2.15, type: 'terminal-beep', gain: 0.70),
      ForgeSfxEvent(time: 3.30, type: 'relay-tick', gain: 0.65),
      ForgeSfxEvent(time: 4.10, type: 'key-click', gain: 0.50),
      ForgeSfxEvent(time: 5.20, type: 'key-click', gain: 0.55),
      ForgeSfxEvent(time: 7.35, type: 'relay-tick', gain: 0.70),
      ForgeSfxEvent(time: 8.60, type: 'terminal-beep', gain: 0.75),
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
    final defaults = ForgeSceneDocument.forTemplate('benchmark').data;
    final data = {...defaults, ...scene.data};
    final s = grid.scale;
    final ts = grid.typeScale;

    final tag = TemplateHelpers.str(data, 'tag', '[ 01 / PERFORMANCE ]');
    final command =
        TemplateHelpers.str(data, 'command', r'$ npx bench --endpoint /orders');
    final errorLabel = TemplateHelpers.str(data, 'errorLabel', 'p99 840ms');
    final diffTitle =
        TemplateHelpers.str(data, 'diffTitle', 'orders.repository.ts');
    final diffMinus = TemplateHelpers.strList(
      data,
      'diffMinus',
      const ['const items = await db.query("SELECT * FROM orders");'],
    );
    final diffPlus = TemplateHelpers.strList(
      data,
      'diffPlus',
      const ['return db.query("SELECT id, total FROM orders LIMIT 50");'],
    );
    final beforeMs = TemplateHelpers.numVal(data, 'beforeMs', 840);
    final afterMs = TemplateHelpers.numVal(data, 'afterMs', 38);
    final deltaLabel = TemplateHelpers.str(data, 'deltaLabel', '-95%');
    final cta = TemplateHelpers.str(
      data,
      'cta',
      '> salve para o próximo refactor_',
    );

    final rawBars = TemplateHelpers.mapList(data, 'bars');
    final bars = rawBars.isNotEmpty
        ? rawBars
            .asMap()
            .entries
            .map((e) {
              final m = e.value;
              return ForgeBarItem(
                label: (m['label'] as String?) ?? 'Metric ${e.key + 1}',
                value: (m['value'] as num?)?.toDouble() ?? 100.0,
                maxValue: beforeMs,
                color: e.key == 0 ? palette.error : palette.accent,
                valueText: m['valueText'] as String?,
              );
            })
            .toList()
        : [
            ForgeBarItem(
              label: 'Antes (full scan)',
              value: beforeMs,
              maxValue: beforeMs,
              color: palette.error,
              valueText: '${beforeMs.round()}ms',
            ),
            ForgeBarItem(
              label: 'Depois (index)',
              value: afterMs,
              maxValue: beforeMs,
              color: palette.accent,
              valueText: '${afterMs.round()}ms',
            ),
          ];

    grid.drawOverlay(canvas, palette, opacity: 0.65);

    final contentLeft = grid.colX(0);
    final contentWidth = grid.colW(grid.columns);

    canvas.save();
    // Subtle snap-zoom when result hits at 8.2s.
    if (t >= 8.2 && t <= 10.5) {
      final focusRect = grid.isVertical
          ? Rect.fromLTWH(
              contentLeft,
              grid.rowY(2.2),
              contentWidth,
              grid.rowHeight * 2.5,
            )
          : grid.isSquare
              ? grid.clampRectToSafe(
                  Rect.fromLTWH(
                    contentLeft,
                    grid.yFrac(0.18),
                    contentWidth,
                    grid.hFrac(0.28),
                  ),
                )
              : grid.clampRectToSafe(
                  Rect.fromLTWH(
                    grid.colX(0),
                    grid.yFrac(0.16),
                    grid.colW(5),
                    grid.hFrac(0.55),
                  ),
                );
      applyForgeCamera(
        canvas,
        size,
        t,
        ForgeCameraSpec(
          type: 'snap-zoom',
          strength: 0.75,
          progress: subProgress(t, 8.2, 8.8),
          focusRect: focusRect,
        ),
      );
    }

    // Persistent top tag.
    grid.drawMonoTag(
      canvas,
      tag,
      Offset(contentLeft, grid.isVertical ? grid.rowY(0.15) : grid.yFrac(0.01)),
      palette,
      subProgress(t, 0.0, 0.6),
      s,
    );

    // ACT 1 (0.0 .. 3.55): Terminal command + p99 error squiggle.
    if (t < 3.6) {
      final panelRect = grid.isVertical
          ? Rect.fromLTWH(
              contentLeft,
              grid.rowY(1.4),
              contentWidth,
              grid.rowHeight * 4.2,
            )
          : grid.isSquare
              ? grid.clampRectToSafe(
                  Rect.fromLTWH(
                    contentLeft,
                    grid.yFrac(0.12),
                    contentWidth,
                    grid.hFrac(0.46),
                  ),
                )
              : grid.clampRectToSafe(
                  Rect.fromLTWH(
                    grid.colX(0),
                    grid.yFrac(0.16),
                    grid.colW(10),
                    grid.hFrac(0.56),
                  ),
                );
      TemplateHelpers.drawTerminalFrame(
        canvas,
        panelRect,
        palette,
        s,
        title: 'bash — bench',
      );

      final cmdPos = Offset(
        panelRect.left + 24 * s,
        panelRect.top + (grid.isVertical ? 68 * s : 64 * s),
      );
      drawTypewriter(
        canvas,
        command,
        cmdPos,
        palette.monoStyle(
          fontSize: (grid.isVertical ? 25 : (grid.isHorizontal ? 28 : 25)) * ts,
          color: palette.fg,
        ),
        subProgress(t, 0.35, 1.55),
        maxWidth: panelRect.width - 48 * s,
        showCaret: t < 2.0,
        caretColor: palette.accent,
        t: t,
      );

      if (t >= 1.85) {
        final errPos = Offset(
          panelRect.left + 24 * s,
          panelRect.top + (grid.isVertical ? 150 * s : 152 * s),
        );
        final errStyle = palette.headingStyle(
          fontSize: (grid.isVertical ? 54 : (grid.isHorizontal ? 62 : 52)) * ts,
          color: palette.error,
        );
        final errRect = drawMaskReveal(
          canvas,
          errorLabel,
          errPos,
          errStyle,
          subProgress(t, 1.85, 2.35),
          maxWidth: panelRect.width - 48 * s,
        );
        drawErrorSquiggle(
          canvas,
          Offset(errRect.left, errRect.bottom + 6 * s),
          math.min(errRect.width, panelRect.width - 48 * s),
          subProgress(t, 2.25, 2.85),
          palette.error,
          amplitude: 3.5 * s,
          wavelength: 12.0 * s,
          strokeWidth: 3.0 * s,
        );
      }
    }

    // ACT 2 (3.5 .. 7.5): Diff block with line number gutter and strikethrough.
    if (t >= 3.45 && t < 7.6) {
      final totalLines = diffMinus.length + diffPlus.length;
      final baseLineH = grid.isVertical
          ? 54.0 * s
          : (grid.isHorizontal ? 54.0 * s : 46.0 * s);
      final diffRect = grid.isVertical
          ? Rect.fromLTWH(
              contentLeft,
              grid.rowY(1.3),
              contentWidth,
              grid.rowHeight * 6.4,
            )
          : grid.isSquare
              ? grid.clampRectToSafe(
                  Rect.fromLTWH(
                    contentLeft,
                    grid.yFrac(0.12),
                    contentWidth,
                    math.min(
                      grid.hFrac(0.76),
                      math.max(
                        grid.hFrac(0.42),
                        56 * s + totalLines * baseLineH + 24 * s,
                      ),
                    ),
                  ),
                )
              : grid.clampRectToSafe(
                  Rect.fromLTWH(
                    contentLeft,
                    grid.yFrac(0.14),
                    contentWidth,
                    math.min(
                      grid.hFrac(0.72),
                      math.max(
                        grid.hFrac(0.38),
                        58 * s + totalLines * baseLineH + 24 * s,
                      ),
                    ),
                  ),
                );
      TemplateHelpers.drawTerminalFrame(
        canvas,
        diffRect,
        palette,
        s,
        title: 'diff — $diffTitle',
      );

      final lineH = grid.isVertical
          ? baseLineH
          : math.min(
              baseLineH,
              (diffRect.height - 72 * s) / math.max(1, totalLines),
            );
      final mono = palette.monoStyle(
        fontSize: (grid.isVertical ? 21.0 : (grid.isHorizontal ? 22.0 : 20.0)) * ts,
      );
      final startOffset = Offset(diffRect.left + 16 * s, diffRect.top + 56 * s);

      final gutterW = drawLineNumberGutter(
        canvas,
        startOffset,
        14,
        totalLines,
        lineH,
        mono,
        palette,
        subProgress(t, 3.65, 4.35),
      );

      final lineX = startOffset.dx + gutterW;
      final lineW = diffRect.width - gutterW - 32 * s;
      for (var i = 0; i < diffMinus.length; i++) {
        final lineT = subProgress(t, 3.85 + i * 0.2, 4.45 + i * 0.2);
        drawDiffLineIn(
          canvas,
          '-',
          diffMinus[i],
          Offset(lineX, startOffset.dy + i * lineH),
          lineW,
          lineH,
          mono,
          palette,
          lineT,
          strikeOut: true,
          strikeProgress: subProgress(t, 4.65 + i * 0.15, 5.2 + i * 0.15),
        );
      }

      for (var i = 0; i < diffPlus.length; i++) {
        final rowIndex = diffMinus.length + i;
        final lineT = subProgress(t, 5.1 + i * 0.22, 5.75 + i * 0.22);
        drawDiffLineIn(
          canvas,
          '+',
          diffPlus[i],
          Offset(lineX, startOffset.dy + rowIndex * lineH),
          lineW,
          lineH,
          mono,
          palette,
          lineT,
        );
      }
    }

    // ACT 3 (7.5 .. 13.0): Strikethrough beforeMs -> Odometer afterMs + barRace + badge + CTA.
    if (t >= 7.45) {
      if (grid.isHorizontal) {
        final leftColX = grid.colX(0);
        final leftColW = grid.colW(5);
        final rightColX = grid.colX(5);
        final rightColW = grid.colW(7);

        drawStrikeThrough(
          canvas,
          '${beforeMs.round()}ms',
          Offset(leftColX, grid.yFrac(0.18)),
          palette.headingStyle(
            fontSize: 56 * ts,
            color: palette.muted,
          ),
          subProgress(t, 7.65, 8.2),
          strikeColor: palette.error,
          strokeWidth: 4.5 * s,
          maxWidth: leftColW,
        );

        final odomRect = drawOdometer(
          canvas,
          beforeMs,
          afterMs,
          Offset(leftColX, grid.yFrac(0.28)),
          palette.headingStyle(
            fontSize: 112 * ts,
            fontWeight: FontWeight.w700,
            color: palette.accent,
          ),
          subProgress(t, 8.15, 9.25),
          suffix: 'ms',
          maxWidth: leftColW,
        );

        drawDeltaBadge(
          canvas,
          deltaLabel,
          Offset(leftColX, odomRect.bottom + 18 * s),
          palette,
          subProgress(t, 8.85, 9.45),
          s,
          isPositive: true,
        );

        drawBarRace(
          canvas,
          grid.clampRectToSafe(
            Rect.fromLTWH(
              rightColX,
              grid.yFrac(0.22),
              rightColW,
              grid.hFrac(0.46),
            ),
          ),
          bars,
          palette,
          subProgress(t, 8.6, 10.2),
          s,
        );

        if (t >= 10.3) {
          drawTypewriter(
            canvas,
            cta,
            Offset(contentLeft, grid.yFrac(0.84)),
            palette.monoStyle(
              fontSize: 28 * ts,
              fontWeight: FontWeight.w600,
              color: palette.accent,
            ),
            subProgress(t, 10.3, 11.7),
            maxWidth: contentWidth,
            showCaret: true,
            caretColor: palette.accent,
            t: t,
          );
        }
      } else {
        final beforePos = Offset(
          contentLeft,
          grid.isVertical ? grid.rowY(1.4) : grid.yFrac(0.12),
        );
        final odomPos = Offset(
          contentLeft,
          grid.isVertical ? grid.rowY(2.35) : grid.yFrac(0.20),
        );
        final barRect = grid.isVertical
            ? Rect.fromLTWH(
                contentLeft,
                grid.rowY(5.3),
                contentWidth,
                grid.rowHeight * 2.8,
              )
            : grid.clampRectToSafe(
                Rect.fromLTWH(
                  contentLeft,
                  grid.yFrac(0.46),
                  contentWidth,
                  grid.hFrac(0.30),
                ),
              );
        final ctaPos = Offset(
          contentLeft,
          grid.isVertical ? grid.rowY(9.3) : grid.yFrac(0.84),
        );

        drawStrikeThrough(
          canvas,
          '${beforeMs.round()}ms',
          beforePos,
          palette.headingStyle(
            fontSize: (grid.isVertical ? 56 : 52) * ts,
            color: palette.muted,
          ),
          subProgress(t, 7.65, 8.2),
          strikeColor: palette.error,
          strokeWidth: 4.5 * s,
        );

        final odomRect = drawOdometer(
          canvas,
          beforeMs,
          afterMs,
          odomPos,
          palette.headingStyle(
            fontSize: (grid.isVertical ? 108 : 96) * ts,
            fontWeight: FontWeight.w700,
            color: palette.accent,
          ),
          subProgress(t, 8.15, 9.25),
          suffix: 'ms',
        );

        drawDeltaBadge(
          canvas,
          deltaLabel,
          Offset(contentLeft, odomRect.bottom + (grid.isVertical ? 14 * s : 12 * s)),
          palette,
          subProgress(t, 8.85, 9.45),
          s,
          isPositive: true,
        );

        drawBarRace(
          canvas,
          barRect,
          bars,
          palette,
          subProgress(t, 8.6, 10.2),
          s,
        );

        if (t >= 10.3) {
          drawTypewriter(
            canvas,
            cta,
            ctaPos,
            palette.monoStyle(
              fontSize: 27 * ts,
              fontWeight: FontWeight.w600,
              color: palette.accent,
            ),
            subProgress(t, 10.3, 11.7),
            maxWidth: contentWidth,
            showCaret: true,
            caretColor: palette.accent,
            t: t,
          );
        }
      }
    }

    canvas.restore();

    // Transitions layered cleanly over scene cuts.
    if (t >= 3.25 && t <= 3.75) {
      drawForgeTransition(
        canvas,
        size,
        subProgress(t, 3.25, 3.75),
        'terminal-clear',
        palette,
        scale: s,
      );
    }
    if (t >= 7.25 && t <= 7.75) {
      drawForgeTransition(
        canvas,
        size,
        subProgress(t, 7.25, 7.75),
        'scan-wipe',
        palette,
        scale: s,
      );
    }
  }
}
