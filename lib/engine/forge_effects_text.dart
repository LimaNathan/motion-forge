import 'dart:math' as math;

import 'package:flutter/painting.dart';

import 'forge_physics.dart';

/// Measures [text] using [TextPainter] with [style] and [maxWidth].
TextPainter _layoutText(
  String text,
  TextStyle style, {
  double maxWidth = double.infinity,
  TextAlign textAlign = TextAlign.left,
  int? maxLines,
}) {
  return TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    textAlign: textAlign,
    maxLines: maxLines,
  )..layout(maxWidth: maxWidth);
}

/// Reveals [text] from behind a clipped mask box using damped MOLA motion.
///
/// Returns the laid-out bounds at [pos].
Rect drawMaskReveal(
  Canvas canvas,
  String text,
  Offset pos,
  TextStyle style,
  double progress, {
  double maxWidth = double.infinity,
  AxisDirection direction = AxisDirection.up,
  TextAlign textAlign = TextAlign.left,
}) {
  final painter = _layoutText(text, style, maxWidth: maxWidth, textAlign: textAlign);
  final bounds = pos & painter.size;
  final p = clamp01(progress);
  if (p <= 0.001) return bounds;

  final settled = dampedSettle(p, duration: 0.65, overshoot: 0.06);
  final shift = (1.0 - settled);

  final Offset offset;
  switch (direction) {
    case AxisDirection.up:
      offset = Offset(0, painter.height * 1.1 * shift);
    case AxisDirection.down:
      offset = Offset(0, -painter.height * 1.1 * shift);
    case AxisDirection.left:
      offset = Offset(painter.width * 1.05 * shift, 0);
    case AxisDirection.right:
      offset = Offset(-painter.width * 1.05 * shift, 0);
  }

  canvas.save();
  canvas.clipRect(bounds.inflate(2.0));
  painter.paint(canvas, pos + offset);
  canvas.restore();
  return bounds;
}

/// Reveals [text] character-by-character with a fast spring vertical settle.
Rect drawCharStagger(
  Canvas canvas,
  String text,
  Offset pos,
  TextStyle style,
  double progress, {
  double maxWidth = double.infinity,
  double stagger = 0.04,
}) {
  final fullPainter = _layoutText(text, style, maxWidth: maxWidth);
  final bounds = pos & fullPainter.size;
  final p = clamp01(progress);
  if (p <= 0.001 || text.isEmpty) return bounds;

  final runes = text.runes.toList();
  final total = runes.length;
  final totalWindow = math.max(0.25, 1.0 - (total - 1) * stagger);

  var cursorX = pos.dx;
  var cursorY = pos.dy;
  final lineHeight = (style.fontSize ?? 24) * (style.height ?? 1.15);

  for (var i = 0; i < total; i++) {
    final ch = String.fromCharCode(runes[i]);
    if (ch == '\n') {
      cursorX = pos.dx;
      cursorY += lineHeight;
      continue;
    }

    final start = (i * stagger).clamp(0.0, 0.85);
    final charT = subProgress(p, start, math.min(1.0, start + totalWindow));
    if (charT <= 0.001) {
      final measure = _layoutText(ch, style);
      cursorX += measure.width;
      continue;
    }

    final settle = dampedSettle(charT, duration: 0.45, overshoot: 0.08);
    final alpha = clamp01(charT * 2.5);
    final charStyle = style.copyWith(
      color: (style.color ?? const Color(0xFFFFFFFF)).withValues(
        alpha: (style.color?.a ?? 1.0) * alpha,
      ),
    );
    final cp = _layoutText(ch, charStyle);
    if (cursorX + cp.width - pos.dx > maxWidth && maxWidth.isFinite) {
      cursorX = pos.dx;
      cursorY += lineHeight;
    }

    final dy = (1.0 - settle) * (style.fontSize ?? 24) * 0.45;
    canvas.save();
    canvas.clipRect(
      Rect.fromLTWH(cursorX - 1, cursorY - 4, cp.width + 2, cp.height + 8),
    );
    cp.paint(canvas, Offset(cursorX, cursorY + dy));
    canvas.restore();
    cursorX += cp.width;
  }

  return bounds;
}

/// Draws [text] progressively like a terminal typewriter, optionally with a caret.
Rect drawTypewriter(
  Canvas canvas,
  String text,
  Offset pos,
  TextStyle style,
  double progress, {
  double maxWidth = double.infinity,
  bool showCaret = false,
  Color? caretColor,
  double t = 0.0,
}) {
  final fullPainter = _layoutText(text, style, maxWidth: maxWidth);
  final bounds = pos & fullPainter.size;
  final p = clamp01(progress);

  final runes = text.runes.toList();
  final visibleCount = (runes.length * p).round().clamp(0, runes.length);
  final visibleText = String.fromCharCodes(runes.take(visibleCount));

  final visiblePainter = _layoutText(
    visibleText,
    style,
    maxWidth: maxWidth,
  );
  if (visibleText.isNotEmpty) {
    visiblePainter.paint(canvas, pos);
  }

  if (showCaret) {
    final fontSize = style.fontSize ?? 22.0;
    final caretH = fontSize * 1.05;
    final caretPos = visibleText.isEmpty
        ? pos
        : pos + Offset(visiblePainter.width + 3.0, math.max(0, visiblePainter.height - caretH));
    drawCaretBlink(
      canvas,
      caretPos,
      caretH,
      t,
      caretColor ?? style.color ?? const Color(0xFF39FF88),
      width: math.max(6.0, fontSize * 0.48),
    );
  }

  return bounds;
}

/// Decodes [text] from deterministic scrambled glyphs left-to-right.
Rect drawScrambleDecode(
  Canvas canvas,
  String text,
  Offset pos,
  TextStyle style,
  double progress, {
  int seed = 42,
  double maxWidth = double.infinity,
  Color? scrambleColor,
}) {
  const charset = r'!@#$%&*0123456789ABCDEF_/<>[]';
  final p = clamp01(progress);
  final runes = text.runes.toList();
  final lockedCount = (runes.length * easeOutCubic(p)).floor();
  final frameStep = (p * 24).floor();
  final prng = ForgePrng(seed ^ frameStep * 7919);

  final spans = <InlineSpan>[];
  final baseColor = style.color ?? const Color(0xFFFFFFFF);
  final glitchColor = scrambleColor ?? baseColor.withValues(alpha: 0.72);

  for (var i = 0; i < runes.length; i++) {
    final ch = String.fromCharCode(runes[i]);
    if (ch == ' ' || ch == '\n' || i < lockedCount) {
      spans.add(TextSpan(text: ch, style: style));
    } else if (p <= 0.02) {
      spans.add(TextSpan(text: ' ', style: style));
    } else {
      final glyph = charset[prng.nextInt(charset.length)];
      spans.add(
        TextSpan(
          text: glyph,
          style: style.copyWith(color: glitchColor),
        ),
      );
    }
  }

  final painter = TextPainter(
    text: TextSpan(children: spans),
    textDirection: TextDirection.ltr,
  )..layout(maxWidth: maxWidth);
  painter.paint(canvas, pos);
  return pos & painter.size;
}

/// Animates wide letter spacing collapsing cleanly into final tracking.
Rect drawTrackingCollapse(
  Canvas canvas,
  String text,
  Offset pos,
  TextStyle style,
  double progress, {
  double initialSpacing = 18.0,
  double finalSpacing = 0.5,
  double maxWidth = double.infinity,
}) {
  final p = clamp01(progress);
  final settled = dampedSettle(p, duration: 0.7, overshoot: 0.04);
  final spacing = lerpNum(initialSpacing, finalSpacing, settled);
  final alpha = clamp01(p * 2.2);

  final animatedStyle = style.copyWith(
    letterSpacing: spacing,
    color: (style.color ?? const Color(0xFFFFFFFF)).withValues(
      alpha: (style.color?.a ?? 1.0) * alpha,
    ),
  );
  final painter = _layoutText(text, animatedStyle, maxWidth: maxWidth);
  painter.paint(canvas, pos);
  return pos & painter.size;
}

/// Draws [text] and animates a crisp horizontal strikethrough left-to-right.
Rect drawStrikeThrough(
  Canvas canvas,
  String text,
  Offset pos,
  TextStyle style,
  double progress, {
  Color? strikeColor,
  double strokeWidth = 3.0,
  double maxWidth = double.infinity,
  bool drawText = true,
}) {
  final painter = _layoutText(text, style, maxWidth: maxWidth);
  final bounds = pos & painter.size;
  if (drawText) {
    painter.paint(canvas, pos);
  }

  final p = easeOutCubic(clamp01(progress));
  if (p <= 0.001) return bounds;

  final y = bounds.top + bounds.height * 0.54;
  final paint = Paint()
    ..color = strikeColor ?? style.color ?? const Color(0xFFFF4D4D)
    ..strokeWidth = strokeWidth
    ..strokeCap = StrokeCap.square;

  canvas.drawLine(
    Offset(bounds.left - 4, y),
    Offset(bounds.left - 4 + (bounds.width + 8) * p, y),
    paint,
  );
  return bounds;
}

/// Sweeps a crisp rectangular highlight bar behind [text] left-to-right.
Rect drawHighlightSweep(
  Canvas canvas,
  String text,
  Offset pos,
  TextStyle style,
  double progress,
  Color highlightColor, {
  double maxWidth = double.infinity,
  Color? textColorOnHighlight,
  double padX = 8.0,
  double padY = 2.0,
}) {
  final basePainter = _layoutText(text, style, maxWidth: maxWidth);
  final box = Rect.fromLTWH(
    pos.dx - padX,
    pos.dy - padY,
    basePainter.width + padX * 2,
    basePainter.height + padY * 2,
  );
  final p = easeOutCubic(clamp01(progress));

  if (p <= 0.001) {
    basePainter.paint(canvas, pos);
    return box;
  }

  final sweepWidth = box.width * p;
  final sweepRect = Rect.fromLTWH(box.left, box.top, sweepWidth, box.height);

  // Base text outside highlighted slice.
  canvas.save();
  canvas.clipRect(
    Rect.fromLTWH(
      box.left + sweepWidth,
      box.top,
      math.max(0, box.width - sweepWidth),
      box.height,
    ),
  );
  basePainter.paint(canvas, pos);
  canvas.restore();

  // Highlighted slice using saveLayer for clean crisp overlay.
  canvas.saveLayer(sweepRect, Paint());
  canvas.clipRect(sweepRect);
  canvas.drawRect(sweepRect, Paint()..color = highlightColor);
  final hiPainter = textColorOnHighlight == null
      ? basePainter
      : _layoutText(
          text,
          style.copyWith(color: textColorOnHighlight),
          maxWidth: maxWidth,
        );
  hiPainter.paint(canvas, pos);
  canvas.restore();

  return box;
}

/// Draws a deterministic blinking terminal block caret at [pos].
void drawCaretBlink(
  Canvas canvas,
  Offset pos,
  double height,
  double t,
  Color color, {
  double width = 10.0,
  double hz = 2.0,
}) {
  final phase = (t * hz) % 1.0;
  if (phase > 0.55) return;
  canvas.drawRect(
    Rect.fromLTWH(pos.dx, pos.dy, width, height),
    Paint()..color = color,
  );
}
