import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../forge_grid.dart';
import '../forge_palettes.dart';

/// Shared helpers for Motion Forge templates and custom scene rendering.
abstract final class TemplateHelpers {
  static String str(
    Map<String, dynamic> data,
    String key,
    String fallback,
  ) {
    final val = data[key];
    if (val is String && val.isNotEmpty) return val;
    return fallback;
  }

  static double numVal(
    Map<String, dynamic> data,
    String key,
    double fallback,
  ) {
    final val = data[key];
    if (val is num) return val.toDouble();
    return fallback;
  }

  static int intVal(
    Map<String, dynamic> data,
    String key,
    int fallback,
  ) {
    final val = data[key];
    if (val is int) return val;
    if (val is num) return val.round();
    return fallback;
  }

  static List<String> strList(
    Map<String, dynamic> data,
    String key,
    List<String> fallback,
  ) {
    final val = data[key];
    if (val is List) {
      final list = val.whereType<String>().toList();
      if (list.isNotEmpty) return list;
    }
    return fallback;
  }

  static List<Map<String, dynamic>> mapList(
    Map<String, dynamic> data,
    String key,
  ) {
    final val = data[key];
    if (val is List) {
      return val
          .whereType<Map>()
          .map((m) => Map<String, dynamic>.from(m))
          .toList();
    }
    return const [];
  }

  /// Draws an architectural terminal/code panel frame aligned to [rect].
  static void drawTerminalFrame(
    Canvas canvas,
    Rect rect,
    ForgePalette palette,
    double scale, {
    String? title,
    Color? borderColor,
  }) {
    canvas.drawRect(rect, Paint()..color = palette.surface);
    canvas.drawRect(
      rect,
      Paint()
        ..color = borderColor ?? palette.border
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.0, 1.8 * scale),
    );

    if (title != null && title.isNotEmpty) {
      final headerH = 38.0 * scale;
      final headerRect = Rect.fromLTWH(rect.left, rect.top, rect.width, headerH);
      canvas.drawRect(
        headerRect,
        Paint()..color = palette.bg.withValues(alpha: 0.55),
      );
      canvas.drawLine(
        Offset(rect.left, rect.top + headerH),
        Offset(rect.right, rect.top + headerH),
        Paint()
          ..color = borderColor ?? palette.border
          ..strokeWidth = math.max(1.0, 1.2 * scale),
      );
      final tp = TextPainter(
        text: TextSpan(
          text: title,
          style: palette.monoStyle(
            fontSize: 18.0 * scale,
            fontWeight: FontWeight.w600,
            color: palette.muted,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout(maxWidth: rect.width - 24 * scale);
      tp.paint(
        canvas,
        Offset(rect.left + 14 * scale, rect.top + (headerH - tp.height) * 0.5),
      );
    }
  }

  /// Draws a crisp left-aligned CTA footer bar inside [grid.safeRect].
  static Rect ctaRect(ForgeGrid grid) {
    final height = math.min(72.0 * grid.scale, grid.hFrac(0.12));
    final top = math.min(
      grid.yFrac(0.86),
      grid.safeRect.bottom - height,
    );
    return grid.clampRectToSafe(
      Rect.fromLTWH(
        grid.colX(0),
        top,
        grid.colW(grid.columns),
        height,
      ),
    );
  }
}
