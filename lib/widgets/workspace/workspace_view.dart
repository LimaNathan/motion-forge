import 'package:flutter/material.dart';

import '../../models/project_session.dart';
import '../../theme/motion_forge_theme.dart';
import '../studio/studio_pane.dart';
import '../terminal/terminal_pane.dart';

/// Resizable horizontal split-pane pairing the integrated terminal and studio preview.
class WorkspaceView extends StatefulWidget {
  const WorkspaceView({
    super.key,
    required this.session,
  });

  final ProjectSession session;

  @override
  State<WorkspaceView> createState() => _WorkspaceViewState();
}

class _WorkspaceViewState extends State<WorkspaceView> {
  static const double _minRatio = 0.30;
  static const double _maxRatio = 0.70;
  static const double _dividerHitWidth = 6.0;

  double _splitRatio = 0.52;
  bool _isHoveringDivider = false;
  bool _isDraggingDivider = false;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final totalWidth = constraints.maxWidth;
        if (totalWidth <= _dividerHitWidth) {
          return TerminalPane(session: widget.session);
        }

        final usableWidth = totalWidth - _dividerHitWidth;
        final leftWidth = (usableWidth * _splitRatio).clamp(
          usableWidth * _minRatio,
          usableWidth * _maxRatio,
        );
        final rightWidth = usableWidth - leftWidth;
        final isHighlighted = _isHoveringDivider || _isDraggingDivider;

        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: leftWidth,
              child: TerminalPane(session: widget.session),
            ),
            MouseRegion(
              cursor: SystemMouseCursors.resizeColumn,
              onEnter: (_) => setState(() => _isHoveringDivider = true),
              onExit: (_) => setState(() => _isHoveringDivider = false),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragStart: (_) {
                  setState(() => _isDraggingDivider = true);
                },
                onHorizontalDragUpdate: (details) {
                  if (usableWidth <= 0) return;
                  final nextRatio =
                      ((leftWidth + details.delta.dx) / usableWidth).clamp(
                    _minRatio,
                    _maxRatio,
                  );
                  if (nextRatio != _splitRatio) {
                    setState(() => _splitRatio = nextRatio);
                  }
                },
                onHorizontalDragEnd: (_) {
                  setState(() => _isDraggingDivider = false);
                },
                onHorizontalDragCancel: () {
                  setState(() => _isDraggingDivider = false);
                },
                child: SizedBox(
                  width: _dividerHitWidth,
                  child: Center(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 100),
                      width: isHighlighted ? 2.0 : 1.0,
                      color: isHighlighted
                          ? MotionForgeColors.accent
                          : MotionForgeColors.border,
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(
              width: rightWidth,
              child: StudioPane(session: widget.session),
            ),
          ],
        );
      },
    );
  }
}
