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

/// Brand Anchor template (`monocromo`, 10.0s):
/// 0.0-7.2s: Center-locked brand emblem while 6 rhythmic match-cut scenes swap behind it.
/// 7.2-10.0s: Logo morphs to top-left navbar, hairline wipe, line-by-line Swiss headline,
/// giant concentric echo brand mark, and footer CTA.
abstract final class BrandAnchorTemplate {
  static const double defaultDuration = 10.0;
  static const String defaultPalette = 'monocromo';

  static const Map<String, bool> defaultTextures = {
    'dotGrid': false,
    'gridPulse': false,
    'scanlines': false,
    'filmNoise': true,
    'crtVignette': false,
  };

  static const Map<String, dynamic> defaultData = {
    'brand': 'coreAI',
    'monogram': 'C',
    'tagline': 'design beyond imagination',
    'url': 'www.core.ai.io',
    'headline': 'Turn every\nsignal into\naction.',
    'steps': ['choose_template', 'setup_scene', 'generate_3d_object...'],
    'verbs': ['Create', 'Animate', 'Run'],
    'cta': 'Start free ->',
  };

  static List<ForgeSfxEvent> buildSfxEvents(ForgeSceneDocument scene) {
    return const [
      ForgeSfxEvent(time: 0.05, type: 'relay-tick', gain: 0.65),
      ForgeSfxEvent(time: 1.20, type: 'relay-tick', gain: 0.65),
      ForgeSfxEvent(time: 2.40, type: 'relay-tick', gain: 0.65),
      ForgeSfxEvent(time: 3.60, type: 'relay-tick', gain: 0.65),
      ForgeSfxEvent(time: 4.80, type: 'relay-tick', gain: 0.65),
      ForgeSfxEvent(time: 6.00, type: 'relay-tick', gain: 0.70),
      ForgeSfxEvent(time: 7.20, type: 'terminal-beep', gain: 0.75),
      ForgeSfxEvent(time: 7.80, type: 'key-click', gain: 0.45),
      ForgeSfxEvent(time: 8.10, type: 'key-click', gain: 0.45),
      ForgeSfxEvent(time: 8.40, type: 'key-click', gain: 0.45),
      ForgeSfxEvent(time: 8.95, type: 'terminal-beep', gain: 0.65),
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

    final brand = TemplateHelpers.str(data, 'brand', 'coreAI');
    final monogram = TemplateHelpers.str(data, 'monogram', 'C');
    final tagline =
        TemplateHelpers.str(data, 'tagline', 'design beyond imagination');
    final url = TemplateHelpers.str(data, 'url', 'www.core.ai.io');
    final headline =
        TemplateHelpers.str(data, 'headline', 'Turn every\nsignal into\naction.');
    final steps = TemplateHelpers.strList(
      data,
      'steps',
      const ['choose_template', 'setup_scene', 'generate_3d_object...'],
    );
    final verbs = TemplateHelpers.strList(
      data,
      'verbs',
      const ['Create', 'Animate', 'Run'],
    );
    final cta = TemplateHelpers.str(data, 'cta', 'Start free ->');

    final center = size.center(Offset.zero);

    // ACT 1 (0.0 .. 7.2s): 6 rhythmic match-cut scenes behind the locked center emblem.
    if (t < 7.35) {
      final sceneFadeOut = 1.0 - subProgress(t, 7.05, 7.35);
      canvas.save();
      if (sceneFadeOut < 0.999) {
        canvas.saveLayer(
          Offset.zero & size,
          Paint()..color = Color.fromRGBO(255, 255, 255, clamp01(sceneFadeOut)),
        );
      }

      if (t < 1.2) {
        _paintMatchCutPipeline(
          canvas,
          size,
          grid,
          palette,
          steps,
          subProgress(t, 0.0, 1.2),
          t,
          s,
          ts,
        );
      } else if (t < 2.4) {
        _paintMatchCutLockscreen(
          canvas,
          size,
          grid,
          palette,
          brand,
          tagline,
          url,
          subProgress(t, 1.2, 2.4),
          s,
          ts,
        );
      } else if (t < 3.6) {
        _paintMatchCutBlueprint(
          canvas,
          size,
          grid,
          palette,
          subProgress(t, 2.4, 3.6),
          s,
        );
      } else if (t < 4.8) {
        _paintMatchCutSwatches(
          canvas,
          size,
          grid,
          palette,
          brand,
          subProgress(t, 3.6, 4.8),
          s,
          ts,
        );
      } else if (t < 6.0) {
        _paintMatchCutRibbons(
          canvas,
          size,
          palette,
          subProgress(t, 4.8, 6.0),
          t,
          s,
        );
      } else {
        _paintMatchCutMacWindow(
          canvas,
          size,
          grid,
          palette,
          brand,
          verbs,
          subProgress(t, 6.0, 7.2),
          s,
          ts,
        );
      }

      // Subtle cut flash on 1.2s scene boundaries.
      final beatLocal = t % 1.2;
      if (beatLocal < 0.14 && t < 7.15) {
        final flash = (1.0 - beatLocal / 0.14) * 0.10;
        canvas.drawRect(
          Offset.zero & size,
          Paint()..color = palette.fg.withValues(alpha: flash),
        );
      }

      if (sceneFadeOut < 0.999) {
        canvas.restore();
      }
      canvas.restore();
    }

    // Hero morph progress (7.2 .. 8.1s).
    final morphT = easeInOutQuart(subProgress(t, 7.2, 8.1));

    // ACT 2 (7.2 .. 10.0s): Swiss dark hero composition.
    if (t >= 7.2) {
      _paintSwissHero(
        canvas,
        size,
        grid,
        palette,
        monogram,
        headline,
        cta,
        t,
        s,
        ts,
      );
    }

    // Center-locked emblem that morphs smoothly to top-left navbar at 7.2s.
    final centerEmblemSize = math.min(size.shortestSide * 0.18, 152.0 * s);
    final navEmblemSize = 44.0 * s;
    final emblemSize = lerpNum(centerEmblemSize, navEmblemSize, morphT);

    final navPos = Offset(
      grid.colX(0) + navEmblemSize * 0.5,
      grid.safeRect.top + navEmblemSize * 0.5 + 4.0 * s,
    );
    final emblemCenter = Offset.lerp(center, navPos, morphT)!;

    // Subtle beat pulse on match cuts before morph.
    final beatPulse = t < 7.2
        ? 1.0 + 0.055 * (1.0 - easeOutCubic(clamp01((t % 1.2) / 0.28)))
        : 1.0;

    _drawBrandEmblem(
      canvas,
      emblemCenter,
      emblemSize * beatPulse,
      monogram,
      palette,
      accentHalo: t < 7.2 ? 0.32 : 0.18,
      rotation: t < 7.2 ? math.sin(t * 1.4) * 0.04 : 0.0,
    );

    // Reveal full brand wordmark beside navbar emblem once morphed.
    if (morphT > 0.45) {
      final wordT = easeOutCubic(subProgress(morphT, 0.45, 1.0));
      final brandTp = TextPainter(
        text: TextSpan(
          text: brand,
          style: palette.headingStyle(
            fontSize: 28.0 * ts,
            fontWeight: FontWeight.w700,
            color: palette.fg.withValues(alpha: wordT),
            letterSpacing: -0.5,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();

      final wordPos = Offset(
        emblemCenter.dx + emblemSize * 0.5 + 14.0 * s + (1.0 - wordT) * 14.0 * s,
        emblemCenter.dy - brandTp.height * 0.5,
      );
      brandTp.paint(canvas, wordPos);
    }
  }

  static void _drawBrandEmblem(
    Canvas canvas,
    Offset center,
    double size,
    String monogram,
    ForgePalette palette, {
    double accentHalo = 0.25,
    double rotation = 0.0,
  }) {
    final rect = Rect.fromCenter(center: center, width: size, height: size);
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(size * 0.24));

    if (accentHalo > 0.01) {
      canvas.drawCircle(
        center,
        size * 0.88,
        Paint()
          ..shader = RadialGradient(
            colors: [
              palette.accent.withValues(alpha: accentHalo),
              palette.accent.withValues(alpha: 0.0),
            ],
          ).createShader(
            Rect.fromCircle(center: center, radius: size * 0.88),
          ),
      );
    }

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(rotation);
    canvas.translate(-center.dx, -center.dy);

    // Dark obsidian core with subtle top-left metallic sheen.
    canvas.drawRRect(
      rrect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF1E1F26),
            Color(0xFF0A0A0D),
          ],
        ).createShader(rect),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = palette.fg.withValues(alpha: 0.90)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.4, size * 0.032),
    );

    // Inner precision aperture ring.
    canvas.drawCircle(
      center,
      size * 0.34,
      Paint()
        ..color = palette.accent.withValues(alpha: 0.38)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.0, size * 0.018),
    );

    final tp = TextPainter(
      text: TextSpan(
        text: monogram,
        style: palette.headingStyle(
          fontSize: size * 0.50,
          fontWeight: FontWeight.w700,
          color: palette.fg,
          height: 1.0,
          letterSpacing: 0.0,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    tp.paint(
      canvas,
      Offset(center.dx - tp.width * 0.5, center.dy - tp.height * 0.52),
    );

    canvas.restore();
  }

  /// (a) Pipeline status pills + subtle sphere wireframe.
  static void _paintMatchCutPipeline(
    Canvas canvas,
    Size size,
    ForgeGrid grid,
    ForgePalette palette,
    List<String> steps,
    double p,
    double t,
    double s,
    double ts,
  ) {
    final center = size.center(Offset.zero);
    final sphereR = math.min(size.shortestSide * 0.36, 310.0 * s);
    drawHalftoneSphere3D(
      canvas,
      center,
      sphereR,
      rotationY: t * 1.15,
      tiltX: 0.24,
      dotColor: palette.muted.withValues(alpha: 0.35),
      accentColor: palette.accent.withValues(alpha: 0.55),
      accentSplit: 0.45,
      latSteps: 12,
      lonSteps: 22,
      maxDotRadius: 3.4 * s,
    );

    final pillLabels = <String>[
      '✓ ${steps.isNotEmpty ? steps[0] : 'choose_template'}',
      '✓ ${steps.length > 1 ? steps[1] : 'setup_scene'}',
      '◌ ${steps.length > 2 ? steps[2] : 'generate_3d_object...'}',
    ];

    final anchorGap = math.min(size.shortestSide * 0.16, 140.0 * s);
    final pillOffsets = grid.isHorizontal
        ? [
            Offset(center.dx - anchorGap * 1.95, center.dy - 96.0 * s),
            Offset(center.dx + anchorGap * 1.95, center.dy - 22.0 * s),
            Offset(center.dx, center.dy + anchorGap * 1.35),
          ]
        : [
            Offset(center.dx, center.dy - anchorGap * 1.85),
            Offset(center.dx, center.dy - anchorGap * 1.25),
            Offset(center.dx, center.dy + anchorGap * 1.45),
          ];

    for (var i = 0; i < pillLabels.length; i++) {
      final itemT = staggerCascade(i, p * 1.25, step: 0.14, duration: 0.55)
          .clamp(0.0, 1.0);
      if (itemT <= 0.02) continue;
      final isPending = i == 2;
      final borderColor =
          isPending ? palette.accent : palette.fg.withValues(alpha: 0.32);

      final tp = TextPainter(
        text: TextSpan(
          text: pillLabels[i],
          style: palette.monoStyle(
            fontSize: (grid.isVertical ? 20.0 : 18.0) * ts,
            fontWeight: FontWeight.w600,
            color: isPending ? palette.accent : palette.fg,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout(maxWidth: grid.safeRect.width * 0.85);

      final padX = 18.0 * s;
      final padY = 10.0 * s;
      final pillW = tp.width + padX * 2;
      final pillH = tp.height + padY * 2;
      final pos = pillOffsets[i];
      final rect = Rect.fromCenter(
        center: Offset(pos.dx, pos.dy + (1.0 - itemT) * 18.0 * s),
        width: pillW,
        height: pillH,
      );
      final rrect = RRect.fromRectAndRadius(rect, Radius.circular(pillH * 0.5));

      canvas.save();
      canvas.drawRRect(
        rrect,
        Paint()..color = const Color(0xFF101116).withValues(alpha: 0.90 * itemT),
      );
      canvas.drawRRect(
        rrect,
        Paint()
          ..color = borderColor.withValues(alpha: itemT)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4 * s,
      );
      tp.paint(
        canvas,
        Offset(rect.left + padX, rect.top + padY),
      );
      canvas.restore();
    }
  }

  /// (b) Dark mobile lockscreen frame with brand, tagline, url.
  static void _paintMatchCutLockscreen(
    Canvas canvas,
    Size size,
    ForgeGrid grid,
    ForgePalette palette,
    String brand,
    String tagline,
    String url,
    double p,
    double s,
    double ts,
  ) {
    final enter = easeOutCubic(subProgress(p, 0.0, 0.45));
    final phoneH = math.min(grid.safeRect.height * 0.84, 720.0 * s);
    final phoneW = phoneH * 0.50;
    final center = size.center(Offset.zero);
    final rect = Rect.fromCenter(
      center: center + Offset(0.0, (1.0 - enter) * 28.0 * s),
      width: phoneW,
      height: phoneH,
    );

    paintTiltedPlane3D(
      canvas,
      rect,
      rotateX: 0.04,
      rotateY: lerpNum(-0.08, 0.04, p),
      paintContent: (c, local) {
        drawDeviceFrame(
          c,
          local,
          isPhone: true,
          bezelColor: const Color(0xFF16171E),
          screenBg: const Color(0xFF090A0E),
          scale: s * 0.85,
          paintScreen: (sc, screenRect) {
            // Subtle ambient top glow.
            sc.drawCircle(
              Offset(screenRect.center.dx, screenRect.top + screenRect.height * 0.25),
              screenRect.width * 0.7,
              Paint()
                ..shader = RadialGradient(
                  colors: [
                    palette.accent.withValues(alpha: 0.14),
                    const Color(0x00000000),
                  ],
                ).createShader(screenRect),
            );

            // Time header.
            final timeTp = TextPainter(
              text: TextSpan(
                text: '09:41',
                style: palette.headingStyle(
                  fontSize: 48.0 * ts * 0.85,
                  fontWeight: FontWeight.w700,
                  color: palette.fg,
                ),
              ),
              textDirection: TextDirection.ltr,
            )..layout();
            timeTp.paint(
              sc,
              Offset(
                screenRect.center.dx - timeTp.width * 0.5,
                screenRect.top + screenRect.height * 0.12,
              ),
            );

            // Brand + tagline below the center emblem clearance.
            final brandTp = TextPainter(
              text: TextSpan(
                text: brand,
                style: palette.headingStyle(
                  fontSize: 28.0 * ts * 0.85,
                  color: palette.fg,
                ),
              ),
              textDirection: TextDirection.ltr,
            )..layout();
            brandTp.paint(
              sc,
              Offset(
                screenRect.center.dx - brandTp.width * 0.5,
                screenRect.center.dy + screenRect.height * 0.19,
              ),
            );

            final tagTp = TextPainter(
              text: TextSpan(
                text: tagline,
                style: palette.monoStyle(
                  fontSize: 13.0 * ts,
                  color: palette.muted,
                ),
              ),
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.center,
            )..layout(maxWidth: screenRect.width * 0.84);
            tagTp.paint(
              sc,
              Offset(
                screenRect.center.dx - tagTp.width * 0.5,
                screenRect.center.dy + screenRect.height * 0.255,
              ),
            );

            // URL pill near bottom.
            final urlTp = TextPainter(
              text: TextSpan(
                text: url,
                style: palette.monoStyle(
                  fontSize: 12.5 * ts,
                  fontWeight: FontWeight.w600,
                  color: palette.accent,
                ),
              ),
              textDirection: TextDirection.ltr,
            )..layout();
            final pillRect = Rect.fromCenter(
              center: Offset(screenRect.center.dx, screenRect.bottom - 52.0 * s),
              width: urlTp.width + 26.0 * s,
              height: urlTp.height + 14.0 * s,
            );
            sc.drawRRect(
              RRect.fromRectAndRadius(pillRect, Radius.circular(pillRect.height * 0.5)),
              Paint()..color = palette.accent.withValues(alpha: 0.12),
            );
            sc.drawRRect(
              RRect.fromRectAndRadius(pillRect, Radius.circular(pillRect.height * 0.5)),
              Paint()
                ..color = palette.accent.withValues(alpha: 0.45)
                ..style = PaintingStyle.stroke
                ..strokeWidth = 1.0,
            );
            urlTp.paint(
              sc,
              Offset(pillRect.left + 13.0 * s, pillRect.top + 7.0 * s),
            );
          },
        );
      },
    );
  }

  /// (c) Vector blueprint grid with bezier handles & anchor points.
  static void _paintMatchCutBlueprint(
    Canvas canvas,
    Size size,
    ForgeGrid grid,
    ForgePalette palette,
    double p,
    double s,
  ) {
    final rect = grid.safeRect;
    final reveal = easeOutCubic(subProgress(p, 0.0, 0.55));

    // Fine architectural blueprint grid.
    final step = 44.0 * s;
    final gridPaint = Paint()
      ..color = palette.fg.withValues(alpha: 0.08 * reveal)
      ..strokeWidth = 1.0;
    for (var x = rect.left; x <= rect.right; x += step) {
      canvas.drawLine(Offset(x, rect.top), Offset(x, rect.bottom), gridPaint);
    }
    for (var y = rect.top; y <= rect.bottom; y += step) {
      canvas.drawLine(Offset(rect.left, y), Offset(rect.right, y), gridPaint);
    }

    final guideBox = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: math.min(rect.width * 0.78, 520.0 * s),
      height: math.min(rect.height * 0.52, 520.0 * s),
    );
    drawConstructionGuides(
      canvas,
      guideBox,
      color: palette.fg,
      alpha: 0.25 * reveal,
    );

    // Sweeping cubic bezier curve + visible tangent handles & anchor points.
    final p0 = Offset(guideBox.left, guideBox.bottom - guideBox.height * 0.22);
    final p1 = Offset(guideBox.left + guideBox.width * 0.25, guideBox.top + guideBox.height * 0.12);
    final p2 = Offset(guideBox.right - guideBox.width * 0.25, guideBox.bottom - guideBox.height * 0.12);
    final p3 = Offset(guideBox.right, guideBox.top + guideBox.height * 0.22);

    final animP1 = Offset.lerp(p0, p1, reveal)!;
    final animP2 = Offset.lerp(p3, p2, reveal)!;

    final curvePath = Path()
      ..moveTo(p0.dx, p0.dy)
      ..cubicTo(animP1.dx, animP1.dy, animP2.dx, animP2.dy, p3.dx, p3.dy);
    canvas.drawPath(
      curvePath,
      Paint()
        ..color = palette.accent.withValues(alpha: 0.90)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4 * s,
    );

    final handlePaint = Paint()
      ..color = palette.fg.withValues(alpha: 0.55)
      ..strokeWidth = 1.4 * s;
    canvas.drawLine(p0, animP1, handlePaint);
    canvas.drawLine(p3, animP2, handlePaint);

    // Anchor squares & circular bezier handle knobs.
    for (final anchor in [p0, p3]) {
      final sq = Rect.fromCenter(center: anchor, width: 11.0 * s, height: 11.0 * s);
      canvas.drawRect(sq, Paint()..color = palette.bg);
      canvas.drawRect(
        sq,
        Paint()
          ..color = palette.accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0 * s,
      );
    }
    for (final knob in [animP1, animP2]) {
      canvas.drawCircle(knob, 5.5 * s, Paint()..color = palette.fg);
      canvas.drawCircle(knob, 2.8 * s, Paint()..color = palette.accent);
    }
  }

  /// (d) Brand color swatch cards in opposite corners with HEX codes + badge.
  static void _paintMatchCutSwatches(
    Canvas canvas,
    Size size,
    ForgeGrid grid,
    ForgePalette palette,
    String brand,
    double p,
    double s,
    double ts,
  ) {
    final enter = dampedSettle(p, duration: 0.55, overshoot: 0.05);
    final cardW = math.min(grid.safeRect.width * 0.44, 270.0 * s);
    final cardH = 148.0 * s;

    final tlRect = Rect.fromLTWH(
      grid.safeRect.left + (1.0 - enter) * -28.0 * s,
      grid.safeRect.top + 16.0 * s,
      cardW,
      cardH,
    );
    final brRect = Rect.fromLTWH(
      grid.safeRect.right - cardW + (1.0 - enter) * 28.0 * s,
      grid.safeRect.bottom - cardH - 16.0 * s,
      cardW,
      cardH,
    );

    String hexOf(Color c) {
      final rgb = c.toARGB32() & 0x00FFFFFF;
      return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
    }

    void drawSwatchCard(Rect r, Color swatch, String title, String badge) {
      final rrect = RRect.fromRectAndRadius(r, Radius.circular(18.0 * s));
      canvas.drawRRect(rrect, Paint()..color = const Color(0xFF121318));
      canvas.drawRRect(
        rrect,
        Paint()
          ..color = palette.fg.withValues(alpha: 0.16)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2 * s,
      );

      final chipRect = Rect.fromLTWH(
        r.left + 12.0 * s,
        r.top + 12.0 * s,
        r.width - 24.0 * s,
        r.height * 0.48,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(chipRect, Radius.circular(12.0 * s)),
        Paint()..color = swatch,
      );

      final hexTp = TextPainter(
        text: TextSpan(
          text: hexOf(swatch),
          style: palette.monoStyle(
            fontSize: 16.0 * ts,
            fontWeight: FontWeight.w700,
            color: palette.fg,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      hexTp.paint(canvas, Offset(r.left + 14.0 * s, chipRect.bottom + 10.0 * s));

      final subTp = TextPainter(
        text: TextSpan(
          text: '$title  •  $badge',
          style: palette.monoStyle(
            fontSize: 11.5 * ts,
            color: palette.muted,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: r.width - 28.0 * s);
      subTp.paint(
        canvas,
        Offset(r.left + 14.0 * s, chipRect.bottom + 12.0 * s + hexTp.height),
      );
    }

    drawSwatchCard(tlRect, palette.accent, brand, 'PRIMARY');
    drawSwatchCard(brRect, palette.fg, 'CONTRAST', '1-BIT');
  }

  /// (e) Layered 3D ribbon waves in dark gray + accent color.
  static void _paintMatchCutRibbons(
    Canvas canvas,
    Size size,
    ForgePalette palette,
    double p,
    double t,
    double s,
  ) {
    final layers = [
      (0.24, 52.0 * s, const Color(0xFF14151A), const Color(0xFF2B2D36), 0.7),
      (0.38, 64.0 * s, const Color(0xFF23252E), const Color(0xFF3E4150), 1.1),
      (0.54, 58.0 * s, palette.accent.withValues(alpha: 0.72), palette.accent, 1.5),
      (0.70, 48.0 * s, const Color(0xFF1B1C22), const Color(0xFF343642), 1.9),
    ];

    const steps = 64;
    for (var l = 0; l < layers.length; l++) {
      final (yFrac, amp, fillCol, strokeCol, speed) = layers[l];
      final baseY = size.height * yFrac;
      final path = Path()..moveTo(0, size.height);
      final topPoints = <Offset>[];

      for (var i = 0; i <= steps; i++) {
        final u = i / steps;
        final x = u * size.width;
        final wave = math.sin(u * math.pi * 2.2 + t * 2.4 * speed + l * 1.1) * amp +
            math.cos(u * math.pi * 3.8 - t * 1.7 * speed) * amp * 0.35;
        final y = baseY + wave;
        topPoints.add(Offset(x, y));
      }

      path.lineTo(topPoints.first.dx, topPoints.first.dy);
      for (var i = 1; i < topPoints.length; i++) {
        path.lineTo(topPoints[i].dx, topPoints[i].dy);
      }
      path
        ..lineTo(size.width, size.height)
        ..close();

      canvas.drawPath(path, Paint()..color = fillCol.withValues(alpha: 0.78));

      final ridge = Path()..moveTo(topPoints.first.dx, topPoints.first.dy);
      for (var i = 1; i < topPoints.length; i++) {
        ridge.lineTo(topPoints[i].dx, topPoints[i].dy);
      }
      canvas.drawPath(
        ridge,
        Paint()
          ..color = strokeCol
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2 * s,
      );
    }
  }

  /// (f) Clean macOS wireframe window (traffic light dots) + verb dock.
  static void _paintMatchCutMacWindow(
    Canvas canvas,
    Size size,
    ForgeGrid grid,
    ForgePalette palette,
    String brand,
    List<String> verbs,
    double p,
    double s,
    double ts,
  ) {
    final enter = easeOutCubic(subProgress(p, 0.0, 0.45));
    final winW = math.min(grid.safeRect.width * 0.92, 920.0 * s);
    final winH = math.min(grid.safeRect.height * 0.64, 520.0 * s);
    final center = size.center(Offset.zero);
    final winRect = Rect.fromCenter(
      center: center - Offset(0.0, 24.0 * s) + Offset(0.0, (1.0 - enter) * 20.0 * s),
      width: winW,
      height: winH,
    );
    final rrect = RRect.fromRectAndRadius(winRect, Radius.circular(18.0 * s));

    canvas.drawRRect(rrect, Paint()..color = const Color(0xFF0E0F14));
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = palette.fg.withValues(alpha: 0.24)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5 * s,
    );

    // Header bar + macOS traffic lights.
    final barH = 42.0 * s;
    canvas.drawLine(
      Offset(winRect.left, winRect.top + barH),
      Offset(winRect.right, winRect.top + barH),
      Paint()
        ..color = palette.fg.withValues(alpha: 0.14)
        ..strokeWidth = 1.0,
    );

    const lights = [
      Color(0xFFFF5F56),
      Color(0xFFFFBD2E),
      Color(0xFF27C93F),
    ];
    for (var i = 0; i < lights.length; i++) {
      canvas.drawCircle(
        Offset(winRect.left + (22.0 + i * 20.0) * s, winRect.top + barH * 0.5),
        5.5 * s,
        Paint()..color = lights[i],
      );
    }

    // Subtle wireframe sidebar & canvas guides inside window.
    final sideW = winRect.width * 0.22;
    canvas.drawLine(
      Offset(winRect.left + sideW, winRect.top + barH),
      Offset(winRect.left + sideW, winRect.bottom),
      Paint()
        ..color = palette.fg.withValues(alpha: 0.10)
        ..strokeWidth = 1.0,
    );
    for (var i = 0; i < 4; i++) {
      final lineRect = Rect.fromLTWH(
        winRect.left + 16.0 * s,
        winRect.top + barH + (24.0 + i * 28.0) * s,
        sideW * (0.55 + (i % 2) * 0.2),
        10.0 * s,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(lineRect, Radius.circular(4.0 * s)),
        Paint()..color = palette.fg.withValues(alpha: i == 0 ? 0.26 : 0.10),
      );
    }

    // Verb dock below window (`Create /// Animate /// Run`).
    final activeIdx = (p * verbs.length).floor().clamp(0, math.max(0, verbs.length - 1));
    final dockText = <InlineSpan>[];
    for (var i = 0; i < verbs.length; i++) {
      final isActive = i == activeIdx;
      dockText.add(
        TextSpan(
          text: verbs[i],
          style: palette.monoStyle(
            fontSize: 22.0 * ts,
            fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
            color: isActive ? palette.accent : palette.muted,
          ),
        ),
      );
      if (i < verbs.length - 1) {
        dockText.add(
          TextSpan(
            text: '  ///  ',
            style: palette.monoStyle(
              fontSize: 18.0 * ts,
              color: palette.muted.withValues(alpha: 0.5),
            ),
          ),
        );
      }
    }
    final dockTp = TextPainter(
      text: TextSpan(children: dockText),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: grid.safeRect.width);
    dockTp.paint(
      canvas,
      Offset(
        center.dx - dockTp.width * 0.5,
        math.min(grid.safeRect.bottom - dockTp.height - 8.0 * s, winRect.bottom + 24.0 * s),
      ),
    );
  }

  /// Act 2 (7.2 .. 10.0s): Swiss dark hero composition.
  static void _paintSwissHero(
    Canvas canvas,
    Size size,
    ForgeGrid grid,
    ForgePalette palette,
    String monogram,
    String headline,
    String cta,
    double t,
    double s,
    double ts,
  ) {
    final safe = grid.safeRect;
    final navBottomY = safe.top + 64.0 * s;

    // Hairline divider wiping across below navbar.
    final lineP = easeOutCubic(subProgress(t, 7.45, 8.15));
    if (lineP > 0.01) {
      canvas.drawLine(
        Offset(safe.left, navBottomY),
        Offset(lerpNum(safe.left, safe.right, lineP), navBottomY),
        Paint()
          ..color = palette.fg.withValues(alpha: 0.22)
          ..strokeWidth = math.max(1.0, 1.4 * s),
      );
    }

    // Concentric echo brand mark zone.
    final echoZone = grid.isHorizontal
        ? Rect.fromLTWH(
            grid.colX(6),
            navBottomY + 24.0 * s,
            grid.colW(6),
            safe.bottom - navBottomY - 88.0 * s,
          )
        : Rect.fromLTWH(
            safe.left,
            navBottomY + (grid.isVertical ? 360.0 * s : 240.0 * s),
            safe.width,
            safe.bottom - (navBottomY + (grid.isVertical ? 440.0 * s : 310.0 * s)),
          );

    final echoReveal = dampedSettle(subProgress(t, 7.65, 8.85), duration: 0.85, overshoot: 0.05);
    if (echoReveal > 0.01) {
      final baseSize = math.min(echoZone.width, echoZone.height) * 0.62;
      const echoColors = [
        Color(0xFF141414),
        Color(0xFF262626),
        Color(0xFF555555),
        Color(0xFFFFFFFF),
      ];
      // 3 outer echo layers + bright foreground core.
      for (var i = 0; i < echoColors.length; i++) {
        final layerDelay = (echoColors.length - 1 - i) * 0.08;
        final layerP = easeOutCubic(subProgress(t, 7.65 + layerDelay, 8.65 + layerDelay));
        if (layerP <= 0.01) continue;
        final ringScale = 1.0 + (3 - i) * 0.20 * layerP;
        final shift = (3 - i) * (grid.isHorizontal ? 16.0 : 12.0) * s * layerP;
        final layerSize = baseSize * ringScale * (0.85 + 0.15 * echoReveal);
        final layerCenter = echoZone.center + Offset(shift, shift * 0.45);
        final r = Rect.fromCenter(center: layerCenter, width: layerSize, height: layerSize);
        final rr = RRect.fromRectAndRadius(r, Radius.circular(layerSize * 0.24));

        canvas.drawRRect(
          rr,
          Paint()..color = echoColors[i],
        );
        if (i == echoColors.length - 1) {
          final mTp = TextPainter(
            text: TextSpan(
              text: monogram,
              style: palette.headingStyle(
                fontSize: layerSize * 0.56,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF050507),
                height: 1.0,
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          mTp.paint(
            canvas,
            Offset(layerCenter.dx - mTp.width * 0.5, layerCenter.dy - mTp.height * 0.52),
          );
        }
      }
    }

    // Headline revealing line-by-line via ClipRect.
    final lines = headline.split('\n');
    final headTop = navBottomY + (grid.isHorizontal ? 48.0 * s : 34.0 * s);
    final headMaxW = grid.isHorizontal ? grid.colW(6) : safe.width;
    final headFontSize = (grid.isVertical ? 76.0 : (grid.isHorizontal ? 72.0 : 62.0)) * ts;
    final headStyle = palette.headingStyle(
      fontSize: headFontSize,
      fontWeight: FontWeight.w700,
      color: palette.fg,
      height: 1.06,
      letterSpacing: -1.4,
    );

    var cursorY = headTop;
    for (var i = 0; i < lines.length; i++) {
      final lineP = subProgress(t, 7.65 + i * 0.22, 8.35 + i * 0.22);
      final tp = TextPainter(
        text: TextSpan(text: lines[i], style: headStyle),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: headMaxW);

      final box = Rect.fromLTWH(safe.left, cursorY, tp.width + 8.0 * s, tp.height + 6.0 * s);
      if (lineP > 0.005) {
        final slide = (1.0 - easeOutCubic(lineP)) * tp.height * 1.1;
        canvas.save();
        canvas.clipRect(box);
        tp.paint(canvas, Offset(safe.left, cursorY + slide));
        canvas.restore();
      }
      cursorY += tp.height + 4.0 * s;
    }

    // Footer CTA pill/line.
    final ctaP = easeOutCubic(subProgress(t, 8.65, 9.35));
    if (ctaP > 0.01) {
      final ctaTp = TextPainter(
        text: TextSpan(
          text: cta,
          style: palette.monoStyle(
            fontSize: 22.0 * ts,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF050507),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final padX = 24.0 * s;
      final padY = 12.0 * s;
      final pillRect = Rect.fromLTWH(
        safe.left,
        safe.bottom - ctaTp.height - padY * 2 + (1.0 - ctaP) * 16.0 * s,
        ctaTp.width + padX * 2,
        ctaTp.height + padY * 2,
      );
      canvas.save();
      canvas.drawRRect(
        RRect.fromRectAndRadius(pillRect, Radius.circular(pillRect.height * 0.5)),
        Paint()..color = palette.accent.withValues(alpha: ctaP),
      );
      ctaTp.paint(canvas, Offset(pillRect.left + padX, pillRect.top + padY));
      canvas.restore();
    }
  }
}
