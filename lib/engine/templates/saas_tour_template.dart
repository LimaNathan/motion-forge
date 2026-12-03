import 'dart:math' as math;

import 'package:flutter/material.dart' show Colors;
import 'package:flutter/painting.dart';

import '../forge_3d.dart';
import '../forge_effects_data.dart';
import '../forge_effects_visuals.dart';
import '../forge_grid.dart';
import '../forge_palettes.dart';
import '../forge_physics.dart';
import '../forge_scene_document.dart';
import '../forge_sfx_synth.dart';
import 'template_helpers.dart';

/// SaaS Tour template (`estudio-claro`, 15.0s):
/// Sunlit gobo studio backdrop + 2.5D/3D virtual camera macro tour across a live
/// SaaS workspace (cursor click -> KPI odometers & dot-matrix bar chart ->
/// donut & bubble analytics -> AI Copilot streaming chat -> full overview + CTA).
abstract final class SaasTourTemplate {
  static const double defaultDuration = 15.0;
  static const String defaultPalette = 'estudio-claro';

  static const Map<String, bool> defaultTextures = {
    'dotGrid': false,
    'gridPulse': false,
    'scanlines': false,
    'filmNoise': false,
    'crtVignette': false,
  };

  static const Map<String, dynamic> defaultData = {
    'productName': 'MindBridge',
    'greeting': 'Hello, Workspace!',
    'kpi1Label': 'Spend MTD',
    'kpi1Value': '\$94.76',
    'kpi2Label': 'Requests',
    'kpi2Value': '1.89M',
    'chartTitle': 'Requests over time',
    'chatPrompt': 'What is the latest latency spike?',
    'chatReply': 'P95 dropped 42% after edge caching.',
    'cta': 'Explore Dashboard →',
  };

  static List<ForgeSfxEvent> buildSfxEvents(ForgeSceneDocument scene) {
    return const [
      ForgeSfxEvent(time: 0.20, type: 'relay-tick', gain: 0.50),
      ForgeSfxEvent(time: 1.75, type: 'key-click', gain: 0.65),
      ForgeSfxEvent(time: 2.45, type: 'relay-tick', gain: 0.65),
      ForgeSfxEvent(time: 3.80, type: 'terminal-beep', gain: 0.55),
      ForgeSfxEvent(time: 5.65, type: 'relay-tick', gain: 0.65),
      ForgeSfxEvent(time: 8.85, type: 'relay-tick', gain: 0.65),
      ForgeSfxEvent(time: 9.20, type: 'key-click', gain: 0.45),
      ForgeSfxEvent(time: 9.55, type: 'key-click', gain: 0.45),
      ForgeSfxEvent(time: 9.95, type: 'terminal-beep', gain: 0.65),
      ForgeSfxEvent(time: 11.00, type: 'key-click', gain: 0.45),
      ForgeSfxEvent(time: 12.25, type: 'relay-tick', gain: 0.65),
      ForgeSfxEvent(time: 13.30, type: 'terminal-beep', gain: 0.60),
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

    final productName = TemplateHelpers.str(data, 'productName', 'MindBridge');
    final greeting = TemplateHelpers.str(data, 'greeting', 'Hello, Workspace!');
    final kpi1Label = TemplateHelpers.str(data, 'kpi1Label', 'Spend MTD');
    final kpi1Value = TemplateHelpers.str(data, 'kpi1Value', '\$94.76');
    final kpi2Label = TemplateHelpers.str(data, 'kpi2Label', 'Requests');
    final kpi2Value = TemplateHelpers.str(data, 'kpi2Value', '1.89M');
    final chartTitle = TemplateHelpers.str(data, 'chartTitle', 'Requests over time');
    final chatPrompt =
        TemplateHelpers.str(data, 'chatPrompt', 'What is the latest latency spike?');
    final chatReply = TemplateHelpers.str(
      data,
      'chatReply',
      'P95 dropped 42% after edge caching.',
    );
    final cta = TemplateHelpers.str(data, 'cta', 'Explore Dashboard →');

    // Warm editorial studio backdrop with sunlit diagonal gobo stripes.
    drawSunlitGoboBackdrop(canvas, size, t: t);

    final safe = grid.safeRect;

    // Base landscape tablet rect centered inside safe area.
    final maxTabletW = grid.isHorizontal ? safe.width * 0.86 : safe.width * 0.96;
    final maxTabletH = grid.isVertical ? safe.height * 0.48 : safe.height * 0.78;
    var tabletW = maxTabletW;
    var tabletH = tabletW * 0.64;
    if (tabletH > maxTabletH) {
      tabletH = maxTabletH;
      tabletW = tabletH / 0.64;
    }
    final baseRect = Rect.fromCenter(
      center: safe.center - Offset(0.0, grid.isVertical ? 20.0 * s : 12.0 * s),
      width: tabletW,
      height: tabletH,
    );

    // Virtual camera keyframes: (zoom, normFocusX, normFocusY, rotX, rotY).
    final macroZoom = grid.isVertical ? 2.15 : (grid.isSquare ? 1.85 : 1.68);
    final (camZoom, focusNx, focusNy, rotX, rotY) = _evaluateCamera(t, macroZoom);

    final focusPoint = Offset(
      baseRect.left + baseRect.width * focusNx,
      baseRect.top + baseRect.height * focusNy,
    );
    final targetScreenCenter = safe.center;

    final enter = easeOutCubic(subProgress(t, 0.0, 0.85));

    canvas.save();
    canvas.translate(targetScreenCenter.dx, targetScreenCenter.dy);
    canvas.scale(camZoom * (0.94 + 0.06 * enter), camZoom * (0.94 + 0.06 * enter));
    canvas.translate(-focusPoint.dx, -focusPoint.dy);

    // Use a consistent local scale inside the dashboard regardless of aspect ratio.
    final uiScale = tabletW / 1020.0;

    paintTiltedPlane3D(
      canvas,
      baseRect,
      rotateX: rotX,
      rotateY: rotY,
      perspective: 0.0009,
      shadowColor: const Color(0x36000000),
      paintContent: (c, local) {
        drawDeviceFrame(
          c,
          local,
          isPhone: false,
          bezelColor: const Color(0xFF14161D),
          screenBg: const Color(0xFFF6F7FA),
          scale: uiScale,
          paintScreen: (sc, sr) {
            _paintDashboardScreen(
              sc,
              sr,
              palette,
              productName: productName,
              greeting: greeting,
              kpi1Label: kpi1Label,
              kpi1Value: kpi1Value,
              kpi2Label: kpi2Label,
              kpi2Value: kpi2Value,
              chartTitle: chartTitle,
              chatPrompt: chatPrompt,
              chatReply: chatReply,
              t: t,
              u: uiScale,
            );
          },
        );
      },
    );

    canvas.restore();

    // Bottom CTA pill in Act 5 (12.2 .. 15.0s).
    if (t >= 12.4) {
      final ctaP = dampedSettle(subProgress(t, 12.4, 13.3), duration: 0.6, overshoot: 0.06);
      final ctaTp = TextPainter(
        text: TextSpan(
          text: cta,
          style: palette.monoStyle(
            fontSize: math.max(13.0, 18.0 * ts),
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final padX = 24.0 * s;
      final padY = 12.0 * s;
      final pillRect = Rect.fromCenter(
        center: Offset(
          safe.center.dx,
          safe.bottom - 26.0 * s + (1.0 - ctaP) * 24.0 * s,
        ),
        width: ctaTp.width + padX * 2,
        height: ctaTp.height + padY * 2,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(pillRect, Radius.circular(pillRect.height * 0.5)),
        Paint()..color = const Color(0xFF111217).withValues(alpha: clamp01(ctaP)),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(pillRect, Radius.circular(pillRect.height * 0.5)),
        Paint()
          ..color = palette.accent.withValues(alpha: 0.55 * clamp01(ctaP))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4 * s,
      );
      ctaTp.paint(canvas, Offset(pillRect.left + padX, pillRect.top + padY));
    }
  }

  static (double zoom, double nx, double ny, double rx, double ry) _evaluateCamera(
    double t,
    double macroZoom,
  ) {
    // Keyframes:
    // 0.0-2.4s: Wide establishing
    // 2.4-5.6s: Macro KPI + DotMatrix Bar Chart (top-center)
    // 5.6-8.8s: Donut + Bubble Cluster (bottom-center)
    // 8.8-12.2s: AI Copilot Chat Panel (right column)
    // 12.2-15.0s: Pull-back full overview
    const k0 = (1.0, 0.50, 0.50, 0.05, -0.04);
    final k1 = (macroZoom, 0.44, 0.34, 0.10, 0.08);
    final k2 = (macroZoom, 0.44, 0.74, 0.07, -0.08);
    final k3 = (macroZoom * 1.06, 0.82, 0.52, 0.08, -0.13);
    const k4 = (1.0, 0.50, 0.50, 0.03, 0.0);

    (double, double, double, double, double) lerpCam(
      (double, double, double, double, double) a,
      (double, double, double, double, double) b,
      double p,
    ) {
      final e = easeInOutQuart(clamp01(p));
      return (
        lerpNum(a.$1, b.$1, e),
        lerpNum(a.$2, b.$2, e),
        lerpNum(a.$3, b.$3, e),
        lerpNum(a.$4, b.$4, e),
        lerpNum(a.$5, b.$5, e),
      );
    }

    if (t < 2.2) return k0;
    if (t < 3.1) return lerpCam(k0, k1, subProgress(t, 2.2, 3.1));
    if (t < 5.4) return k1;
    if (t < 6.3) return lerpCam(k1, k2, subProgress(t, 5.4, 6.3));
    if (t < 8.6) return k2;
    if (t < 9.5) return lerpCam(k2, k3, subProgress(t, 8.6, 9.5));
    if (t < 12.1) return k3;
    if (t < 13.1) return lerpCam(k3, k4, subProgress(t, 12.1, 13.1));
    return k4;
  }

  static void _paintDashboardScreen(
    Canvas canvas,
    Rect sr,
    ForgePalette palette, {
    required String productName,
    required String greeting,
    required String kpi1Label,
    required String kpi1Value,
    required String kpi2Label,
    required String kpi2Value,
    required String chartTitle,
    required String chatPrompt,
    required String chatReply,
    required double t,
    required double u,
  }) {
    final sideW = sr.width * 0.175;
    final chatW = sr.width * 0.275;
    final mainRect = Rect.fromLTRB(
      sr.left + sideW,
      sr.top,
      sr.right - chatW,
      sr.bottom,
    );
    final sideRect = Rect.fromLTWH(sr.left, sr.top, sideW, sr.height);
    final chatRect = Rect.fromLTWH(mainRect.right, sr.top, chatW, sr.height);

    // Sidebar.
    canvas.drawRect(sideRect, Paint()..color = Colors.white);
    canvas.drawLine(
      Offset(sideRect.right, sideRect.top),
      Offset(sideRect.right, sideRect.bottom),
      Paint()..color = const Color(0xFFE5E7EB),
    );

    final brandTp = TextPainter(
      text: TextSpan(
        text: productName,
        style: palette.headingStyle(
          fontSize: 18.0 * u,
          fontWeight: FontWeight.w700,
          color: const Color(0xFF111217),
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: sideRect.width - 28.0 * u);
    brandTp.paint(canvas, Offset(sideRect.left + 16.0 * u, sideRect.top + 22.0 * u));

    const navItems = ['Overview', 'Traces', 'Models', 'Billing', 'Alerts'];
    late Rect overviewBtnRect;
    for (var i = 0; i < navItems.length; i++) {
      final itemRect = Rect.fromLTWH(
        sideRect.left + 12.0 * u,
        sideRect.top + 66.0 * u + i * 36.0 * u,
        sideRect.width - 24.0 * u,
        30.0 * u,
      );
      if (i == 0) overviewBtnRect = itemRect;
      final isSelected = i == 0;
      if (isSelected) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(itemRect, Radius.circular(8.0 * u)),
          Paint()..color = palette.accent.withValues(alpha: 0.14),
        );
      }
      final nTp = TextPainter(
        text: TextSpan(
          text: navItems[i],
          style: palette.monoStyle(
            fontSize: 11.5 * u,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected ? palette.accent : const Color(0xFF6B7280),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      nTp.paint(
        canvas,
        Offset(itemRect.left + 10.0 * u, itemRect.center.dy - nTp.height * 0.5),
      );
    }

    // Main center dashboard modules.
    final pad = 16.0 * u;
    final greetTp = TextPainter(
      text: TextSpan(
        text: greeting,
        style: palette.headingStyle(
          fontSize: 21.0 * u,
          fontWeight: FontWeight.w700,
          color: const Color(0xFF111217),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: mainRect.width - pad * 2);
    greetTp.paint(canvas, Offset(mainRect.left + pad, mainRect.top + 18.0 * u));

    // KPI row (2 cards).
    final kpiTop = mainRect.top + 54.0 * u;
    final kpiH = 74.0 * u;
    final kpiGap = 12.0 * u;
    final kpiW = (mainRect.width - pad * 2 - kpiGap) * 0.5;
    final kpi1Rect = Rect.fromLTWH(mainRect.left + pad, kpiTop, kpiW, kpiH);
    final kpi2Rect = Rect.fromLTWH(kpi1Rect.right + kpiGap, kpiTop, kpiW, kpiH);

    final odomP = t < 2.3 ? 0.25 : subProgress(t, 2.3, 4.0);
    _paintKpiCard(canvas, kpi1Rect, kpi1Label, kpi1Value, '+12.4%', odomP, palette, u);
    _paintKpiCard(canvas, kpi2Rect, kpi2Label, kpi2Value, '+28.1%', odomP, palette, u);

    // DotMatrix Bar Chart card.
    final barCardRect = Rect.fromLTWH(
      mainRect.left + pad,
      kpiTop + kpiH + 12.0 * u,
      mainRect.width - pad * 2,
      sr.height * 0.31,
    );
    _paintWhiteCard(canvas, barCardRect, u);
    final chartTitleTp = TextPainter(
      text: TextSpan(
        text: chartTitle,
        style: palette.headingStyle(
          fontSize: 13.5 * u,
          fontWeight: FontWeight.w700,
          color: const Color(0xFF111217),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    chartTitleTp.paint(
      canvas,
      Offset(barCardRect.left + 14.0 * u, barCardRect.top + 10.0 * u),
    );

    final barChartP = t < 2.2 ? 0.35 : clamp01(0.35 + subProgress(t, 2.3, 4.3) * 0.65);
    drawDotMatrixBarChart(
      canvas,
      Rect.fromLTRB(
        barCardRect.left + 10.0 * u,
        barCardRect.top + 28.0 * u,
        barCardRect.right - 10.0 * u,
        barCardRect.bottom - 8.0 * u,
      ),
      values: const [38, 52, 46, 68, 84, 72, 95, 64],
      labels: const ['M', 'T', 'W', 'T', 'F', 'S', 'S', 'Today'],
      highlightIndex: 6,
      progress: barChartP,
      tooltipLabel: 'Peak day',
      tooltipValue: '312k req',
      activeColor: palette.accent,
      idleColor: const Color(0xFF9CA3AF),
      palette: palette,
      scale: u * 0.88,
    );

    // Lower analytics row: Donut + Bubble Cluster.
    final botTop = barCardRect.bottom + 12.0 * u;
    final botH = math.max(90.0 * u, sr.bottom - botTop - 18.0 * u);
    final donutRect = Rect.fromLTWH(
      mainRect.left + pad,
      botTop,
      (mainRect.width - pad * 2 - kpiGap) * 0.54,
      botH,
    );
    final bubbleRect = Rect.fromLTWH(
      donutRect.right + kpiGap,
      botTop,
      (mainRect.width - pad * 2 - kpiGap) * 0.46,
      botH,
    );

    _paintWhiteCard(canvas, donutRect, u);
    _paintWhiteCard(canvas, bubbleRect, u);

    final analyticsP = t < 5.6 ? 0.30 : clamp01(0.30 + subProgress(t, 5.7, 7.6) * 0.70);
    drawDonutChart(
      canvas,
      donutRect.deflate(12.0 * u),
      slices: [
        ('Edge Cache', 54, palette.accent),
        ('Core API', 28, const Color(0xFF10B981)),
        ('Fallback', 18, const Color(0xFFF59E0B)),
      ],
      progress: analyticsP,
      centerValue: '99.9%',
      centerLabel: 'UPTIME',
      palette: palette,
      scale: u * 0.86,
    );

    drawBubbleCluster(
      canvas,
      bubbleRect.deflate(10.0 * u),
      bubbles: [
        ('US-East', '48%', 48, palette.accent),
        ('EU-West', '31%', 31, const Color(0xFF0EA5E9)),
        ('APAC', '21%', 21, const Color(0xFF10B981)),
      ],
      progress: analyticsP,
      palette: palette,
      scale: u * 0.82,
    );

    // Right AI Copilot chat panel.
    _paintCopilotPanel(
      canvas,
      chatRect,
      palette,
      chatPrompt,
      chatReply,
      t,
      u,
    );

    // Animated mouse cursor clicking Sidebar Overview (0.4 .. 2.2s).
    if (t >= 0.35 && t <= 2.35) {
      final moveP = easeInOutQuart(subProgress(t, 0.35, 1.55));
      final startPos = Offset(mainRect.center.dx, mainRect.center.dy);
      final targetPos = overviewBtnRect.center + Offset(14.0 * u, 2.0 * u);
      final cursorPos = Offset.lerp(startPos, targetPos, moveP)!;
      final clickP = subProgress(t, 1.65, 2.20);
      drawAnimatedCursor(
        canvas,
        cursorPos,
        clickProgress: clickP,
        scale: u * 0.95,
      );
    }
  }

  static void _paintWhiteCard(Canvas canvas, Rect rect, double u) {
    final rr = RRect.fromRectAndRadius(rect, Radius.circular(14.0 * u));
    canvas.drawRRect(rr, Paint()..color = Colors.white);
    canvas.drawRRect(
      rr,
      Paint()
        ..color = const Color(0xFFE5E7EB)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
  }

  static void _paintKpiCard(
    Canvas canvas,
    Rect rect,
    String label,
    String rawValue,
    String delta,
    double progress,
    ForgePalette palette,
    double u,
  ) {
    _paintWhiteCard(canvas, rect, u);
    final pad = 12.0 * u;

    final lblTp = TextPainter(
      text: TextSpan(
        text: label,
        style: palette.monoStyle(
          fontSize: 10.5 * u,
          fontWeight: FontWeight.w600,
          color: const Color(0xFF6B7280),
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: rect.width - pad * 2);
    lblTp.paint(canvas, Offset(rect.left + pad, rect.top + 10.0 * u));

    final parsed = _parseMetric(rawValue);
    final valPos = Offset(rect.left + pad, rect.top + 28.0 * u);
    final valStyle = palette.headingStyle(
      fontSize: 24.0 * u,
      fontWeight: FontWeight.w700,
      color: const Color(0xFF111217),
    );
    if (parsed != null) {
      drawOdometer(
        canvas,
        0.0,
        parsed.$2,
        valPos,
        valStyle,
        progress,
        prefix: parsed.$1,
        suffix: parsed.$4,
        decimals: parsed.$3,
        maxWidth: rect.width - pad * 2,
      );
    } else {
      final tp = TextPainter(
        text: TextSpan(text: rawValue, style: valStyle),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: rect.width - pad * 2);
      tp.paint(canvas, valPos);
    }

    final dTp = TextPainter(
      text: TextSpan(
        text: delta,
        style: palette.monoStyle(
          fontSize: 10.0 * u,
          fontWeight: FontWeight.w700,
          color: const Color(0xFF15803D),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    dTp.paint(
      canvas,
      Offset(rect.right - pad - dTp.width, rect.top + 10.0 * u),
    );
  }

  static (String prefix, double value, int decimals, String suffix)? _parseMetric(
    String raw,
  ) {
    final match = RegExp(r'^([^0-9.\-]*)([0-9]+(?:\.[0-9]+)?)(.*)$').firstMatch(raw.trim());
    if (match == null) return null;
    final prefix = match.group(1) ?? '';
    final numStr = match.group(2) ?? '';
    final suffix = match.group(3) ?? '';
    final value = double.tryParse(numStr);
    if (value == null) return null;
    final dotIdx = numStr.indexOf('.');
    final decimals = dotIdx >= 0 ? numStr.length - dotIdx - 1 : 0;
    return (prefix, value, decimals, suffix);
  }

  static void _paintCopilotPanel(
    Canvas canvas,
    Rect rect,
    ForgePalette palette,
    String chatPrompt,
    String chatReply,
    double t,
    double u,
  ) {
    canvas.drawRect(rect, Paint()..color = Colors.white);
    canvas.drawLine(
      Offset(rect.left, rect.top),
      Offset(rect.left, rect.bottom),
      Paint()..color = const Color(0xFFE5E7EB),
    );

    final pad = 14.0 * u;
    final hdrTp = TextPainter(
      text: TextSpan(
        text: '✦ AI Copilot',
        style: palette.headingStyle(
          fontSize: 14.5 * u,
          fontWeight: FontWeight.w700,
          color: const Color(0xFF111217),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    hdrTp.paint(canvas, Offset(rect.left + pad, rect.top + 18.0 * u));

    canvas.drawLine(
      Offset(rect.left, rect.top + 48.0 * u),
      Offset(rect.right, rect.top + 48.0 * u),
      Paint()..color = const Color(0xFFF1F3F5),
    );

    // Input box at bottom.
    final inputH = 38.0 * u;
    final inputRect = Rect.fromLTWH(
      rect.left + pad,
      rect.bottom - 18.0 * u - inputH,
      rect.width - pad * 2,
      inputH,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(inputRect, Radius.circular(10.0 * u)),
      Paint()..color = const Color(0xFFF3F4F6),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(inputRect, Radius.circular(10.0 * u)),
      Paint()
        ..color = palette.accent.withValues(alpha: t >= 8.9 && t < 10.0 ? 0.65 : 0.15)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    final typingPrompt = t >= 8.9 && t < 10.0;
    final promptSent = t >= 10.0;

    if (typingPrompt) {
      final p = subProgress(t, 8.9, 9.85);
      final runes = chatPrompt.runes.toList();
      final count = (runes.length * p).round().clamp(0, runes.length);
      final shown = String.fromCharCodes(runes.take(count));
      final inTp = TextPainter(
        text: TextSpan(
          text: shown.isEmpty ? '|' : shown,
          style: palette.monoStyle(
            fontSize: 10.0 * u,
            color: const Color(0xFF111217),
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: inputRect.width - 20.0 * u);
      inTp.paint(
        canvas,
        Offset(inputRect.left + 10.0 * u, inputRect.center.dy - inTp.height * 0.5),
      );
    } else {
      final phTp = TextPainter(
        text: TextSpan(
          text: 'Ask anything...',
          style: palette.monoStyle(
            fontSize: 10.0 * u,
            color: const Color(0xFF9CA3AF),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      phTp.paint(
        canvas,
        Offset(inputRect.left + 10.0 * u, inputRect.center.dy - phTp.height * 0.5),
      );
    }

    // Chat messages thread.
    var msgY = rect.top + 66.0 * u;
    if (promptSent) {
      final sendSettle = easeOutCubic(subProgress(t, 10.0, 10.3));
      final userTp = TextPainter(
        text: TextSpan(
          text: chatPrompt,
          style: palette.monoStyle(
            fontSize: 10.5 * u,
            fontWeight: FontWeight.w500,
            color: Colors.white,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: rect.width - pad * 2 - 28.0 * u);

      final bubbleW = userTp.width + 20.0 * u;
      final bubbleH = userTp.height + 16.0 * u;
      final userRect = Rect.fromLTWH(
        rect.right - pad - bubbleW,
        msgY + (1.0 - sendSettle) * 14.0 * u,
        bubbleW,
        bubbleH,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(userRect, Radius.circular(12.0 * u)),
        Paint()..color = const Color(0xFF111217).withValues(alpha: sendSettle),
      );
      userTp.paint(canvas, Offset(userRect.left + 10.0 * u, userRect.top + 8.0 * u));
      msgY = userRect.bottom + 12.0 * u;
    }

    // Typing indicator (10.2 .. 10.95s).
    if (t >= 10.2 && t < 10.95) {
      final dotsRect = Rect.fromLTWH(rect.left + pad, msgY, 56.0 * u, 28.0 * u);
      canvas.drawRRect(
        RRect.fromRectAndRadius(dotsRect, Radius.circular(12.0 * u)),
        Paint()..color = const Color(0xFFF3F4F6),
      );
      for (var i = 0; i < 3; i++) {
        final bounce = math.sin((t - 10.2) * 9.0 - i * 0.9) * 3.0 * u;
        canvas.drawCircle(
          Offset(dotsRect.left + (14.0 + i * 13.0) * u, dotsRect.center.dy + bounce),
          3.0 * u,
          Paint()..color = palette.accent,
        );
      }
    }

    // Streaming AI reply (10.95 .. 15.0s).
    if (t >= 10.95) {
      final streamP = subProgress(t, 10.95, 12.1);
      final runes = chatReply.runes.toList();
      final count = (runes.length * streamP).round().clamp(1, runes.length);
      final visibleReply = String.fromCharCodes(runes.take(count));

      final replyTp = TextPainter(
        text: TextSpan(
          text: visibleReply,
          style: palette.monoStyle(
            fontSize: 10.5 * u,
            fontWeight: FontWeight.w500,
            color: const Color(0xFF111217),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: rect.width - pad * 2 - 20.0 * u);

      final replyRect = Rect.fromLTWH(
        rect.left + pad,
        msgY,
        rect.width - pad * 2,
        replyTp.height + 18.0 * u,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(replyRect, Radius.circular(12.0 * u)),
        Paint()..color = palette.accent.withValues(alpha: 0.10),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(replyRect, Radius.circular(12.0 * u)),
        Paint()
          ..color = palette.accent.withValues(alpha: 0.35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0,
      );
      replyTp.paint(canvas, Offset(replyRect.left + 10.0 * u, replyRect.top + 9.0 * u));
    }
  }
}
