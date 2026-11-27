import 'dart:math' as math;

import 'package:flutter/painting.dart';

import 'forge_effects_text.dart';
import 'forge_palettes.dart';
import 'forge_physics.dart';

/// Draws a monospace line-number gutter with a crisp vertical rule.
double drawLineNumberGutter(
  Canvas canvas,
  Offset pos,
  int startLine,
  int lineCount,
  double lineHeight,
  TextStyle monoStyle,
  ForgePalette palette,
  double progress, {
  int? highlightLine,
}) {
  final p = clamp01(progress);
  final gutterWidth = (monoStyle.fontSize ?? 20) * 2.6;
  if (p <= 0.001 || lineCount <= 0) return gutterWidth;

  for (var i = 0; i < lineCount; i++) {
    final lineNumber = startLine + i;
    final lineT = staggerCascade(i, p * 1.2, step: 0.04, duration: 0.35)
        .clamp(0.0, 1.0);
    if (lineT <= 0.001) continue;

    final isHighlighted = highlightLine == lineNumber;
    final color = (isHighlighted ? palette.accent : palette.muted)
        .withValues(alpha: lineT);
    final label = lineNumber.toString().padLeft(2, '0');
    final painter = TextPainter(
      text: TextSpan(
        text: label,
        style: monoStyle.copyWith(
          color: color,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();

    final y = pos.dy + i * lineHeight;
    painter.paint(canvas, Offset(pos.dx + gutterWidth - painter.width - 10, y));
  }

  final ruleX = pos.dx + gutterWidth;
  canvas.drawLine(
    Offset(ruleX, pos.dy),
    Offset(ruleX, pos.dy + lineCount * lineHeight * easeOutCubic(p)),
    Paint()
      ..color = palette.border
      ..strokeWidth = 1.5,
  );
  return gutterWidth + 12.0;
}

/// Renders a single git diff line (`+`, `-`, or context) with optional strikethrough.
Rect drawDiffLineIn(
  Canvas canvas,
  String prefix,
  String code,
  Offset pos,
  double width,
  double lineHeight,
  TextStyle monoStyle,
  ForgePalette palette,
  double progress, {
  bool strikeOut = false,
  double strikeProgress = 1.0,
}) {
  final bounds = Rect.fromLTWH(pos.dx, pos.dy, width, lineHeight);
  final p = clamp01(progress);
  if (p <= 0.001) return bounds;

  final isAdd = prefix.trim() == '+';
  final isDel = prefix.trim() == '-';

  final bgColor = isAdd
      ? palette.accentSoft
      : isDel
          ? palette.errorSoft
          : palette.surface.withValues(alpha: 0.6);
  final prefixColor = isAdd
      ? palette.accent
      : isDel
          ? palette.error
          : palette.muted;
  final textColor = isDel ? palette.muted : palette.fg;

  final wipe = easeOutCubic(p);
  canvas.save();
  canvas.clipRect(
    Rect.fromLTWH(bounds.left, bounds.top, bounds.width * wipe, bounds.height),
  );
  canvas.drawRect(bounds, Paint()..color = bgColor);
  canvas.drawRect(
    Rect.fromLTWH(bounds.left, bounds.top, 4.0, bounds.height),
    Paint()..color = prefixColor,
  );

  final slideX = (1.0 - dampedSettle(p, duration: 0.5, overshoot: 0.04)) * 18.0;
  final textPainter = TextPainter(
    text: TextSpan(
      children: [
        TextSpan(
          text: '$prefix ',
          style: monoStyle.copyWith(
            color: prefixColor,
            fontWeight: FontWeight.w700,
          ),
        ),
        TextSpan(
          text: code,
          style: monoStyle.copyWith(color: textColor),
        ),
      ],
    ),
    textDirection: TextDirection.ltr,
    maxLines: 1,
  )..layout(maxWidth: math.max(40.0, width - 20.0));

  final textOffset = Offset(
    bounds.left + 12.0 + slideX,
    bounds.top + (lineHeight - textPainter.height) * 0.5,
  );
  textPainter.paint(canvas, textOffset);

  if (strikeOut && strikeProgress > 0.01) {
    drawStrikeThrough(
      canvas,
      '$prefix $code',
      textOffset,
      monoStyle,
      strikeProgress,
      strikeColor: palette.error,
      strokeWidth: 2.2,
      maxWidth: math.max(40.0, width - 20.0),
      drawText: false,
    );
  }
  canvas.restore();
  return bounds;
}

const Set<String> _syntaxKeywords = {
  'const',
  'final',
  'var',
  'return',
  'async',
  'await',
  'if',
  'else',
  'for',
  'in',
  'function',
  'export',
  'import',
  'from',
  'try',
  'catch',
  'throw',
  'null',
  'true',
  'false',
  'void',
  'class',
};

/// Draws syntax-tinted monospace code lines cascading in via [staggerCascade].
void drawSyntaxFade(
  Canvas canvas,
  List<String> lines,
  Offset pos,
  double width,
  double lineHeight,
  TextStyle monoStyle,
  ForgePalette palette,
  double progress, {
  int? highlightLine,
  int startLine = 1,
}) {
  final p = clamp01(progress);
  if (p <= 0.001 || lines.isEmpty) return;

  final gutterOffset = drawLineNumberGutter(
    canvas,
    pos,
    startLine,
    lines.length,
    lineHeight,
    monoStyle,
    palette,
    p,
    highlightLine: highlightLine,
  );

  final codeX = pos.dx + gutterOffset;
  final codeMaxWidth = math.max(40.0, width - gutterOffset);

  for (var i = 0; i < lines.length; i++) {
    final lineT = staggerCascade(i, p * 1.25, step: 0.05, duration: 0.40)
        .clamp(0.0, 1.0);
    if (lineT <= 0.001) continue;

    final y = pos.dy + i * lineHeight;
    final lineNumber = startLine + i;
    if (highlightLine == lineNumber) {
      canvas.drawRect(
        Rect.fromLTWH(codeX - 6, y, codeMaxWidth + 6, lineHeight),
        Paint()..color = palette.accentSoft,
      );
    }

    final spans = _tokenizeLine(lines[i], monoStyle, palette, lineT);
    final painter = TextPainter(
      text: TextSpan(children: spans),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: codeMaxWidth);

    painter.paint(
      canvas,
      Offset(codeX, y + (lineHeight - painter.height) * 0.5),
    );
  }
}

List<InlineSpan> _tokenizeLine(
  String line,
  TextStyle baseStyle,
  ForgePalette palette,
  double alpha,
) {
  final trimmed = line.trimLeft();
  if (trimmed.startsWith('//') || trimmed.startsWith('#')) {
    return [
      TextSpan(
        text: line,
        style: baseStyle.copyWith(color: palette.muted.withValues(alpha: alpha)),
      ),
    ];
  }

  final tokenRegex = RegExp(
    r'''('[^']*'|"[^"]*"|\b\d+(?:\.\d+)?\b|\b[A-Za-z_][A-Za-z0-9_]*\b|.)''',
  );
  final spans = <InlineSpan>[];
  for (final match in tokenRegex.allMatches(line)) {
    final token = match.group(0)!;
    Color color = palette.fg;
    if ((token.startsWith("'") && token.endsWith("'")) ||
        (token.startsWith('"') && token.endsWith('"'))) {
      color = palette.accent;
    } else if (_syntaxKeywords.contains(token)) {
      color = palette.accent;
    } else if (RegExp(r'^\d').hasMatch(token)) {
      color = palette.error;
    } else if (RegExp(r'^[{}()\[\].:;=<>/+\-*]+$').hasMatch(token)) {
      color = palette.muted;
    }
    spans.add(
      TextSpan(
        text: token,
        style: baseStyle.copyWith(color: color.withValues(alpha: alpha)),
      ),
    );
  }
  return spans;
}

/// Animates an editor cursor jumping between [fromPos] and [toPos] with a brief trail.
void drawCursorJump(
  Canvas canvas,
  Offset fromPos,
  Offset toPos,
  double height,
  double progress,
  Color color, {
  double width = 3.0,
}) {
  final p = clamp01(progress);
  final settled = dampedSettle(p, duration: 0.45, overshoot: 0.05);
  final pos = Offset.lerp(fromPos, toPos, settled) ?? toPos;

  if (p > 0.05 && p < 0.85) {
    final trailStart = Offset.lerp(fromPos, toPos, math.max(0.0, settled - 0.35))!;
    canvas.drawLine(
      trailStart + Offset(0, height * 0.5),
      pos + Offset(0, height * 0.5),
      Paint()
        ..color = color.withValues(alpha: 0.35 * (1.0 - p))
        ..strokeWidth = height * 0.4,
    );
  }

  canvas.drawRect(
    Rect.fromLTWH(pos.dx, pos.dy, width, height),
    Paint()..color = color,
  );
}

/// Collapses [bodyLines] vertically under [headerLines] and reveals a fold badge.
void drawFoldCollapse(
  Canvas canvas,
  List<String> headerLines,
  List<String> bodyLines,
  Offset pos,
  double width,
  double lineHeight,
  TextStyle monoStyle,
  ForgePalette palette,
  double collapseProgress,
) {
  final p = clamp01(collapseProgress);
  drawSyntaxFade(
    canvas,
    headerLines,
    pos,
    width,
    lineHeight,
    monoStyle,
    palette,
    1.0,
  );

  final bodyY = pos.dy + headerLines.length * lineHeight;
  final remaining = 1.0 - easeInOutQuart(p);
  if (remaining > 0.02 && bodyLines.isNotEmpty) {
    final bodyHeight = bodyLines.length * lineHeight * remaining;
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(pos.dx, bodyY, width, bodyHeight));
    drawSyntaxFade(
      canvas,
      bodyLines,
      Offset(pos.dx, bodyY),
      width,
      lineHeight,
      monoStyle,
      palette,
      1.0,
      startLine: headerLines.length + 1,
    );
    canvas.restore();
  }

  if (p > 0.4) {
    final pillAlpha = remap(p, 0.4, 0.9, 0.0, 1.0);
    final pillRect = Rect.fromLTWH(
      pos.dx + 48,
      bodyY + 2,
      168,
      math.max(18.0, lineHeight * 0.8),
    );
    canvas.drawRect(
      pillRect,
      Paint()..color = palette.accentSoft.withValues(alpha: 0.9 * pillAlpha),
    );
    final tp = TextPainter(
      text: TextSpan(
        text: '[ ... +${bodyLines.length} lines ]',
        style: monoStyle.copyWith(
          fontSize: (monoStyle.fontSize ?? 20) * 0.78,
          color: palette.accent.withValues(alpha: pillAlpha),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(
      canvas,
      Offset(
        pillRect.left + 8,
        pillRect.top + (pillRect.height - tp.height) * 0.5,
      ),
    );
  }
}

/// Draws a progressive IDE-style zigzag error squiggle starting at [start].
void drawErrorSquiggle(
  Canvas canvas,
  Offset start,
  double width,
  double progress,
  Color errorColor, {
  double amplitude = 2.8,
  double wavelength = 8.0,
  double strokeWidth = 2.2,
}) {
  final p = easeOutCubic(clamp01(progress));
  if (p <= 0.001 || width <= 0) return;

  final path = Path()..moveTo(start.dx, start.dy);
  final halfWave = wavelength * 0.5;
  var x = start.dx;
  var up = true;
  while (x < start.dx + width) {
    x = math.min(start.dx + width, x + halfWave);
    final y = start.dy + (up ? -amplitude : amplitude);
    path.lineTo(x, y);
    up = !up;
  }

  canvas.save();
  canvas.clipRect(
    Rect.fromLTWH(
      start.dx - strokeWidth,
      start.dy - amplitude - strokeWidth * 2,
      (width + strokeWidth * 2) * p,
      amplitude * 2 + strokeWidth * 4,
    ),
  );
  canvas.drawPath(
    path,
    Paint()
      ..color = errorColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeJoin = StrokeJoin.miter,
  );
  canvas.restore();
}
