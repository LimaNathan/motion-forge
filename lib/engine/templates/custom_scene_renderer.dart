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
}
