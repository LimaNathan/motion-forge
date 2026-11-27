import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../models/harness_info.dart';

/// Displays the official SVG icon for a given [HarnessKind].
class HarnessIcon extends StatelessWidget {
  const HarnessIcon({
    super.key,
    required this.kind,
    this.size = 24,
  });

  final HarnessKind kind;
  final double size;

  static String assetPathFor(HarnessKind kind) {
    switch (kind) {
      case HarnessKind.claude:
        return 'assets/icons/claude.svg';
      case HarnessKind.agy:
        return 'assets/icons/antigravity.svg';
      case HarnessKind.codex:
        return 'assets/icons/codex.svg';
      case HarnessKind.gemini:
        return 'assets/icons/gemini.svg';
      case HarnessKind.powershell:
        return 'assets/icons/powershell.svg';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isMonochrome = kind == HarnessKind.codex;
    return SvgPicture.asset(
      assetPathFor(kind),
      width: size,
      height: size,
      colorFilter: isMonochrome
          ? const ColorFilter.mode(Colors.white, BlendMode.srcIn)
          : null,
    );
  }
}
