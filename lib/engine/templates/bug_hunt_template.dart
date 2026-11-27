import 'dart:math' as math;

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

/// Bug-hunt template (`ambar` + subtle CRT `scanlines` + `crtVignette`, 12.0s):
/// `ERROR` scrambleDecode -> 8-line syntaxFade + snap-zoom + focus-pull ->
/// `errorSquiggle` + `[ null ref ]` crosshair -> `block-glitch` ->
/// fixed line (`cursorJump` + `typewriter`) -> `✓ 12 passed` -> closing line.
abstract final class BugHuntTemplate {
  static const double defaultDuration = 12.0;
  static const String defaultPalette = 'ambar';

  static const Map<String, bool> defaultTextures = {
    'dotGrid': true,
    'scanlines': true,
    'filmNoise': true,
    'crtVignette': true,
    'gridPulse': false,
  };

  static List<ForgeSfxEvent> buildSfxEvents(ForgeSceneDocument scene) {
    return const [
      ForgeSfxEvent(time: 0.15, type: 'glitch-burst', gain: 0.55),
      ForgeSfxEvent(time: 1.40, type: 'relay-tick', gain: 0.55),
      ForgeSfxEvent(time: 3.40, type: 'terminal-beep', gain: 0.65),
      ForgeSfxEvent(time: 5.50, type: 'glitch-burst', gain: 0.70),
      ForgeSfxEvent(time: 6.20, type: 'key-click', gain: 0.50),
      ForgeSfxEvent(time: 6.50, type: 'key-click', gain: 0.50),
      ForgeSfxEvent(time: 6.80, type: 'key-click', gain: 0.50),
      ForgeSfxEvent(time: 8.30, type: 'terminal-beep', gain: 0.75),
      ForgeSfxEvent(time: 9.75, type: 'relay-tick', gain: 0.60),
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
    final defaults = ForgeSceneDocument.forTemplate('bug-hunt').data;
    final data = {...defaults, ...scene.data};
    final s = grid.scale;
    final ts = grid.typeScale;

    final tag = TemplateHelpers.str(data, 'tag', '[ 03 / BUG HUNT ]');
    final headline = TemplateHelpers.str(data, 'headline', 'ERROR');
    final codeLines = TemplateHelpers.strList(
      data,
      'codeLines',
      const [
        'async function calcTotal(cart) {',
        '  const items = cart.items;',
        '  const coupon = cart.coupon;',
        '  const base = sum(items);',
        '  const off = coupon.percent;',
        '  return base - (base * off);',
        '}',
        '// TypeError at line 5',
      ],
    );
    final focusLine = TemplateHelpers.intVal(data, 'focusLine', 5);
    final bugBadge = TemplateHelpers.str(data, 'bugBadge', '[ null ref ]');
    final fixedLine =
        TemplateHelpers.str(data, 'fixedLine', '  const off = coupon?.percent ?? 0;');
    final testsBadge = TemplateHelpers.str(data, 'testsBadge', '✓ 12 passed');
    final closing =
        TemplateHelpers.str(data, 'closing', 'Bug resolvido em 1 linha.');

    grid.drawOverlay(canvas, palette, opacity: 0.55);

    final left = grid.colX(0);
    final width = grid.colW(grid.columns);
    final mainWidth = grid.isHorizontal ? grid.colW(9) : width;

    final headerOffset =
        grid.isVertical ? 62.0 * s : (grid.isHorizontal ? 54.0 * s : 52.0 * s);
    final baseLineH =
        grid.isVertical ? 48.0 * s : (grid.isHorizontal ? 44.0 * s : 38.0 * s);
    final codeFontSize =
        (grid.isVertical ? 21.0 : (grid.isHorizontal ? 20.0 : 18.5)) * ts;
    final lineCount = math.max(1, codeLines.length);
    final neededPanelH = headerOffset + lineCount * baseLineH + 22 * s;

    final codePanel = grid.isVertical
        ? grid.clampRectToSafe(
            Rect.fromLTWH(
              left,
              grid.rowY(2.2),
              mainWidth,
              math.max(grid.rowHeight * 5.2, neededPanelH),
            ),
          )
        : grid.isSquare
            ? grid.clampRectToSafe(
                Rect.fromLTWH(
                  left,
                  grid.yFrac(0.18),
                  mainWidth,
                  math.min(
                    grid.hFrac(0.60),
                    math.max(grid.hFrac(0.36), neededPanelH),
                  ),
                ),
              )
            : grid.clampRectToSafe(
                Rect.fromLTWH(
                  left,
                  grid.yFrac(0.18),
                  mainWidth,
                  math.min(
                    grid.hFrac(0.76),
                    math.max(grid.hFrac(0.42), neededPanelH),
                  ),
                ),
              );

    final lineH = grid.isVertical
        ? baseLineH
        : math.min(
            baseLineH,
            math.max(20.0 * s, (codePanel.height - headerOffset - 16 * s) / lineCount),
          );
    final codeStartY = codePanel.top + headerOffset;
    final focusRowRect = Rect.fromLTWH(
      codePanel.left + 12 * s,
      codeStartY + (focusLine - 1) * lineH - 4 * s,
      codePanel.width - 24 * s,
      lineH + 8 * s,
    );

    canvas.save();
    if (t >= 3.1 && t < 5.7) {
      applyForgeCamera(
        canvas,
        size,
        t,
        ForgeCameraSpec(
          type: 'snap-zoom',
          strength: 0.9,
          progress: subProgress(t, 3.1, 3.7),
          focusRect: focusRowRect,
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

    // Scramble ERROR headline at top.
    final headlinePos = Offset(
      left,
      grid.isVertical ? grid.rowY(0.9) : grid.yFrac(0.08),
    );
    final headlineSize =
        (grid.isVertical ? 72 : (grid.isHorizontal ? 60 : 54)) * ts;
    drawScrambleDecode(
      canvas,
      headline,
      headlinePos,
      palette.headingStyle(
        fontSize: headlineSize,
        color: t < 5.7 ? palette.error : palette.accent,
      ),
      subProgress(t, 0.1, 1.05),
      seed: 109,
      maxWidth: mainWidth,
      scrambleColor: palette.accent,
    );

    // Code block (ACT 1 & ACT 2: lines 1..8, then line 5 rewritten after block-glitch).
    if (t >= 1.15 && t < 9.5) {
      TemplateHelpers.drawTerminalFrame(
        canvas,
        codePanel,
        palette,
        s,
        title: 'checkout.ts',
        borderColor: t < 5.7 ? palette.error.withValues(alpha: 0.65) : palette.accent,
      );

      final isFixed = t >= 5.7;
      final renderedLines = List<String>.from(codeLines);
      if (isFixed && focusLine - 1 < renderedLines.length) {
        renderedLines[focusLine - 1] = '';
      }

      final codeStyle = palette.monoStyle(fontSize: codeFontSize);
      drawSyntaxFade(
        canvas,
        renderedLines,
        Offset(codePanel.left + 14 * s, codeStartY),
        codePanel.width - 28 * s,
        lineH,
        codeStyle,
        palette,
        subProgress(t, 1.15, 2.7),
        highlightLine: focusLine,
      );

      if (!isFixed && t >= 3.2) {
        // Focus-pull dimming everything outside focusRowRect.
        drawFocusPull(
          canvas,
          size,
          focusRowRect,
          subProgress(t, 3.2, 3.75) * 0.85,
          palette.bg,
          borderColor: palette.error,
        );

        final focusText = (focusLine - 1 >= 0 && focusLine - 1 < codeLines.length)
            ? codeLines[focusLine - 1]
            : '';
        final focusPainter = TextPainter(
          text: TextSpan(text: focusText, style: codeStyle),
          textDirection: TextDirection.ltr,
          maxLines: 1,
        )..layout(maxWidth: math.max(40.0, codePanel.width - 140 * s));

        final squiggleStartX = codePanel.left + 110 * s;
        final maxSquiggleW = math.min(
          460.0 * s,
          math.max(40.0 * s, codePanel.right - squiggleStartX - 20 * s),
        );
        final squiggleW = grid.isVertical
            ? math.min(maxSquiggleW, codePanel.width * 0.52)
            : math.min(maxSquiggleW, math.max(80.0 * s, focusPainter.width));

        final squiggleY = focusRowRect.bottom - 6 * s;
        drawErrorSquiggle(
          canvas,
          Offset(squiggleStartX, squiggleY),
          squiggleW,
          subProgress(t, 3.4, 4.15),
          palette.error,
          amplitude: 3.0 * s,
          wavelength: 10.0 * s,
          strokeWidth: 2.5 * s,
        );

        final badgePos = grid.isHorizontal
            ? Offset(grid.colX(9), codePanel.top + 12 * s)
            : Offset(
                left,
                grid.isVertical
                    ? codePanel.bottom + 24 * s
                    : math.min(
                        codePanel.bottom + 20 * s,
                        grid.safeRect.bottom - 52 * s,
                      ),
              );
        final badgeBox = drawDeltaBadge(
          canvas,
          bugBadge,
          badgePos,
          palette,
          subProgress(t, 3.85, 4.45),
          s,
          isPositive: false,
        );
        if (t >= 4.0) {
          grid.drawCrosshairCorners(
            canvas,
            badgeBox.inflate(8 * s),
            12 * s,
            palette.error,
            2.0 * s,
          );
        }
      }

      if (isFixed) {
        final gutterOffset = codeFontSize * 2.6 + 12.0;
        final lineStartX = grid.isVertical
            ? codePanel.left + 86 * s
            : codePanel.left + 14 * s + gutterOffset;
        final lineTop = codeStartY + (focusLine - 1) * lineH;

        // Cursor jumps from previous line down to line 5 then types fix.
        if (t < 6.3) {
          drawCursorJump(
            canvas,
            Offset(lineStartX, lineTop - lineH * 2),
            Offset(lineStartX, lineTop + 8 * s),
            26 * s,
            subProgress(t, 5.75, 6.2),
            palette.accent,
            width: 3.5 * s,
          );
        } else {
          drawTypewriter(
            canvas,
            fixedLine,
            Offset(lineStartX, lineTop + 8 * s),
            palette.monoStyle(
              fontSize: codeFontSize,
              fontWeight: FontWeight.w600,
              color: palette.accent,
            ),
            subProgress(t, 6.2, 7.6),
            maxWidth: math.max(40.0, codePanel.right - lineStartX - 16 * s),
            showCaret: t < 8.1,
            caretColor: palette.accent,
            t: t,
          );
        }
      }
    }

    // Tests badge + closing punchline.
    if (t >= 8.0) {
      final Offset passPos;
      if (t >= 9.5) {
        passPos = Offset(
          left,
          grid.isVertical ? grid.rowY(2.6) : grid.yFrac(0.24),
        );
      } else if (grid.isHorizontal) {
        passPos = Offset(grid.colX(9), codePanel.top + 12 * s);
      } else {
        passPos = Offset(
          left,
          grid.isVertical
              ? codePanel.bottom + 24 * s
              : math.min(
                  codePanel.bottom + 20 * s,
                  grid.safeRect.bottom - 52 * s,
                ),
        );
      }
      final cascade = staggerCascade(0, t - 8.0, step: 0.08, duration: 0.45);
      drawDeltaBadge(
        canvas,
        testsBadge,
        passPos,
        palette,
        cascade,
        s,
        isPositive: true,
      );
    }

    if (t >= 9.4) {
      drawMaskReveal(
        canvas,
        closing,
        Offset(left, grid.isVertical ? grid.rowY(4.2) : grid.yFrac(0.38)),
        palette.headingStyle(
          fontSize: (grid.isVertical ? 58 : 56) * ts,
          color: palette.fg,
        ),
        subProgress(t, 9.4, 10.3),
        maxWidth: width,
      );
    }

    canvas.restore();

    if (t >= 5.4 && t <= 5.9) {
      drawForgeTransition(
        canvas,
        size,
        subProgress(t, 5.4, 5.9),
        'block-glitch',
        palette,
        scale: s,
      );
    }
  }
}
