import 'dart:math' as math;

import 'package:flutter/material.dart' show Colors;
import 'package:flutter/painting.dart';

import '../forge_3d.dart';
import '../forge_effects_visuals.dart';
import '../forge_grid.dart';
import '../forge_palettes.dart';
import '../forge_physics.dart';
import '../forge_scene_document.dart';
import '../forge_sfx_synth.dart';
import 'template_helpers.dart';

/// App Flow template (`estudio-claro`, 12.0s):
/// 3-phone mobile triptych -> solo Balance focus -> Add Funds keypad typing ->
/// Review slide-to-confirm -> circular accent reveal + checkmark + floating glass HUD ->
/// return to updated 3-phone triptych.
abstract final class AppFlowTemplate {
  static const double defaultDuration = 12.0;
  static const String defaultPalette = 'estudio-claro';

  static const Map<String, bool> defaultTextures = {
    'dotGrid': false,
    'gridPulse': false,
    'scanlines': false,
    'filmNoise': false,
    'crtVignette': false,
  };

  static const Map<String, dynamic> defaultData = {
    'appName': 'Checking',
    'balanceLabel': 'Balance',
    'balanceValue': '\$2,879.60',
    'actionTitle': 'Add Funds',
    'amountValue': '\$3,231.00',
    'sliderLabel': 'Slide to confirm',
    'successTitle': 'Deposit successful',
    'successSub': 'Added to Checking ***2344',
  };

  static List<ForgeSfxEvent> buildSfxEvents(ForgeSceneDocument scene) {
    return const [
      ForgeSfxEvent(time: 0.15, type: 'relay-tick', gain: 0.55),
      ForgeSfxEvent(time: 2.50, type: 'relay-tick', gain: 0.60),
      ForgeSfxEvent(time: 3.85, type: 'relay-tick', gain: 0.60),
      ForgeSfxEvent(time: 4.55, type: 'key-click', gain: 0.50),
      ForgeSfxEvent(time: 4.85, type: 'key-click', gain: 0.50),
      ForgeSfxEvent(time: 5.15, type: 'key-click', gain: 0.50),
      ForgeSfxEvent(time: 5.45, type: 'key-click', gain: 0.50),
      ForgeSfxEvent(time: 5.75, type: 'key-click', gain: 0.50),
      ForgeSfxEvent(time: 6.05, type: 'key-click', gain: 0.50),
      ForgeSfxEvent(time: 7.05, type: 'relay-tick', gain: 0.60),
      ForgeSfxEvent(time: 8.75, type: 'terminal-beep', gain: 0.80),
      ForgeSfxEvent(time: 10.45, type: 'relay-tick', gain: 0.60),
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

    final appName = TemplateHelpers.str(data, 'appName', 'Checking');
    final balanceLabel = TemplateHelpers.str(data, 'balanceLabel', 'Balance');
    final balanceValue = TemplateHelpers.str(data, 'balanceValue', '\$2,879.60');
    final actionTitle = TemplateHelpers.str(data, 'actionTitle', 'Add Funds');
    final amountValue = TemplateHelpers.str(data, 'amountValue', '\$3,231.00');
    final sliderLabel =
        TemplateHelpers.str(data, 'sliderLabel', 'Slide to confirm');
    final successTitle =
        TemplateHelpers.str(data, 'successTitle', 'Deposit successful');
    final successSub =
        TemplateHelpers.str(data, 'successSub', 'Added to Checking ***2344');

    // Soft studio radial highlight over palette background.
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0.0, -0.15),
          radius: 0.95,
          colors: [
            const Color(0xFFECEEF3),
            palette.bg,
          ],
        ).createShader(Offset.zero & size),
    );

    final safe = grid.safeRect;

    // Determine triptych vs solo presence (1.0 = triptych visible, 0.0 = solo center).
    final triptychFactor = t < 2.5
        ? 1.0
        : t < 3.5
            ? 1.0 - easeInOutQuart(subProgress(t, 2.5, 3.5))
            : t < 10.4
                ? 0.0
                : easeInOutQuart(subProgress(t, 10.4, 11.4));

    // Carousel index: 0 = Balance, 1 = Add Funds, 2 = Review.
    final carouselPos = t < 3.8
        ? 0.0
        : t < 4.5
            ? easeInOutQuart(subProgress(t, 3.8, 4.5))
            : t < 7.0
                ? 1.0
                : t < 7.7
                    ? 1.0 + easeInOutQuart(subProgress(t, 7.0, 7.7))
                    : t < 10.4
                        ? 2.0
                        : lerpNum(2.0, 0.0, easeInOutQuart(subProgress(t, 10.4, 11.4)));

    // Geometry for triptych phones and solo phone.
    final soloMaxH = math.min(safe.height * 0.88, 900.0 * s);
    final soloMaxW = math.min(safe.width * 0.82, soloMaxH * 0.50);
    final soloH = soloMaxW / 0.50;
    final soloW = soloMaxW;

    final tripH = grid.isVertical
        ? math.min(safe.height * 0.62, 740.0 * s)
        : math.min(safe.height * 0.80, 680.0 * s);
    final tripW = tripH * 0.49;

    final centerH = lerpNum(soloH, tripH, triptychFactor);
    final centerW = lerpNum(soloW, tripW, triptychFactor);
    final centerRect = Rect.fromCenter(
      center: safe.center,
      width: centerW,
      height: centerH,
    );

    // Entrance stagger for initial triptych.
    final initEnter = easeOutCubic(subProgress(t, 0.0, 0.9));
    final isCompletedState = t >= 10.4;

    // Draw side phones when triptychFactor > 0.02.
    if (triptychFactor > 0.02) {
      final sideScale = 0.86;
      final sideW = tripW * sideScale;
      final sideH = tripH * sideScale;
      final spreadX = grid.isVertical
          ? tripW * 0.58
          : math.min(safe.width * 0.31, tripW * 1.18);
      final sideLiftY = grid.isVertical ? 36.0 * s : 12.0 * s;

      final leftAlpha = clamp01(triptychFactor * initEnter);
      final rightAlpha = clamp01(triptychFactor * initEnter);

      final leftCenter = safe.center +
          Offset(
            -spreadX - (1.0 - triptychFactor) * 140.0 * s,
            sideLiftY + (1.0 - initEnter) * 40.0 * s,
          );
      final rightCenter = safe.center +
          Offset(
            spreadX + (1.0 - triptychFactor) * 140.0 * s,
            sideLiftY + (1.0 - initEnter) * 40.0 * s,
          );

      final leftRect = Rect.fromCenter(
        center: leftCenter,
        width: sideW,
        height: sideH,
      );
      final rightRect = Rect.fromCenter(
        center: rightCenter,
        width: sideW,
        height: sideH,
      );

      // Left phone: Add Funds preview.
      _drawAlphaLayer(canvas, Offset.zero & size, leftAlpha, () {
        paintTiltedPlane3D(
          canvas,
          leftRect,
          rotateX: 0.03,
          rotateY: 0.22 * triptychFactor,
          shadowColor: const Color(0x28000000),
          paintContent: (c, local) {
            drawDeviceFrame(
              c,
              local,
              isPhone: true,
              screenBg: const Color(0xFFF9FAFC),
              scale: s * 0.72,
              paintScreen: (sc, sr) => _paintAddFundsScreen(
                sc,
                sr,
                palette,
                actionTitle,
                amountValue,
                isCompletedState ? 1.0 : 0.0,
                -1,
                s * 0.72,
                ts * 0.72,
              ),
            );
          },
        );
      });

      // Right phone: Review / Success preview.
      _drawAlphaLayer(canvas, Offset.zero & size, rightAlpha, () {
        paintTiltedPlane3D(
          canvas,
          rightRect,
          rotateX: 0.03,
          rotateY: -0.22 * triptychFactor,
          shadowColor: const Color(0x28000000),
          paintContent: (c, local) {
            drawDeviceFrame(
              c,
              local,
              isPhone: true,
              screenBg: const Color(0xFFF9FAFC),
              scale: s * 0.72,
              paintScreen: (sc, sr) => _paintReviewScreen(
                sc,
                sr,
                palette,
                amountValue,
                sliderLabel,
                successTitle,
                successSub,
                isCompletedState ? 1.0 : 0.0,
                isCompletedState ? 1.0 : 0.0,
                s * 0.72,
                ts * 0.72,
              ),
            );
          },
        );
      });
    }

    // Center hero phone with internal carousel of the 3 screens.
    final centerEnterY = (1.0 - initEnter) * 32.0 * s;
    final activeCenterRect = centerRect.shift(Offset(0.0, centerEnterY));
    final phoneScale = lerpNum(1.0, 0.82, triptychFactor) * s;
    final phoneTypeScale = lerpNum(1.0, 0.82, triptychFactor) * ts;

    // Typing progress during Add Funds (4.5 .. 6.5s).
    final digitsProgress = t < 4.5
        ? 0.0
        : t < 6.6
            ? subProgress(t, 4.5, 6.5)
            : 1.0;

    // Active keypad highlight index synced with digit typing.
    final activeKeyIndex = (t >= 4.5 && t <= 6.55)
        ? ((subProgress(t, 4.5, 6.5) * 7.0).floor() % 11)
        : -1;

    // Slider & circular success reveal (7.6 .. 10.3s).
    final sliderP = t < 7.6
        ? 0.0
        : t < 8.75
            ? easeInOutQuart(subProgress(t, 7.6, 8.75))
            : 1.0;
    final confirmRevealP = t < 8.75
        ? 0.0
        : t < 9.55
            ? easeOutCubic(subProgress(t, 8.75, 9.55))
            : 1.0;

    drawDeviceFrame(
      canvas,
      activeCenterRect,
      isPhone: true,
      screenBg: const Color(0xFFF9FAFC),
      scale: phoneScale,
      paintScreen: (sc, sr) {
        // Horizontal carousel inside the clipped phone screen.
        final shiftX = -carouselPos * sr.width;
        for (var idx = 0; idx < 3; idx++) {
          final pageRect = sr.shift(Offset(shiftX + idx * sr.width, 0.0));
          if (pageRect.right < sr.left - 4 || pageRect.left > sr.right + 4) {
            continue;
          }
          if (idx == 0) {
            _paintBalanceScreen(
              sc,
              pageRect,
              palette,
              appName,
              balanceLabel,
              isCompletedState ? '\$6,110.60' : balanceValue,
              amountValue,
              isCompletedState,
              phoneScale,
              phoneTypeScale,
            );
          } else if (idx == 1) {
            _paintAddFundsScreen(
              sc,
              pageRect,
              palette,
              actionTitle,
              amountValue,
              digitsProgress,
              activeKeyIndex,
              phoneScale,
              phoneTypeScale,
            );
          } else {
            _paintReviewScreen(
              sc,
              pageRect,
              palette,
              amountValue,
              sliderLabel,
              successTitle,
              successSub,
              sliderP,
              confirmRevealP,
              phoneScale,
              phoneTypeScale,
            );
          }
        }
      },
    );

    // Floating Frosted Glass HUD badge on confirmation (9.0 .. 10.4s).
    if (t >= 9.0 && t < 10.55) {
      final hudIn = dampedSettle(subProgress(t, 9.0, 9.6), duration: 0.5, overshoot: 0.06);
      final hudOut = 1.0 - easeOutCubic(subProgress(t, 10.1, 10.55));
      final hudAlpha = clamp01(hudIn * hudOut);
      if (hudAlpha > 0.02) {
        final hudW = math.min(safe.width * 0.78, 340.0 * s);
        final hudH = 62.0 * s;
        final hudRect = Rect.fromCenter(
          center: Offset(
            activeCenterRect.center.dx,
            activeCenterRect.bottom - 94.0 * s + (1.0 - hudIn) * 20.0 * s,
          ),
          width: hudW,
          height: hudH,
        );
        _drawAlphaLayer(canvas, hudRect.inflate(36.0 * s), hudAlpha, () {
          drawFrostedGlassCard(
            canvas,
            hudRect,
            radius: 18.0 * s,
            tint: Colors.white,
            tintOpacity: 0.78,
            borderOpacity: 0.90,
          );
          final dotC = Offset(hudRect.left + 24.0 * s, hudRect.center.dy);
          canvas.drawCircle(dotC, 12.0 * s, Paint()..color = const Color(0xFF16A34A));
          final checkTp = TextPainter(
            text: TextSpan(
              text: '✓',
              style: palette.monoStyle(
                fontSize: 13.0 * ts,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          checkTp.paint(
            canvas,
            Offset(dotC.dx - checkTp.width * 0.5, dotC.dy - checkTp.height * 0.5),
          );

          final hudTp = TextPainter(
            text: TextSpan(
              text: 'Instant Transfer • Verified',
              style: palette.monoStyle(
                fontSize: math.max(11.0, 13.5 * ts),
                fontWeight: FontWeight.w700,
                color: const Color(0xFF111217),
              ),
            ),
            textDirection: TextDirection.ltr,
            maxLines: 1,
          )..layout(maxWidth: hudRect.width - 58.0 * s);
          hudTp.paint(
            canvas,
            Offset(hudRect.left + 46.0 * s, hudRect.center.dy - hudTp.height * 0.5),
          );
        });
      }
    }
  }

  static void _drawAlphaLayer(
    Canvas canvas,
    Rect bounds,
    double alpha,
    void Function() draw,
  ) {
    final a = clamp01(alpha);
    if (a <= 0.01) return;
    if (a >= 0.995) {
      draw();
      return;
    }
    canvas.saveLayer(
      bounds,
      Paint()..color = Color.fromRGBO(255, 255, 255, a),
    );
    draw();
    canvas.restore();
  }

  static void _paintBalanceScreen(
    Canvas canvas,
    Rect sr,
    ForgePalette palette,
    String appName,
    String balanceLabel,
    String balanceValue,
    String amountValue,
    bool hasNewDeposit,
    double s,
    double ts,
  ) {
    final pad = 18.0 * s;
    final topY = sr.top + 46.0 * s;

    // Header row.
    final titleTp = TextPainter(
      text: TextSpan(
        text: appName,
        style: palette.headingStyle(
          fontSize: 20.0 * ts,
          fontWeight: FontWeight.w700,
          color: const Color(0xFF111217),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    titleTp.paint(canvas, Offset(sr.left + pad, topY));

    canvas.drawCircle(
      Offset(sr.right - pad - 12.0 * s, topY + titleTp.height * 0.5),
      12.0 * s,
      Paint()..color = const Color(0xFFE5E7EB),
    );

    // Lime-yellow gradient balance card.
    final cardRect = Rect.fromLTWH(
      sr.left + pad,
      topY + titleTp.height + 16.0 * s,
      sr.width - pad * 2,
      sr.height * 0.24,
    );
    final cardRR = RRect.fromRectAndRadius(cardRect, Radius.circular(20.0 * s));
    canvas.drawRRect(
      cardRR,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFE3FF62),
            Color(0xFFB5ED28),
          ],
        ).createShader(cardRect),
    );

    final lblTp = TextPainter(
      text: TextSpan(
        text: balanceLabel,
        style: palette.monoStyle(
          fontSize: 12.0 * ts,
          fontWeight: FontWeight.w600,
          color: const Color(0xFF2B3314),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    lblTp.paint(canvas, Offset(cardRect.left + 16.0 * s, cardRect.top + 16.0 * s));

    final balTp = TextPainter(
      text: TextSpan(
        text: balanceValue,
        style: palette.headingStyle(
          fontSize: 30.0 * ts,
          fontWeight: FontWeight.w700,
          color: const Color(0xFF0E1305),
          letterSpacing: -0.8,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: cardRect.width - 32.0 * s);
    balTp.paint(
      canvas,
      Offset(cardRect.left + 16.0 * s, cardRect.bottom - balTp.height - 16.0 * s),
    );

    // 3 Action pills.
    final actions = ['Add', 'Send', 'Cards'];
    final pillY = cardRect.bottom + 14.0 * s;
    final pillW = (cardRect.width - 16.0 * s) / 3.0;
    final pillH = 34.0 * s;
    for (var i = 0; i < 3; i++) {
      final pr = Rect.fromLTWH(
        cardRect.left + i * (pillW + 8.0 * s),
        pillY,
        pillW,
        pillH,
      );
      final isPrimary = i == 0;
      canvas.drawRRect(
        RRect.fromRectAndRadius(pr, Radius.circular(pillH * 0.5)),
        Paint()
          ..color = isPrimary ? const Color(0xFF111217) : const Color(0xFFECEEF3),
      );
      final pTp = TextPainter(
        text: TextSpan(
          text: actions[i],
          style: palette.monoStyle(
            fontSize: 11.5 * ts,
            fontWeight: FontWeight.w700,
            color: isPrimary ? Colors.white : const Color(0xFF111217),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      pTp.paint(canvas, Offset(pr.center.dx - pTp.width * 0.5, pr.center.dy - pTp.height * 0.5));
    }

    // History rows.
    final rows = hasNewDeposit
        ? [
            ('Instant Deposit', 'Just now', '+$amountValue', true),
            ('Payroll Direct', 'Yesterday', '+\$2,400.00', true),
            ('Cloud Hosting', 'Jun 28', '-\$48.00', false),
          ]
        : [
            ('Payroll Direct', 'Today, 09:00', '+\$2,400.00', true),
            ('Cloud Hosting', 'Yesterday', '-\$48.00', false),
            ('Artisan Roast', 'Jun 27', '-\$6.40', false),
          ];

    var rowY = pillY + pillH + 18.0 * s;
    final rowH = 44.0 * s;
    for (final (name, sub, val, pos) in rows) {
      if (rowY + rowH > sr.bottom - 24.0 * s) break;
      final rr = Rect.fromLTWH(cardRect.left, rowY, cardRect.width, rowH);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rr, Radius.circular(12.0 * s)),
        Paint()..color = Colors.white,
      );
      final nTp = TextPainter(
        text: TextSpan(
          text: name,
          style: palette.headingStyle(
            fontSize: 12.5 * ts,
            fontWeight: FontWeight.w600,
            color: const Color(0xFF111217),
            letterSpacing: -0.2,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout(maxWidth: rr.width * 0.56);
      nTp.paint(canvas, Offset(rr.left + 12.0 * s, rr.top + 7.0 * s));

      final sTp = TextPainter(
        text: TextSpan(
          text: sub,
          style: palette.monoStyle(fontSize: 9.5 * ts, color: const Color(0xFF6B7280)),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      sTp.paint(canvas, Offset(rr.left + 12.0 * s, rr.bottom - sTp.height - 6.0 * s));

      final vTp = TextPainter(
        text: TextSpan(
          text: val,
          style: palette.monoStyle(
            fontSize: 11.5 * ts,
            fontWeight: FontWeight.w700,
            color: pos ? const Color(0xFF15803D) : const Color(0xFF111217),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      vTp.paint(
        canvas,
        Offset(rr.right - 12.0 * s - vTp.width, rr.center.dy - vTp.height * 0.5),
      );
      rowY += rowH + 8.0 * s;
    }
  }

  static void _paintAddFundsScreen(
    Canvas canvas,
    Rect sr,
    ForgePalette palette,
    String actionTitle,
    String amountValue,
    double digitsProgress,
    int activeKeyIndex,
    double s,
    double ts,
  ) {
    final pad = 18.0 * s;
    final topY = sr.top + 46.0 * s;

    final hdrTp = TextPainter(
      text: TextSpan(
        text: '←  $actionTitle',
        style: palette.headingStyle(
          fontSize: 18.0 * ts,
          fontWeight: FontWeight.w700,
          color: const Color(0xFF111217),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    hdrTp.paint(canvas, Offset(sr.left + pad, topY));

    // Amount typed digit-by-digit.
    final runes = amountValue.runes.toList();
    final visibleCount = digitsProgress <= 0.01
        ? 2
        : (2 + ((runes.length - 2) * clamp01(digitsProgress)).round())
            .clamp(1, runes.length);
    final shownAmount = String.fromCharCodes(runes.take(visibleCount));

    final amtTp = TextPainter(
      text: TextSpan(
        text: shownAmount,
        style: palette.headingStyle(
          fontSize: 38.0 * ts,
          fontWeight: FontWeight.w700,
          color: const Color(0xFF111217),
          letterSpacing: -1.0,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: sr.width - pad * 2);
    final amtY = topY + hdrTp.height + sr.height * 0.08;
    amtTp.paint(canvas, Offset(sr.center.dx - amtTp.width * 0.5, amtY));

    // Subtitle pill.
    final subTp = TextPainter(
      text: TextSpan(
        text: 'To Checking ***2344',
        style: palette.monoStyle(
          fontSize: 10.5 * ts,
          fontWeight: FontWeight.w600,
          color: palette.accent,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final subPill = Rect.fromCenter(
      center: Offset(sr.center.dx, amtY + amtTp.height + 18.0 * s),
      width: subTp.width + 20.0 * s,
      height: subTp.height + 10.0 * s,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(subPill, Radius.circular(subPill.height * 0.5)),
      Paint()..color = palette.accent.withValues(alpha: 0.12),
    );
    subTp.paint(canvas, Offset(subPill.left + 10.0 * s, subPill.top + 5.0 * s));

    // 3x4 numeric keypad grid.
    const keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '.', '0', '⌫'];
    final padTop = subPill.bottom + 18.0 * s;
    final btnH = 38.0 * s;
    final keypadBottom = sr.bottom - 24.0 * s - btnH - 12.0 * s;
    final availH = math.max(80.0 * s, keypadBottom - padTop);
    final cellW = (sr.width - pad * 2) / 3.0;
    final cellH = availH / 4.0;

    for (var i = 0; i < keys.length; i++) {
      final r = i ~/ 3;
      final c = i % 3;
      final center = Offset(
        sr.left + pad + (c + 0.5) * cellW,
        padTop + (r + 0.5) * cellH,
      );
      final isHi = i == activeKeyIndex;
      if (isHi) {
        canvas.drawCircle(
          center,
          math.min(cellW, cellH) * 0.40,
          Paint()..color = palette.accent.withValues(alpha: 0.22),
        );
      }
      final kTp = TextPainter(
        text: TextSpan(
          text: keys[i],
          style: palette.headingStyle(
            fontSize: 18.0 * ts,
            fontWeight: FontWeight.w600,
            color: isHi ? palette.accent : const Color(0xFF111217),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      kTp.paint(canvas, Offset(center.dx - kTp.width * 0.5, center.dy - kTp.height * 0.5));
    }

    // Bottom Continue button.
    final btnRect = Rect.fromLTWH(
      sr.left + pad,
      sr.bottom - 24.0 * s - btnH,
      sr.width - pad * 2,
      btnH,
    );
    final ready = digitsProgress >= 0.92;
    canvas.drawRRect(
      RRect.fromRectAndRadius(btnRect, Radius.circular(btnH * 0.5)),
      Paint()
        ..color = ready ? palette.accent : const Color(0xFF111217),
    );
    final btnTp = TextPainter(
      text: TextSpan(
        text: 'Continue',
        style: palette.monoStyle(
          fontSize: 13.0 * ts,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    btnTp.paint(
      canvas,
      Offset(btnRect.center.dx - btnTp.width * 0.5, btnRect.center.dy - btnTp.height * 0.5),
    );
  }

  static void _paintReviewScreen(
    Canvas canvas,
    Rect sr,
    ForgePalette palette,
    String amountValue,
    String sliderLabel,
    String successTitle,
    String successSub,
    double sliderP,
    double confirmRevealP,
    double s,
    double ts,
  ) {
    final pad = 18.0 * s;

    // Accent top header.
    final hdrRect = Rect.fromLTWH(sr.left, sr.top, sr.width, sr.height * 0.30);
    canvas.drawRect(hdrRect, Paint()..color = palette.accent);

    final revTp = TextPainter(
      text: TextSpan(
        text: 'Review Deposit',
        style: palette.monoStyle(
          fontSize: 12.0 * ts,
          fontWeight: FontWeight.w600,
          color: Colors.white.withValues(alpha: 0.85),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    revTp.paint(canvas, Offset(sr.left + pad, sr.top + 48.0 * s));

    final amtTp = TextPainter(
      text: TextSpan(
        text: amountValue,
        style: palette.headingStyle(
          fontSize: 34.0 * ts,
          fontWeight: FontWeight.w700,
          color: Colors.white,
          letterSpacing: -0.9,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: sr.width - pad * 2);
    amtTp.paint(canvas, Offset(sr.left + pad, hdrRect.bottom - amtTp.height - 18.0 * s));

    // Summary cards.
    final cards = [
      ('From Account', 'Chase Checking ***8812'),
      ('Destination', 'Checking ***2344'),
      ('Transfer Fee', '\$0.00 • Instant'),
    ];
    var cy = hdrRect.bottom + 16.0 * s;
    final ch = 50.0 * s;
    for (final (k, v) in cards) {
      final cr = Rect.fromLTWH(sr.left + pad, cy, sr.width - pad * 2, ch);
      canvas.drawRRect(
        RRect.fromRectAndRadius(cr, Radius.circular(14.0 * s)),
        Paint()..color = Colors.white,
      );
      final kTp = TextPainter(
        text: TextSpan(
          text: k,
          style: palette.monoStyle(fontSize: 10.0 * ts, color: const Color(0xFF6B7280)),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      kTp.paint(canvas, Offset(cr.left + 12.0 * s, cr.top + 8.0 * s));

      final vTp = TextPainter(
        text: TextSpan(
          text: v,
          style: palette.headingStyle(
            fontSize: 13.0 * ts,
            fontWeight: FontWeight.w600,
            color: const Color(0xFF111217),
            letterSpacing: -0.2,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout(maxWidth: cr.width - 24.0 * s);
      vTp.paint(canvas, Offset(cr.left + 12.0 * s, cr.bottom - vTp.height - 8.0 * s));
      cy += ch + 10.0 * s;
    }

    // Slide to confirm track.
    final trackH = 44.0 * s;
    final trackRect = Rect.fromLTWH(
      sr.left + pad,
      sr.bottom - 26.0 * s - trackH,
      sr.width - pad * 2,
      trackH,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(trackRect, Radius.circular(trackH * 0.5)),
      Paint()..color = const Color(0xFFE5E7EB),
    );
    final lblTp = TextPainter(
      text: TextSpan(
        text: sliderLabel,
        style: palette.monoStyle(
          fontSize: 11.5 * ts,
          fontWeight: FontWeight.w600,
          color: const Color(0xFF4B5563).withValues(alpha: 1.0 - sliderP * 0.7),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    lblTp.paint(
      canvas,
      Offset(trackRect.center.dx - lblTp.width * 0.5, trackRect.center.dy - lblTp.height * 0.5),
    );

    final knobSize = trackH - 8.0 * s;
    final knobX = lerpNum(
      trackRect.left + 4.0 * s,
      trackRect.right - 4.0 * s - knobSize,
      sliderP,
    );
    final knobRect = Rect.fromLTWH(knobX, trackRect.top + 4.0 * s, knobSize, knobSize);
    canvas.drawCircle(knobRect.center, knobSize * 0.5, Paint()..color = palette.accent);
    final arrowTp = TextPainter(
      text: TextSpan(
        text: '→',
        style: palette.monoStyle(
          fontSize: 14.0 * ts,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    arrowTp.paint(
      canvas,
      Offset(knobRect.center.dx - arrowTp.width * 0.5, knobRect.center.dy - arrowTp.height * 0.5),
    );

    // Expanding circular accent reveal + animated checkmark.
    if (confirmRevealP > 0.005) {
      final maxR = sr.size.longestSide * 1.15;
      final revealR = maxR * confirmRevealP;
      canvas.save();
      canvas.clipPath(
        Path()..addOval(Rect.fromCircle(center: knobRect.center, radius: revealR)),
      );
      canvas.drawRect(sr, Paint()..color = palette.accent);

      final checkP = easeOutCubic(subProgress(confirmRevealP, 0.25, 0.90));
      if (checkP > 0.01) {
        final cc = Offset(sr.center.dx, sr.center.dy - 46.0 * s);
        final circleR = 32.0 * s * checkP;
        canvas.drawCircle(
          cc,
          circleR,
          Paint()..color = Colors.white.withValues(alpha: 0.22),
        );

        final p1 = cc + Offset(-12.0 * s, 1.0 * s);
        final p2 = cc + Offset(-3.0 * s, 10.0 * s);
        final p3 = cc + Offset(14.0 * s, -9.0 * s);
        final checkPath = Path()..moveTo(p1.dx, p1.dy);
        if (checkP < 0.45) {
          final seg = checkP / 0.45;
          final mid = Offset.lerp(p1, p2, seg)!;
          checkPath.lineTo(mid.dx, mid.dy);
        } else {
          final seg = (checkP - 0.45) / 0.55;
          checkPath.lineTo(p2.dx, p2.dy);
          final end = Offset.lerp(p2, p3, seg)!;
          checkPath.lineTo(end.dx, end.dy);
        }
        canvas.drawPath(
          checkPath,
          Paint()
            ..color = Colors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.5 * s
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );

        final sTitleTp = TextPainter(
          text: TextSpan(
            text: successTitle,
            style: palette.headingStyle(
              fontSize: 20.0 * ts,
              fontWeight: FontWeight.w700,
              color: Colors.white.withValues(alpha: checkP),
            ),
          ),
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.center,
        )..layout(maxWidth: sr.width - pad * 2);
        sTitleTp.paint(
          canvas,
          Offset(sr.center.dx - sTitleTp.width * 0.5, cc.dy + 46.0 * s),
        );

        final sAmtTp = TextPainter(
          text: TextSpan(
            text: amountValue,
            style: palette.headingStyle(
              fontSize: 28.0 * ts,
              fontWeight: FontWeight.w700,
              color: Colors.white.withValues(alpha: checkP),
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        sAmtTp.paint(
          canvas,
          Offset(sr.center.dx - sAmtTp.width * 0.5, cc.dy + 46.0 * s + sTitleTp.height + 6.0 * s),
        );

        final sSubTp = TextPainter(
          text: TextSpan(
            text: successSub,
            style: palette.monoStyle(
              fontSize: 10.5 * ts,
              color: Colors.white.withValues(alpha: 0.85 * checkP),
            ),
          ),
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.center,
        )..layout(maxWidth: sr.width - pad * 2);
        sSubTp.paint(
          canvas,
          Offset(
            sr.center.dx - sSubTp.width * 0.5,
            cc.dy + 46.0 * s + sTitleTp.height + sAmtTp.height + 12.0 * s,
          ),
        );
      }

      canvas.restore();
    }
  }
}
