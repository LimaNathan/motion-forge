import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/project_session.dart';
import '../../providers/sessions_provider.dart';
import '../../theme/motion_forge_theme.dart';
import 'briefing_tab.dart';
import 'canvas_stage_tab.dart';
import 'results/results_tab.dart';

enum _StudioMenuAction { reloadFiles, openExplorer, copyPath }

/// Right-hand Studio panel hosting Briefing, Canvas, and Results tabs.
class StudioPane extends ConsumerWidget {
  const StudioPane({super.key, required this.session});

  final ProjectSession session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasCanvasBadge = session.hasUnreadSceneUpdate;

    return ColoredBox(
      color: MotionForgeColors.bgBase,
      child: Column(
        children: [
          _StudioHeader(
            session: session,
            hasCanvasBadge: hasCanvasBadge,
            onSelectTab: (tab) => ref
                .read(sessionsProvider.notifier)
                .setStudioTab(session.id, tab),
            onMenuAction: (action) => _handleMenuAction(context, ref, action),
          ),
          Expanded(
            child: IndexedStack(
              index: session.activeTab.index,
              children: [
                BriefingTab(session: session),
                CanvasStageTab(session: session),
                ResultsTab(session: session),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _handleMenuAction(
    BuildContext context,
    WidgetRef ref,
    _StudioMenuAction action,
  ) async {
    switch (action) {
      case _StudioMenuAction.reloadFiles:
        await ref.read(sessionsProvider.notifier).refreshProject(session.id);
        if (context.mounted) {
          _showToast(context, 'Arquivos do projeto recarregados.');
        }
      case _StudioMenuAction.openExplorer:
        try {
          await Process.run('explorer.exe', [session.projectPath]);
        } catch (e) {
          if (context.mounted) {
            _showToast(context, 'Erro ao abrir Explorer: $e');
          }
        }
      case _StudioMenuAction.copyPath:
        await Clipboard.setData(ClipboardData(text: session.projectPath));
        if (context.mounted) {
          _showToast(context, 'Caminho copiado: ${session.projectPath}');
        }
    }
  }

  void _showToast(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
  }
}

class _StudioHeader extends StatelessWidget {
  const _StudioHeader({
    required this.session,
    required this.hasCanvasBadge,
    required this.onSelectTab,
    required this.onMenuAction,
  });

  final ProjectSession session;
  final bool hasCanvasBadge;
  final ValueChanged<StudioTab> onSelectTab;
  final ValueChanged<_StudioMenuAction> onMenuAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: const BoxDecoration(
        color: MotionForgeColors.bgSurface,
        border: Border(
          bottom: BorderSide(color: MotionForgeColors.border),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _StudioTabButton(
                    icon: Icons.description_outlined,
                    label: 'Briefing',
                    isActive: session.activeTab == StudioTab.briefing,
                    onTap: () => onSelectTab(StudioTab.briefing),
                  ),
                  _StudioTabButton(
                    icon: Icons.movie_creation_outlined,
                    label: 'Canvas',
                    isActive: session.activeTab == StudioTab.canvas,
                    showDot: hasCanvasBadge,
                    onTap: () => onSelectTab(StudioTab.canvas),
                  ),
                  _StudioTabButton(
                    icon: Icons.play_arrow_outlined,
                    label: 'Resultados',
                    isActive: session.activeTab == StudioTab.results,
                    badgeCount: session.mediaItems.length,
                    onTap: () => onSelectTab(StudioTab.results),
                  ),
                ],
              ),
            ),
          ),
          PopupMenuButton<_StudioMenuAction>(
            tooltip: 'Opções do projeto',
            icon: const Icon(
              Icons.more_vert,
              size: 18,
              color: MotionForgeColors.textSecondary,
            ),
            color: MotionForgeColors.bgElevated,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: const BorderSide(color: MotionForgeColors.borderStrong),
            ),
            onSelected: onMenuAction,
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: _StudioMenuAction.reloadFiles,
                child: Row(
                  children: [
                    Icon(Icons.refresh, size: 16),
                    SizedBox(width: 10),
                    Text('Recarregar arquivos do projeto'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: _StudioMenuAction.openExplorer,
                child: Row(
                  children: [
                    Icon(Icons.folder_open_outlined, size: 16),
                    SizedBox(width: 10),
                    Text('Abrir pasta no Explorer'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: _StudioMenuAction.copyPath,
                child: Row(
                  children: [
                    Icon(Icons.copy_outlined, size: 16),
                    SizedBox(width: 10),
                    Text('Copiar caminho do projeto'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StudioTabButton extends StatefulWidget {
  const _StudioTabButton({
    required this.icon,
    required this.label,
    required this.isActive,
    required this.onTap,
    this.showDot = false,
    this.badgeCount,
  });

  final IconData icon;
  final String label;
  final bool isActive;
  final bool showDot;
  final int? badgeCount;
  final VoidCallback onTap;

  @override
  State<_StudioTabButton> createState() => _StudioTabButtonState();
}

class _StudioTabButtonState extends State<_StudioTabButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final color = widget.isActive
        ? MotionForgeColors.textPrimary
        : (_hovered
              ? MotionForgeColors.textPrimary
              : MotionForgeColors.textSecondary);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: widget.isActive
                    ? MotionForgeColors.accent
                    : Colors.transparent,
                width: 2,
              ),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                widget.icon,
                size: 16,
                color: widget.isActive ? MotionForgeColors.accent : color,
              ),
              const SizedBox(width: 6),
              Text(
                widget.label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight:
                      widget.isActive ? FontWeight.w600 : FontWeight.w500,
                  color: color,
                ),
              ),
              if (widget.badgeCount != null) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 1.5,
                  ),
                  decoration: BoxDecoration(
                    color: widget.isActive
                        ? MotionForgeColors.accentGlow
                        : MotionForgeColors.bgElevated,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: widget.isActive
                          ? MotionForgeColors.accent.withValues(alpha: 0.5)
                          : MotionForgeColors.border,
                    ),
                  ),
                  child: Text(
                    '${widget.badgeCount}',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: widget.isActive
                          ? MotionForgeColors.accent
                          : MotionForgeColors.textSecondary,
                    ),
                  ),
                ),
              ],
              if (widget.showDot) ...[
                const SizedBox(width: 6),
                Container(
                  width: 7,
                  height: 7,
                  decoration: const BoxDecoration(
                    color: MotionForgeColors.accent,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
