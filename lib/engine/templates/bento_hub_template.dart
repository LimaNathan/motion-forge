import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../forge_3d.dart';
import '../forge_effects_visuals.dart';
import '../forge_grid.dart';
import '../forge_palettes.dart';
import '../forge_physics.dart';
import '../forge_scene_document.dart';
import '../forge_sfx_synth.dart';
import 'template_helpers.dart';

/// Bento Hub template (`fogo-editorial`, 13.0s):
/// 4-tile responsive Bento Grid with Hero Tile Rect Morphs for Tile B (KPI + line chart)
/// and Tile D (Isometric System), plus animated feed rows and 3D tilted emblem.
abstract final class BentoHubTemplate {
  static const double defaultDuration = 13.0;
  static const String defaultPalette = 'fogo-editorial';

  static const Map<String, bool> defaultTextures = {
    'dotGrid': false,
    'gridPulse': false,
    'scanlines': false,
    'filmNoise': false,
    'crtVignette': false,
  };

  static const Map<String, dynamic> defaultData = {
    'brand': 'AURA PAY',
    'headline': 'Modern Tools\nfor Modern\nFinance',
    'kpiValue': '\$2,463.48',
    'kpiDelta': '↗ 1.34% this month',
    'tooltipValue': '\$854.32',
    'tooltipBadge': '↗ 1.32%',
    'tooltipSub': 'for April 2026',
    'feedItems': [
      {'title': 'Cloud Cluster', 'sub': 'Today, 09:42', 'value': '-\$59.99'},
      {'title': 'Stripe Payout', 'sub': 'Today, 08:15', 'value': '\$187.50'},
      {'title': 'API Credits', 'sub': 'Jun 28, 10:22', 'value': '\$24.00'},
    ],
    'cta': 'Learn More →',
  };

  static List<ForgeSfxEvent> buildSfxEvents(ForgeSceneDocument scene) {
    return const [
      ForgeSfxEvent(time: 0.15, type: 'relay-tick', gain: 0.55),
      ForgeSfxEvent(time: 0.45, type: 'key-click', gain: 0.40),
      ForgeSfxEvent(time: 0.75, type: 'key-click', gain: 0.40),
      ForgeSfxEvent(time: 2.40, type: 'relay-tick', gain: 0.70),
      ForgeSfxEvent(time: 3.65, type: 'terminal-beep', gain: 0.65),
      ForgeSfxEvent(time: 5.30, type: 'relay-tick', gain: 0.55),
      ForgeSfxEvent(time: 6.00, type: 'relay-tick', gain: 0.70),
      ForgeSfxEvent(time: 7.20, type: 'key-click', gain: 0.50),
      ForgeSfxEvent(time: 9.10, type: 'relay-tick', gain: 0.55),
      ForgeSfxEvent(time: 10.20, type: 'terminal-beep', gain: 0.65),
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
    final s = grid.scale;
    final ts = grid.typeScale;

    final brand = TemplateHelpers.str(data, 'brand', 'AURA PAY');
    final headline =
        TemplateHelpers.str(data, 'headline', 'Modern Tools\nfor Modern\nFinance');
    final kpiValue = TemplateHelpers.str(data, 'kpiValue', '\$2,463.48');
    final kpiDelta = TemplateHelpers.str(data, 'kpiDelta', '↗ 1.34% this month');
    final tooltipValue = TemplateHelpers.str(data, 'tooltipValue', '\$854.32');
    final tooltipBadge = TemplateHelpers.str(data, 'tooltipBadge', '↗ 1.32%');
    final tooltipSub = TemplateHelpers.str(data, 'tooltipSub', 'for April 2026');
    final cta = TemplateHelpers.str(data, 'cta', 'Learn More →');
    final rawFeed = TemplateHelpers.mapList(data, 'feedItems');
    final feedItems = rawFeed.isNotEmpty
        ? rawFeed
        : (defaultData['feedItems'] as List)
            .whereType<Map>()
            .map((m) => Map<String, dynamic>.from(m))
            .toList();

    final safe = grid.safeRect;
    final gap = 16.0 * s;

    // Responsive 4-tile layout rects.
    late final Rect slotA;
    late final Rect slotB;
    late final Rect slotC;
    late final Rect slotD;

    if (grid.isHorizontal) {
      final leftW = safe.width * 0.37;
      final rightX = safe.left + leftW + gap;
      final rightW = safe.width - leftW - gap;
      final topH = safe.height * 0.54;
      final botY = safe.top + topH + gap;
      final botH = safe.height - topH - gap;
      final cW = rightW * 0.55;
      final dW = rightW - cW - gap;

      slotA = Rect.fromLTWH(safe.left, safe.top, leftW, safe.height);
      slotB = Rect.fromLTWH(rightX, safe.top, rightW, topH);
      slotC = Rect.fromLTWH(rightX, botY, cW, botH);
      slotD = Rect.fromLTWH(rightX + cW + gap, botY, dW, botH);
    } else if (grid.isSquare) {
      final halfW = (safe.width - gap) * 0.5;
      final halfH = (safe.height - gap) * 0.5;
      slotA = Rect.fromLTWH(safe.left, safe.top, halfW, halfH);
      slotB = Rect.fromLTWH(safe.left + halfW + gap, safe.top, halfW, halfH);
      slotC = Rect.fromLTWH(safe.left, safe.top + halfH + gap, halfW, halfH);
      slotD = Rect.fromLTWH(
        safe.left + halfW + gap,
        safe.top + halfH + gap,
        halfW,
        halfH,
      );
    } else {
      // Vertical 9:16: Row1 (A + D), Row2 (B full width), Row3 (C full width).
      final r1H = safe.height * 0.29;
      final r2H = safe.height * 0.35;
      final r3H = safe.height - r1H - r2H - gap * 2;
      final aW = (safe.width - gap) * 0.58;
      final dW = safe.width - aW - gap;

      slotA = Rect.fromLTWH(safe.left, safe.top, aW, r1H);
      slotD = Rect.fromLTWH(safe.left + aW + gap, safe.top, dW, r1H);
      slotB = Rect.fromLTWH(safe.left, safe.top + r1H + gap, safe.width, r2H);
      slotC = Rect.fromLTWH(
        safe.left,
        safe.top + r1H + r2H + gap * 2,
        safe.width,
        r3H,
      );
    }

    // Compute Hero Tile Rect Morph weights.
    double expandWeight(double start, double peakIn, double peakOut, double end) {
      if (t <= start || t >= end) return 0.0;
      if (t < peakIn) return easeInOutQuart(subProgress(t, start, peakIn));
      if (t <= peakOut) return 1.0;
      return 1.0 - easeInOutQuart(subProgress(t, peakOut, end));
    }

    final bExpand = expandWeight(2.4, 3.15, 5.25, 6.0);
    final dExpand = expandWeight(6.0, 6.75, 9.05, 9.8);

    // Base staggered entrance (0.0 .. 2.4s).
    final enterA = staggerCascade(0, t * 0.9, step: 0.14, duration: 0.65).clamp(0.0, 1.0);
    final enterB = staggerCascade(1, t * 0.9, step: 0.14, duration: 0.65).clamp(0.0, 1.0);
    final enterC = staggerCascade(2, t * 0.9, step: 0.14, duration: 0.65).clamp(0.0, 1.0);
    final enterD = staggerCascade(3, t * 0.9, step: 0.14, duration: 0.65).clamp(0.0, 1.0);

    final heroMaxExpand = math.max(bExpand, dExpand);

    // Paint base tiles first (excluding whichever tile currently has z-priority).
    void paintTileById(String id) {
      switch (id) {
        case 'A':
          _paintTileA(
            canvas,
            slotA,
            palette,
            brand,
            headline,
            cta,
            enterA,
            t,
            s,
            ts,
          );
        case 'B':
          final rectB = Rect.lerp(slotB, safe, bExpand)!;
          _paintTileB(
            canvas,
            rectB,
            palette,
            kpiValue,
            kpiDelta,
            tooltipValue,
            tooltipBadge,
            tooltipSub,
            enterB,
            bExpand,
            t,
            s,
            ts,
          );
        case 'C':
          _paintTileC(
            canvas,
            slotC,
            palette,
            feedItems,
            enterC,
            t,
            s,
            ts,
          );
        case 'D':
          final rectD = Rect.lerp(slotD, safe, dExpand)!;
          _paintTileD(
            canvas,
            rectD,
            palette,
            enterD,
            dExpand,
            t,
            s,
            ts,
          );
      }
    }

    final order = bExpand > 0.001
        ? const ['A', 'C', 'D']
        : dExpand > 0.001
            ? const ['A', 'B', 'C']
            : const ['A', 'B', 'C', 'D'];

    for (final id in order) {
      paintTileById(id);
    }

    // Dim underlying tiles smoothly when a hero tile expands.
    if (heroMaxExpand > 0.01) {
      canvas.drawRect(
        Offset.zero & size,
        Paint()..color = palette.bg.withValues(alpha: 0.72 * heroMaxExpand),
      );
      if (bExpand > 0.001) {
        paintTileById('B');
      } else if (dExpand > 0.001) {
        paintTileById('D');
      }
    }
  }

  static void _paintTileA(
    Canvas canvas,
    Rect rect,
    ForgePalette palette,
    String brand,
    String headline,
    String cta,
    double enter,
    double t,
    double s,
    double ts,
  ) {
    if (enter <= 0.01) return;
    final animRect = rect.shift(Offset(0.0, (1.0 - enter) * 24.0 * s));
    final radius = 24.0 * s;
    final rrect = RRect.fromRectAndRadius(animRect, Radius.circular(radius));

    canvas.save();
    canvas.clipRRect(rrect);

    // Deep crimson -> warm amber gradient.
    canvas.drawRect(
      animRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF540905),
            Color(0xFFB32E0F),
            Color(0xFFF46B2A),
          ],
          stops: [0.0, 0.56, 1.0],
        ).createShader(animRect),
    );

    // Floating 3D tilted metallic emblem card in upper-right.
    final emblemSize = math.min(animRect.width, animRect.height) * 0.30;
    final emblemRect = Rect.fromLTWH(
      animRect.right - emblemSize - 18.0 * s,
      animRect.top + 18.0 * s,
      emblemSize,
      emblemSize * 0.72,
    );
    final tiltPhase = t >= 9.8 ? (t - 9.8) * 1.8 : t * 0.9;
    paintTiltedPlane3D(
      canvas,
      emblemRect,
      rotateX: 0.16 + math.sin(tiltPhase) * 0.08,
      rotateY: -0.22 + math.cos(tiltPhase * 0.85) * 0.10,
      cornerRadius: 12.0 * s,
      shadowColor: const Color(0x55000000),
      paintContent: (c, local) {
        c.drawRect(
          local,
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFFFFE5D4),
                Color(0xFFF46B2A),
                Color(0xFF7B1B0A),
              ],
            ).createShader(local),
        );
        c.drawCircle(
          Offset(local.left + local.width * 0.28, local.center.dy),
          local.height * 0.22,
          Paint()..color = const Color(0xCCFFF6F0),
        );
        c.drawCircle(
          Offset(local.left + local.width * 0.44, local.center.dy),
          local.height * 0.22,
          Paint()
            ..color = const Color(0x99FFF6F0)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6 * s,
        );
      },
    );

    // Brand tag top-left.
    final brandTp = TextPainter(
      text: TextSpan(
        text: brand,
        style: palette.monoStyle(
          fontSize: math.max(11.0, 14.0 * ts),
          fontWeight: FontWeight.w700,
          color: palette.fg.withValues(alpha: 0.88),
          letterSpacing: 1.4,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: animRect.width - emblemSize - 42.0 * s);
    brandTp.paint(canvas, Offset(animRect.left + 22.0 * s, animRect.top + 22.0 * s));

    // Headline.
    final compact = animRect.height < 360.0 * s;
    final headSize = (compact ? 30.0 : 42.0) * ts;
    final headTp = TextPainter(
      text: TextSpan(
        text: headline,
        style: palette.headingStyle(
          fontSize: headSize,
          fontWeight: FontWeight.w700,
          color: palette.fg,
          height: 1.08,
          letterSpacing: -0.9,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 4,
    )..layout(maxWidth: animRect.width - 44.0 * s);

    // CTA pill at bottom-left.
    final ctaTp = TextPainter(
      text: TextSpan(
        text: cta,
        style: palette.monoStyle(
          fontSize: math.max(11.0, 14.0 * ts),
          fontWeight: FontWeight.w700,
          color: const Color(0xFF2D0501),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final ctaPadX = 16.0 * s;
    final ctaPadY = 9.0 * s;
    final ctaPulse = t >= 9.8 ? 1.0 + 0.03 * math.sin((t - 9.8) * 4.0) : 1.0;
    final ctaRect = Rect.fromLTWH(
      animRect.left + 22.0 * s,
      animRect.bottom - 20.0 * s - (ctaTp.height + ctaPadY * 2),
      (ctaTp.width + ctaPadX * 2) * ctaPulse,
      ctaTp.height + ctaPadY * 2,
    );

    final headY = math.max(
      brandTp.height + animRect.top + 36.0 * s,
      ctaRect.top - headTp.height - 16.0 * s,
    );
    headTp.paint(canvas, Offset(animRect.left + 22.0 * s, headY));

    canvas.drawRRect(
      RRect.fromRectAndRadius(ctaRect, Radius.circular(ctaRect.height * 0.5)),
      Paint()..color = palette.fg,
    );
    ctaTp.paint(
      canvas,
      Offset(ctaRect.left + ctaPadX, ctaRect.top + ctaPadY),
    );

    canvas.restore();

    canvas.drawRRect(
      rrect,
      Paint()
        ..color = palette.fg.withValues(alpha: 0.16 * enter)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2 * s,
    );
  }

  static void _paintTileB(
    Canvas canvas,
    Rect rect,
    ForgePalette palette,
    String kpiValue,
    String kpiDelta,
    String tooltipValue,
    String tooltipBadge,
    String tooltipSub,
    double enter,
    double expand,
    double t,
    double s,
    double ts,
  ) {
    if (enter <= 0.01) return;
    final animRect = rect.shift(Offset(0.0, (1.0 - enter) * 24.0 * s));
    final radius = lerpNum(24.0 * s, 28.0 * s, expand);
    final rrect = RRect.fromRectAndRadius(animRect, Radius.circular(radius));

    canvas.save();
    canvas.clipRRect(rrect);
    canvas.drawRect(animRect, Paint()..color = const Color(0xFF1A0806));

    final pad = lerpNum(20.0 * s, 36.0 * s, expand);

    // Glass pill delta badge.
    final deltaTp = TextPainter(
      text: TextSpan(
        text: kpiDelta,
        style: palette.monoStyle(
          fontSize: lerpNum(12.0, 16.0, expand) * ts,
          fontWeight: FontWeight.w600,
          color: palette.accent,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: animRect.width - pad * 2);

    final pillRect = Rect.fromLTWH(
      animRect.left + pad,
      animRect.top + pad,
      deltaTp.width + 20.0 * s,
      deltaTp.height + 10.0 * s,
    );
    drawFrostedGlassCard(
      canvas,
      pillRect,
      radius: pillRect.height * 0.5,
      tint: palette.accent,
      tintOpacity: 0.14,
      borderOpacity: 0.35,
    );
    deltaTp.paint(canvas, Offset(pillRect.left + 10.0 * s, pillRect.top + 5.0 * s));

    // Giant KPI value with dimmed decimal portion.
    final dotIdx = kpiValue.indexOf('.');
    final mainPart = dotIdx >= 0 ? kpiValue.substring(0, dotIdx) : kpiValue;
    final decPart = dotIdx >= 0 ? kpiValue.substring(dotIdx) : '';
    final kpiFontSize = lerpNum(
          animRect.height < 340.0 * s ? 38.0 : 46.0,
          76.0,
          expand,
        ) *
        ts;

    final kpiTp = TextPainter(
      text: TextSpan(
        children: [
          TextSpan(
            text: mainPart,
            style: palette.headingStyle(
              fontSize: kpiFontSize,
              fontWeight: FontWeight.w700,
              color: palette.fg,
              height: 1.0,
            ),
          ),
          if (decPart.isNotEmpty)
            TextSpan(
              text: decPart,
              style: palette.headingStyle(
                fontSize: kpiFontSize,
                fontWeight: FontWeight.w700,
                color: palette.fg.withValues(alpha: 0.44),
                height: 1.0,
              ),
            ),
        ],
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: animRect.width - pad * 2);

    final kpiY = pillRect.bottom + lerpNum(10.0 * s, 16.0 * s, expand);
    kpiTp.paint(canvas, Offset(animRect.left + pad, kpiY));

    // Line chart + tooltip.
    final chartTop = kpiY + kpiTp.height + lerpNum(8.0 * s, 16.0 * s, expand);
    final chartRect = Rect.fromLTRB(
      animRect.left + pad * 0.65,
      chartTop,
      animRect.right - pad * 0.65,
      animRect.bottom - pad * 0.75,
    );

    if (chartRect.height > 60.0 * s) {
      final chartProgress = t < 2.4
          ? easeOutCubic(subProgress(t, 0.7, 2.2)) * 0.78
          : (t < 6.0 ? clamp01(0.78 + subProgress(t, 3.0, 4.4) * 0.22) : 1.0);
      drawLineChartWithTooltip(
        canvas,
        chartRect,
        values: const [1280, 1520, 1410, 1980, 1854, 2463],
        labels: const ['Nov', 'Dec', 'Jan', 'Feb', 'Mar', 'Apr'],
        progress: chartProgress,
        highlightIndex: 4,
        tooltipValue: tooltipValue,
        tooltipBadge: tooltipBadge,
        tooltipSub: tooltipSub,
        palette: palette,
        scale: lerpNum(s * 0.85, s * 1.15, expand),
      );
    }

    canvas.restore();

    canvas.drawRRect(
      rrect,
      Paint()
        ..color = palette.accent.withValues(alpha: (0.28 + 0.45 * expand) * enter)
        ..style = PaintingStyle.stroke
        ..strokeWidth = lerpNum(1.2, 2.0, expand) * s,
    );
  }

  static void _paintTileC(
    Canvas canvas,
    Rect rect,
    ForgePalette palette,
    List<Map<String, dynamic>> feedItems,
    double enter,
    double t,
    double s,
    double ts,
  ) {
    if (enter <= 0.01) return;
    final animRect = rect.shift(Offset(0.0, (1.0 - enter) * 24.0 * s));
    final rrect = RRect.fromRectAndRadius(animRect, Radius.circular(24.0 * s));

    canvas.save();
    canvas.clipRRect(rrect);
    canvas.drawRect(animRect, Paint()..color = const Color(0xFFF3EFEA));

    final pad = 18.0 * s;
    final hdrTp = TextPainter(
      text: TextSpan(
        text: 'LIVE FEED',
        style: palette.monoStyle(
          fontSize: math.max(10.0, 12.5 * ts),
          fontWeight: FontWeight.w700,
          color: const Color(0xFF6B5B53),
          letterSpacing: 1.2,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    hdrTp.paint(canvas, Offset(animRect.left + pad, animRect.top + pad * 0.85));

    final listTop = animRect.top + pad * 0.85 + hdrTp.height + 10.0 * s;
    final availH = math.max(40.0, animRect.bottom - listTop - pad * 0.85);
    final rowCount = math.min(3, feedItems.length);
    final rowGap = 8.0 * s;
    final rowH = (availH - rowGap * (rowCount - 1)) / math.max(1, rowCount);

    for (var i = 0; i < rowCount; i++) {
      final item = feedItems[i];
      final title = (item['title'] as String?) ?? 'Item ${i + 1}';
      final sub = (item['sub'] as String?) ?? '';
      final val = (item['value'] as String?) ?? '';

      final rowStagger = staggerCascade(i, subProgress(t, 0.55, 2.1) * 1.4, step: 0.14)
          .clamp(0.0, 1.0);
      final breathePulse = t >= 9.8
          ? 0.5 + 0.5 * math.sin((t - 9.8) * 3.2 - i * 0.9)
          : 0.0;

      final rowRect = Rect.fromLTWH(
        animRect.left + pad,
        listTop + i * (rowH + rowGap) + (1.0 - rowStagger) * 14.0 * s,
        animRect.width - pad * 2,
        rowH,
      );
      final rowRRect = RRect.fromRectAndRadius(rowRect, Radius.circular(14.0 * s));

      canvas.save();
      canvas.drawRRect(
        rowRRect,
        Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: rowStagger),
      );
      if (breathePulse > 0.65) {
        canvas.drawRRect(
          rowRRect,
          Paint()
            ..color = palette.accent.withValues(alpha: (breathePulse - 0.65) * 0.7)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4 * s,
        );
      }

      final dotR = math.min(12.0 * s, rowH * 0.24);
      final dotCenter = Offset(rowRect.left + 14.0 * s + dotR, rowRect.center.dy);
      final isNeg = val.trim().startsWith('-');
      canvas.drawCircle(
        dotCenter,
        dotR,
        Paint()
          ..color = (isNeg ? palette.error : palette.accent)
              .withValues(alpha: 0.18 * rowStagger),
      );
      canvas.drawCircle(
        dotCenter,
        dotR * 0.42,
        Paint()
          ..color = (isNeg ? palette.error : palette.accent)
              .withValues(alpha: rowStagger),
      );

      final valTp = TextPainter(
        text: TextSpan(
          text: val,
          style: palette.monoStyle(
            fontSize: math.max(11.0, 14.5 * ts),
            fontWeight: FontWeight.w700,
            color: (isNeg ? const Color(0xFF1A1614) : const Color(0xFF15803D))
                .withValues(alpha: rowStagger),
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      valTp.paint(
        canvas,
        Offset(rowRect.right - 14.0 * s - valTp.width, rowRect.center.dy - valTp.height * 0.5),
      );

      final textLeft = dotCenter.dx + dotR + 10.0 * s;
      final textMaxW = math.max(20.0, rowRect.right - 22.0 * s - valTp.width - textLeft);

      final titleTp = TextPainter(
        text: TextSpan(
          text: title,
          style: palette.headingStyle(
            fontSize: math.max(12.0, 15.0 * ts),
            fontWeight: FontWeight.w700,
            color: const Color(0xFF1A1614).withValues(alpha: rowStagger),
            height: 1.1,
            letterSpacing: -0.2,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: textMaxW);

      final subTp = TextPainter(
        text: TextSpan(
          text: sub,
          style: palette.monoStyle(
            fontSize: math.max(9.5, 11.0 * ts),
            color: const Color(0xFF786B65).withValues(alpha: rowStagger),
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: textMaxW);

      final blockH = titleTp.height + subTp.height;
      final ty = rowRect.center.dy - blockH * 0.5;
      titleTp.paint(canvas, Offset(textLeft, ty));
      subTp.paint(canvas, Offset(textLeft, ty + titleTp.height));
      canvas.restore();
    }

    canvas.restore();
  }

  static void _paintTileD(
    Canvas canvas,
    Rect rect,
    ForgePalette palette,
    double enter,
    double expand,
    double t,
    double s,
    double ts,
  ) {
    if (enter <= 0.01) return;
    final animRect = rect.shift(Offset(0.0, (1.0 - enter) * 24.0 * s));
    final radius = lerpNum(24.0 * s, 28.0 * s, expand);
    final rrect = RRect.fromRectAndRadius(animRect, Radius.circular(radius));

    canvas.save();
    canvas.clipRRect(rrect);
    canvas.drawRect(animRect, Paint()..color = const Color(0xFF160705));

    final guideInset = lerpNum(18.0 * s, 44.0 * s, expand);
    drawConstructionGuides(
      canvas,
      animRect.deflate(guideInset),
      color: palette.accent,
      alpha: 0.24 + 0.14 * expand,
    );

    if (expand > 0.22) {
      // Expanded 3x2 isometric system grid.
      final gridAlpha = clamp01((expand - 0.22) / 0.35);
      final titleTp = TextPainter(
        text: TextSpan(
          text: 'MODULAR LEDGER ARCHITECTURE',
          style: palette.monoStyle(
            fontSize: 16.0 * ts,
            fontWeight: FontWeight.w700,
            color: palette.accent.withValues(alpha: gridAlpha),
            letterSpacing: 1.5,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      titleTp.paint(
        canvas,
        Offset(animRect.left + 32.0 * s, animRect.top + 28.0 * s),
      );

      final cols = 3;
      final rows = 2;
      final boxArea = animRect.deflate(64.0 * s);
      final cellW = boxArea.width / cols;
      final cellH = boxArea.height / rows;
      final unit = math.min(cellW, cellH) * 0.34;

      for (var r = 0; r < rows; r++) {
        for (var c = 0; c < cols; c++) {
          final idx = r * cols + c;
          final cellCenter = Offset(
            boxArea.left + (c + 0.5) * cellW,
            boxArea.top + (r + 0.5) * cellH + unit * 0.55,
          );
          final bob = math.sin(t * 2.6 + idx * 0.8) * 6.0 * s;
          final hScale = 0.65 + 0.35 * ((idx % 3) + 1) / 3.0;
          final topCol = idx == 1 || idx == 4
              ? const Color(0xFFFFB07A)
              : const Color(0xFFFFF0E6);
          final leftCol = idx == 1 || idx == 4
              ? palette.accent
              : const Color(0xFFD9C6BC);
          final rightCol = idx == 1 || idx == 4
              ? const Color(0xFFB3390E)
              : const Color(0xFF9C847A);

          drawIsometricBox(
            canvas,
            cellCenter + Offset(0.0, bob),
            unit,
            unit,
            unit * hScale * gridAlpha,
            topColor: topCol.withValues(alpha: gridAlpha),
            leftColor: leftCol.withValues(alpha: gridAlpha),
            rightColor: rightCol.withValues(alpha: gridAlpha),
            strokeColor: const Color(0xFF2D0501).withValues(alpha: 0.45 * gridAlpha),
            strokeWidth: 1.2 * s,
          );
        }
      }
    } else {
      // Compact 3-tone isometric emblem floating in Tile D.
      final isoUnit = math.min(animRect.width, animRect.height) * 0.25;
      final bob = math.sin(t * 2.2) * 5.0 * s;
      final origin = Offset(
        animRect.center.dx,
        animRect.center.dy + isoUnit * 0.72 + bob,
      );
      drawIsometricBox(
        canvas,
        origin,
        isoUnit,
        isoUnit,
        isoUnit * 0.95,
        topColor: const Color(0xFFFFB07A),
        leftColor: palette.accent,
        rightColor: const Color(0xFF9E2B0A),
        strokeColor: palette.fg.withValues(alpha: 0.28),
        strokeWidth: 1.2 * s,
      );
    }

    canvas.restore();

    canvas.drawRRect(
      rrect,
      Paint()
        ..color = palette.accent.withValues(alpha: (0.24 + 0.50 * expand) * enter)
        ..style = PaintingStyle.stroke
        ..strokeWidth = lerpNum(1.2, 2.0, expand) * s,
    );
  }
}
