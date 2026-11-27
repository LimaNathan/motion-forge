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

/// Deploy template (`fosforo` + `dotGrid` + `gridPulse`, 12.0s):
/// `v2.0` (`odometer`) -> `iris-square` -> 4-item `+` changelog (`diffLineIn`, `staggerCascade`) ->
/// `scan-wipe` -> Deploy bar 0->100% with background log (`barRace`, `syntaxFade`, `focus-pull`) ->
/// `DEPLOYED` with crosshair corners (`trackingCollapse`, `dampedSettle`) ->
/// `> npm i motion-forge@2.0_` (`typewriter`, `caretBlink`).
abstract final class DeployTemplate {
  static const double defaultDuration = 12.0;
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
      ForgeSfxEvent(time: 0.15, type: 'relay-tick', gain: 0.60),
      ForgeSfxEvent(time: 1.50, type: 'relay-tick', gain: 0.70),
      ForgeSfxEvent(time: 2.30, type: 'key-click', gain: 0.45),
      ForgeSfxEvent(time: 2.70, type: 'key-click', gain: 0.45),
      ForgeSfxEvent(time: 3.10, type: 'key-click', gain: 0.45),
      ForgeSfxEvent(time: 5.05, type: 'relay-tick', gain: 0.65),
      ForgeSfxEvent(time: 8.15, type: 'terminal-beep', gain: 0.80),
      ForgeSfxEvent(time: 9.75, type: 'key-click', gain: 0.45),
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
    final defaults = ForgeSceneDocument.forTemplate('deploy').data;
    final data = {...defaults, ...scene.data};
    final s = grid.scale;
    final ts = grid.typeScale;

    final tag = TemplateHelpers.str(data, 'tag', '[ 05 / RELEASE ]');
    final versionMajor = TemplateHelpers.intVal(data, 'versionMajor', 2);
    final versionMinor = TemplateHelpers.intVal(data, 'versionMinor', 0);
    final changelog = TemplateHelpers.strList(
      data,
      'changelog',
      const [
        'motor nativo Canvas + PictureRecorder',
        'exportação MP4 via pipe rawRgba',
        'sintetizador SFX PCM 16-bit',
        '4 paletas técnicas + grade Reels',
      ],
    );
    final deployLogs = TemplateHelpers.strList(
      data,
      'deployLogs',
      const [
        '[build] compiling engine...',
        '[test]  18/18 specs green',
        '[pack]  verifying checksum',
        '[edge]  promoting release v2.0',
      ],
    );
    final status = TemplateHelpers.str(data, 'status', 'DEPLOYED');
    final cta = TemplateHelpers.str(data, 'cta', '> npm i motion-forge@2.0_');

    grid.drawOverlay(canvas, palette, opacity: 0.65);

    final left = grid.colX(0);
    final width = grid.colW(grid.columns);

    canvas.save();
    grid.drawMonoTag(
      canvas,
      tag,
      Offset(left, grid.isVertical ? grid.rowY(0.15) : grid.yFrac(0.01)),
      palette,
      subProgress(t, 0.0, 0.5),
      s,
    );

    // ACT 1 (0.0 .. 1.85): v2.0 odometer hero.
    if (t < 1.95) {
      drawOdometer(
        canvas,
        1.0,
        versionMajor + versionMinor / 10.0,
        Offset(left, grid.isVertical ? grid.rowY(2.6) : grid.yFrac(0.28)),
        palette.headingStyle(
          fontSize: (grid.isVertical ? 150 : 140) * ts,
          fontWeight: FontWeight.w700,
          color: palette.accent,
        ),
        subProgress(t, 0.15, 1.35),
        prefix: 'v',
        decimals: 1,
      );
    }

    // ACT 2 (1.8 .. 5.25): 4-item '+' changelog via diffLineIn + staggerCascade.
    if (t >= 1.75 && t < 5.35) {
      final headerY = grid.isVertical
          ? grid.rowY(1.4)
          : (grid.isHorizontal ? grid.yFrac(0.14) : grid.yFrac(0.13));
      drawMaskReveal(
        canvas,
        'CHANGELOG v$versionMajor.$versionMinor',
        Offset(left, headerY),
        palette.monoStyle(
          fontSize: 24 * ts,
          fontWeight: FontWeight.w700,
          color: palette.muted,
          letterSpacing: 1.5 * s,
        ),
        subProgress(t, 1.85, 2.35),
        maxWidth: width,
      );

      final localT = t - 2.15;
      if (grid.isHorizontal) {
        // 2x2 grid (col 0..5 and col 6..11) for the 4 '+' changelog items.
        final lineH = 84.0 * s;
        final baseY = grid.yFrac(0.28);
        for (var i = 0; i < changelog.length && i < 4; i++) {
          final itemT = staggerCascade(i, localT, step: 0.18, duration: 0.45)
              .clamp(0.0, 1.0);
          final colIdx = (i % 2) * 6;
          final rowIdx = i ~/ 2;
          drawDiffLineIn(
            canvas,
            '+',
            changelog[i],
            Offset(grid.colX(colIdx), baseY + rowIdx * (lineH + 28 * s)),
            grid.colW(6),
            lineH,
            palette.monoStyle(fontSize: 21 * ts),
            palette,
            itemT,
          );
        }
      } else {
        final lineH = grid.isVertical ? 74.0 * s : 68.0 * s;
        final baseY = grid.isVertical ? grid.rowY(2.4) : grid.yFrac(0.24);
        for (var i = 0; i < changelog.length && i < 4; i++) {
          final itemT = staggerCascade(i, localT, step: 0.18, duration: 0.45)
              .clamp(0.0, 1.0);
          drawDiffLineIn(
            canvas,
            '+',
            changelog[i],
            Offset(left, baseY + i * (lineH + 14 * s)),
            width,
            lineH,
            palette.monoStyle(fontSize: (grid.isVertical ? 21 : 20) * ts),
            palette,
            itemT,
          );
        }
      }
    }

    // ACT 3 (5.25 .. 8.3): Deploy bar 0->100% with background log + focus-pull.
    if (t >= 5.2 && t < 8.4) {
      final Rect logRect;
      final Rect barRect;
      final double logLineH;

      if (grid.isHorizontal) {
        // deploy.log on left (col 0..6), RELEASE PIPELINE on right (col 7..11).
        logRect = grid.clampRectToSafe(
          Rect.fromLTWH(
            grid.colX(0),
            grid.yFrac(0.20),
            grid.colW(7),
            grid.hFrac(0.48),
          ),
        );
        barRect = grid.clampRectToSafe(
          Rect.fromLTWH(
            grid.colX(7),
            grid.yFrac(0.30),
            grid.colW(5),
            grid.hFrac(0.26),
          ),
        );
        logLineH = 48.0 * s;
      } else if (grid.isSquare) {
        logRect = grid.clampRectToSafe(
          Rect.fromLTWH(left, grid.yFrac(0.14), width, grid.hFrac(0.38)),
        );
        barRect = grid.clampRectToSafe(
          Rect.fromLTWH(left, grid.yFrac(0.60), width, grid.hFrac(0.22)),
        );
        logLineH = 40.0 * s;
      } else {
        logRect = Rect.fromLTWH(
          left,
          grid.rowY(1.8),
          width,
          grid.rowHeight * 3.2,
        );
        barRect = Rect.fromLTWH(
          left,
          grid.rowY(5.6),
          width,
          grid.rowHeight * 1.4,
        );
        logLineH = 44.0 * s;
      }

      TemplateHelpers.drawTerminalFrame(
        canvas,
        logRect,
        palette,
        s,
        title: 'deploy.log',
      );
      drawSyntaxFade(
        canvas,
        deployLogs,
        Offset(logRect.left + 12 * s, logRect.top + 54 * s),
        logRect.width - 24 * s,
        logLineH,
        palette.monoStyle(fontSize: 19 * ts),
        palette,
        subProgress(t, 5.35, 6.9),
      );

      final progressPct = (easeOutCubic(subProgress(t, 5.5, 7.8)) * 100).round();
      drawFocusPull(
        canvas,
        size,
        barRect.inflate(14 * s),
        subProgress(t, 5.6, 6.2) * 0.72,
        palette.bg,
        borderColor: palette.accent,
      );

      drawBarRace(
        canvas,
        barRect,
        [
          ForgeBarItem(
            label: 'RELEASE PIPELINE',
            value: progressPct.toDouble(),
            maxValue: 100.0,
            color: palette.accent,
            valueText: '$progressPct%',
          ),
        ],
        palette,
        subProgress(t, 5.5, 7.8),
        s,
      );
    }

    // ACT 4 (8.15 .. 12.0): DEPLOYED with crosshair corners + CTA.
    if (t >= 8.15) {
      final deployT = subProgress(t, 8.2, 9.2);
      final settle = dampedSettle(deployT, duration: 0.65, overshoot: 0.06);

      canvas.save();
      final boxRect = grid.isVertical
          ? Rect.fromLTWH(
              left,
              grid.rowY(3.1),
              width,
              grid.rowHeight * 2.0,
            )
          : grid.clampRectToSafe(
              Rect.fromLTWH(
                left,
                grid.yFrac(0.24),
                width,
                grid.hFrac(grid.isHorizontal ? 0.36 : 0.30),
              ),
            );
      canvas.translate(boxRect.center.dx, boxRect.center.dy);
      final pop = lerpNum(0.92, 1.0, settle);
      canvas.scale(pop, pop);
      canvas.translate(-boxRect.center.dx, -boxRect.center.dy);

      canvas.drawRect(boxRect, Paint()..color = palette.accentSoft);
      grid.drawCrosshairCorners(
        canvas,
        boxRect,
        24 * s,
        palette.accent,
        3.0 * s,
      );

      final statusStyle = palette.headingStyle(
        fontSize: 66 * ts,
        fontWeight: FontWeight.w700,
        color: palette.accent,
      );
      final statusTop = grid.isVertical
          ? boxRect.top + 48 * s
          : boxRect.top +
              (boxRect.height -
                      (TextPainter(
                        text: TextSpan(
                          text: status,
                          style: statusStyle.copyWith(letterSpacing: 2 * s),
                        ),
                        textDirection: TextDirection.ltr,
                      )..layout(maxWidth: boxRect.width - 56 * s))
                          .height) *
                  0.5;

      drawTrackingCollapse(
        canvas,
        status,
        Offset(boxRect.left + 28 * s, statusTop),
        statusStyle,
        deployT,
        initialSpacing: 22 * s,
        finalSpacing: 2 * s,
        maxWidth: boxRect.width - 56 * s,
      );
      canvas.restore();

      if (t >= 9.6) {
        final ctaY = grid.isVertical
            ? grid.rowY(7.4)
            : (grid.isHorizontal ? grid.yFrac(0.80) : grid.yFrac(0.76));
        drawTypewriter(
          canvas,
          cta,
          Offset(left, ctaY),
          palette.monoStyle(
            fontSize: 27 * ts,
            fontWeight: FontWeight.w700,
            color: palette.fg,
          ),
          subProgress(t, 9.6, 11.0),
          maxWidth: width,
          showCaret: true,
          caretColor: palette.accent,
          t: t,
        );
      }
    }

    canvas.restore();

    if (t >= 1.5 && t <= 2.1) {
      drawForgeTransition(
        canvas,
        size,
        subProgress(t, 1.5, 2.1),
        'iris-square',
        palette,
        scale: s,
      );
    }
    if (t >= 5.0 && t <= 5.5) {
      drawForgeTransition(
        canvas,
        size,
        subProgress(t, 5.0, 5.5),
        'scan-wipe',
        palette,
        scale: s,
      );
    }
  }
}
