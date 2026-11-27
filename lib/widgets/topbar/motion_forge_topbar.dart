import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:window_manager/window_manager.dart';

import '../../models/project_session.dart';
import '../../providers/sessions_provider.dart';
import '../../theme/motion_forge_theme.dart';
import '../common/harness_icon.dart';

/// Frameless top bar with branding, open session tabs, and window controls.
class MotionForgeTopBar extends ConsumerStatefulWidget {
  const MotionForgeTopBar({super.key});

  @override
  ConsumerState<MotionForgeTopBar> createState() => _MotionForgeTopBarState();
}

class _MotionForgeTopBarState extends ConsumerState<MotionForgeTopBar>
    with WindowListener {
  bool _isMaximized = false;

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
    _syncMaximizedState();
  }

  @override
  void dispose() {
    windowManager.removeListener(this);
    super.dispose();
  }

  Future<void> _syncMaximizedState() async {
    final maximized = await windowManager.isMaximized();
    if (mounted && maximized != _isMaximized) {
      setState(() => _isMaximized = maximized);
    }
  }

  @override
  void onWindowMaximize() {
    if (mounted) setState(() => _isMaximized = true);
  }

  @override
  void onWindowUnmaximize() {
    if (mounted) setState(() => _isMaximized = false);
  }

  Future<void> _toggleMaximize() async {
    if (await windowManager.isMaximized()) {
      await windowManager.unmaximize();
    } else {
      await windowManager.maximize();
    }
  }

  @override
  Widget build(BuildContext context) {
    final sessionsState = ref.watch(sessionsProvider);
    final sessions = sessionsState.sessions;
    final activeId = sessionsState.activeSessionId;
    final showingNewTab = sessionsState.showingNewTab;

    return Container(
      width: double.infinity,
      height: 44,
      decoration: const BoxDecoration(
        color: MotionForgeColors.bgSurface,
        border: Border(
          bottom: BorderSide(color: MotionForgeColors.border, width: 1),
        ),
      ),
      child: Row(
        children: [
          DragToMoveArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(5),
                    child: Image.asset(
                      'assets/images/app_icon.png',
                      width: 22,
                      height: 22,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 9),
                  Text(
                    'Motion Forge',
                    style: GoogleFonts.jetBrainsMono(
                      color: MotionForgeColors.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Container(
            width: 1,
            height: 20,
            color: MotionForgeColors.border,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                const newTabReserve = 36.0;
                final maxTabsWidth = (constraints.maxWidth - newTabReserve)
                    .clamp(0.0, double.infinity)
                    .toDouble();

                return Row(
                  children: [
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: maxTabsWidth),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final session in sessions)
                              _SessionTabItem(
                                session: session,
                                isActive:
                                    !showingNewTab && session.id == activeId,
                                onSelect: () {
                                  ref
                                      .read(sessionsProvider.notifier)
                                      .selectSession(session.id);
                                },
                                onClose: () {
                                  ref
                                      .read(sessionsProvider.notifier)
                                      .closeSession(session.id);
                                },
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    _NewTabButton(
                      isActive: showingNewTab,
                      onPressed: () {
                        ref.read(sessionsProvider.notifier).showNewTab();
                      },
                    ),
                    const Expanded(
                      child: DragToMoveArea(
                        child: SizedBox.expand(),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          _WindowControls(
            isMaximized: _isMaximized,
            onMinimize: windowManager.minimize,
            onMaximizeOrRestore: _toggleMaximize,
            onClose: windowManager.close,
          ),
        ],
      ),
    );
  }
}

class _SessionTabItem extends StatefulWidget {
  const _SessionTabItem({
    required this.session,
    required this.isActive,
    required this.onSelect,
    required this.onClose,
  });

  final ProjectSession session;
  final bool isActive;
  final VoidCallback onSelect;
  final VoidCallback onClose;

  @override
  State<_SessionTabItem> createState() => _SessionTabItemState();
}

class _SessionTabItemState extends State<_SessionTabItem> {
  bool _hovered = false;
  bool _closeHovered = false;

  @override
  Widget build(BuildContext context) {
    final isActive = widget.isActive;
    final bgColor = isActive
        ? MotionForgeColors.bgElevated
        : (_hovered ? MotionForgeColors.bgHover : Colors.transparent);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onSelect,
        child: Container(
          height: 44,
          constraints: const BoxConstraints(maxWidth: 220),
          padding: const EdgeInsets.only(left: 12, right: 8),
          decoration: BoxDecoration(
            color: bgColor,
            border: Border(
              bottom: BorderSide(
                color: isActive ? MotionForgeColors.accent : Colors.transparent,
                width: 2,
              ),
              right: const BorderSide(
                color: MotionForgeColors.border,
                width: 1,
              ),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              HarnessIcon(
                kind: widget.session.harness.kind,
                size: 14,
              ),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  widget.session.name,
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                    color: isActive
                        ? MotionForgeColors.textPrimary
                        : MotionForgeColors.textSecondary,
                  ),
                ),
              ),
              if (widget.session.hasUnreadSceneUpdate) ...[
                const SizedBox(width: 6),
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: MotionForgeColors.accent,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
              const SizedBox(width: 6),
              MouseRegion(
                cursor: SystemMouseCursors.click,
                onEnter: (_) => setState(() => _closeHovered = true),
                onExit: (_) => setState(() => _closeHovered = false),
                child: GestureDetector(
                  onTap: widget.onClose,
                  child: Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      color: _closeHovered
                          ? MotionForgeColors.borderStrong
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Icon(
                      Icons.close,
                      size: 12,
                      color: _closeHovered
                          ? MotionForgeColors.textPrimary
                          : MotionForgeColors.textMuted,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NewTabButton extends StatefulWidget {
  const _NewTabButton({
    required this.isActive,
    required this.onPressed,
  });

  final bool isActive;
  final VoidCallback onPressed;

  @override
  State<_NewTabButton> createState() => _NewTabButtonState();
}

class _NewTabButtonState extends State<_NewTabButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Nova sessão',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onPressed,
          child: Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: widget.isActive
                  ? MotionForgeColors.accentGlow
                  : (_hovered ? MotionForgeColors.bgHover : Colors.transparent),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: widget.isActive
                    ? MotionForgeColors.accent.withValues(alpha: 0.5)
                    : Colors.transparent,
              ),
            ),
            child: Icon(
              Icons.add,
              size: 16,
              color: widget.isActive
                  ? MotionForgeColors.accent
                  : MotionForgeColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _WindowControls extends StatelessWidget {
  const _WindowControls({
    required this.isMaximized,
    required this.onMinimize,
    required this.onMaximizeOrRestore,
    required this.onClose,
  });

  final bool isMaximized;
  final VoidCallback onMinimize;
  final VoidCallback onMaximizeOrRestore;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _WindowButton(
          icon: Icons.remove,
          tooltip: 'Minimizar',
          onPressed: onMinimize,
        ),
        _WindowButton(
          icon: isMaximized
              ? Icons.filter_none_outlined
              : Icons.crop_square_outlined,
          iconSize: isMaximized ? 13 : 15,
          tooltip: isMaximized ? 'Restaurar' : 'Maximizar',
          onPressed: onMaximizeOrRestore,
        ),
        _WindowButton(
          icon: Icons.close,
          tooltip: 'Fechar',
          isDanger: true,
          onPressed: onClose,
        ),
      ],
    );
  }
}

class _WindowButton extends StatefulWidget {
  const _WindowButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.iconSize = 15,
    this.isDanger = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final double iconSize;
  final bool isDanger;

  @override
  State<_WindowButton> createState() => _WindowButtonState();
}

class _WindowButtonState extends State<_WindowButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final bgColor = _hovered
        ? (widget.isDanger
            ? MotionForgeColors.danger
            : MotionForgeColors.bgHover)
        : Colors.transparent;
    final fgColor = _hovered && widget.isDanger
        ? MotionForgeColors.textPrimary
        : (_hovered
            ? MotionForgeColors.textPrimary
            : MotionForgeColors.textSecondary);

    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onPressed,
          child: Container(
            width: 44,
            height: 44,
            color: bgColor,
            alignment: Alignment.center,
            child: Icon(
              widget.icon,
              size: widget.iconSize,
              color: fgColor,
            ),
          ),
        ),
      ),
    );
  }
}
