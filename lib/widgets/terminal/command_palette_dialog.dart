import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../models/project_session.dart';
import '../../providers/sessions_provider.dart';
import '../../theme/motion_forge_theme.dart';

/// Categorized quick-action modal triggered via `Ctrl+K`.
class CommandPaletteDialog extends ConsumerStatefulWidget {
  const CommandPaletteDialog({super.key, required this.session});

  final ProjectSession session;

  /// Opens [CommandPaletteDialog] centered over the current workspace.
  static Future<void> show(
    BuildContext context, {
    required ProjectSession session,
  }) {
    return showDialog<void>(
      context: context,
      barrierColor: Colors.black54,
      builder: (_) => CommandPaletteDialog(session: session),
    );
  }

  @override
  ConsumerState<CommandPaletteDialog> createState() =>
      _CommandPaletteDialogState();
}

class _CommandPaletteDialogState extends ConsumerState<CommandPaletteDialog> {
  final TextEditingController _searchController = TextEditingController();
  late final FocusNode _searchFocusNode;
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    _searchFocusNode = FocusNode(onKeyEvent: _handleKeyEvent);
  }

  @override
  void dispose() {
    _searchFocusNode.dispose();
    _searchController.dispose();
    super.dispose();
  }

  List<_PaletteAction> _buildActions() {
    return [
      _PaletteAction(
        category: 'Estúdio',
        title: 'Abrir Canvas Stage',
        subtitle: 'Prévia nativa 60fps, troca de modelos e exportação MP4/PNG/WAV',
        shortcut: '/canvas',
        icon: Icons.movie_creation_outlined,
        onExecute: () => ref
            .read(sessionsProvider.notifier)
            .setStudioTab(widget.session.id, StudioTab.canvas),
      ),
      _PaletteAction(
        category: 'Estúdio',
        title: 'Abrir Prévia Canvas',
        subtitle: 'Visualizar cenas do vídeo em tempo real no Canvas nativo',
        shortcut: '/preview',
        icon: Icons.play_circle_filled_outlined,
        onExecute: () => ref
            .read(sessionsProvider.notifier)
            .setStudioTab(widget.session.id, StudioTab.canvas),
      ),
      _PaletteAction(
        category: 'Estúdio',
        title: 'Ir para Ajustes de Som',
        subtitle: 'Mixagem, LUFS e SFX no Inspetor do Canvas',
        shortcut: '/sound',
        icon: Icons.graphic_eq_rounded,
        onExecute: () => ref
            .read(sessionsProvider.notifier)
            .setStudioTab(widget.session.id, StudioTab.canvas),
      ),
      _PaletteAction(
        category: 'Estúdio',
        title: 'Criar novo vídeo',
        subtitle: 'Envia solicitação de criação para o assistente',
        icon: Icons.auto_awesome_outlined,
        onExecute: _sendCreateVideoPrompt,
      ),
      _PaletteAction(
        category: 'Studio',
        title: 'Ir para Resultados',
        subtitle: 'Vídeos e áudios gerados no projeto',
        shortcut: '/resultados',
        icon: Icons.play_circle_outline_rounded,
        onExecute: () => ref
            .read(sessionsProvider.notifier)
            .setStudioTab(widget.session.id, StudioTab.results),
      ),
      _PaletteAction(
        category: 'Studio',
        title: 'Ir para Ajustes de Voz e Tema',
        subtitle: 'Configurações ao vivo de cena, visual, som e voz no Canvas',
        shortcut: '/ajustes',
        icon: Icons.tune_rounded,
        onExecute: () => ref
            .read(sessionsProvider.notifier)
            .setStudioTab(widget.session.id, StudioTab.canvas),
      ),
      _PaletteAction(
        category: 'Studio',
        title: 'Ir para Briefing',
        subtitle: 'Roteiro e instruções do projeto',
        shortcut: '/briefing',
        icon: Icons.description_outlined,
        onExecute: () => ref
            .read(sessionsProvider.notifier)
            .setStudioTab(widget.session.id, StudioTab.briefing),
      ),
      _PaletteAction(
        category: 'Sistema',
        title: 'Atualizar arquivos do projeto',
        subtitle: 'Atualizar vídeos, áudios e cenas do projeto',
        icon: Icons.refresh_rounded,
        onExecute: () => unawaited(
          ref.read(sessionsProvider.notifier).refreshProject(widget.session.id),
        ),
      ),
      _PaletteAction(
        category: 'Sistema',
        title: 'Abrir pasta no Windows Explorer',
        subtitle: widget.session.projectPath,
        icon: Icons.folder_open_outlined,
        onExecute: () => unawaited(
          Process.start('explorer.exe', [widget.session.projectPath]),
        ),
      ),
      _PaletteAction(
        category: 'Sistema',
        title: 'Limpar terminal',
        subtitle: 'Limpa a tela do assistente',
        shortcut: 'Ctrl+L',
        icon: Icons.cleaning_services_outlined,
        onExecute: () => ref
            .read(sessionsProvider.notifier)
            .getPtyController(widget.session.id)
            ?.writeRaw('\x0c'),
      ),
    ];
  }

  List<_PaletteAction> _filteredActions(List<_PaletteAction> all) {
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) return all;

    return all.where((action) {
      return action.title.toLowerCase().contains(query) ||
          action.category.toLowerCase().contains(query) ||
          action.subtitle.toLowerCase().contains(query) ||
          (action.shortcut?.toLowerCase().contains(query) ?? false);
    }).toList();
  }

  void _sendCreateVideoPrompt() {
    const prompt =
        'Quero criar um novo vídeo de motion design neste projeto. Vamos começar definindo o roteiro, formato e estilo.';
    final notifier = ref.read(sessionsProvider.notifier);
    notifier.getPtyController(widget.session.id)?.writeCommand(prompt);
    notifier.addCommandHistory(widget.session.id, prompt);
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }

    final filtered = _filteredActions(_buildActions());
    if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
      if (filtered.isNotEmpty) {
        setState(() {
          _selectedIndex = (_selectedIndex + 1) % filtered.length;
        });
      }
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
      if (filtered.isNotEmpty) {
        setState(() {
          _selectedIndex =
              (_selectedIndex - 1 + filtered.length) % filtered.length;
        });
      }
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.enter) {
      if (filtered.isNotEmpty) {
        final safeIndex = _selectedIndex.clamp(0, filtered.length - 1);
        _executeAction(filtered[safeIndex]);
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _executeAction(_PaletteAction action) {
    action.onExecute();
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredActions(_buildActions());
    final activeIndex = filtered.isEmpty
        ? -1
        : _selectedIndex.clamp(0, filtered.length - 1);

    return Dialog(
      backgroundColor: MotionForgeColors.bgElevated,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: MotionForgeColors.borderStrong),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 520),
        child: SizedBox(
          width: 520,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildSearchHeader(),
              const Divider(height: 1, color: MotionForgeColors.border),
              Flexible(
                child: filtered.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.symmetric(vertical: 32),
                        child: Text(
                          'Nenhum comando encontrado.',
                          style: TextStyle(color: MotionForgeColors.textMuted),
                        ),
                      )
                    : _buildCategorizedList(filtered, activeIndex),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSearchHeader() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          const Icon(
            Icons.search_rounded,
            size: 18,
            color: MotionForgeColors.accent,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _searchController,
              focusNode: _searchFocusNode,
              autofocus: true,
              style: const TextStyle(
                color: MotionForgeColors.textPrimary,
                fontSize: 13.5,
              ),
              cursorColor: MotionForgeColors.accent,
              onChanged: (_) => setState(() => _selectedIndex = 0),
              decoration: const InputDecoration(
                hintText: 'Buscar comando ou ação...',
                hintStyle: TextStyle(
                  color: MotionForgeColors.textMuted,
                  fontSize: 13.5,
                ),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                isDense: true,
                contentPadding: EdgeInsets.symmetric(vertical: 6),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            decoration: BoxDecoration(
              color: MotionForgeColors.bgSurface,
              borderRadius: BorderRadius.circular(5),
              border: Border.all(color: MotionForgeColors.border),
            ),
            child: Text(
              'ESC',
              style: GoogleFonts.jetBrainsMono(
                fontSize: 10.5,
                color: MotionForgeColors.textMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategorizedList(
    List<_PaletteAction> actions,
    int activeIndex,
  ) {
    final rows = <Widget>[];
    String? currentCategory;

    for (var i = 0; i < actions.length; i++) {
      final action = actions[i];
      if (action.category != currentCategory) {
        currentCategory = action.category;
        rows.add(
          Padding(
            padding: EdgeInsets.fromLTRB(14, i == 0 ? 10 : 12, 14, 4),
            child: Text(
              currentCategory.toUpperCase(),
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.8,
                color: MotionForgeColors.textMuted,
              ),
            ),
          ),
        );
      }

      rows.add(
        _PaletteActionTile(
          action: action,
          isSelected: i == activeIndex,
          onHover: () {
            if (_selectedIndex != i) {
              setState(() => _selectedIndex = i);
            }
          },
          onTap: () => _executeAction(action),
        ),
      );
    }

    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.only(bottom: 10),
      children: rows,
    );
  }
}

class _PaletteAction {
  const _PaletteAction({
    required this.category,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onExecute,
    this.shortcut,
  });

  final String category;
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onExecute;
  final String? shortcut;
}

class _PaletteActionTile extends StatelessWidget {
  const _PaletteActionTile({
    required this.action,
    required this.isSelected,
    required this.onHover,
    required this.onTap,
  });

  final _PaletteAction action;
  final bool isSelected;
  final VoidCallback onHover;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => onHover(),
      child: InkWell(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? MotionForgeColors.bgHover : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected
                  ? MotionForgeColors.borderStrong
                  : Colors.transparent,
            ),
          ),
          child: Row(
            children: [
              Icon(
                action.icon,
                size: 16,
                color: isSelected
                    ? MotionForgeColors.accent
                    : MotionForgeColors.textSecondary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      action.title,
                      style: const TextStyle(
                        color: MotionForgeColors.textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Text(
                      action.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: MotionForgeColors.textMuted,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              if (action.shortcut != null)
                Container(
                  margin: const EdgeInsets.only(left: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: MotionForgeColors.bgSurface,
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(color: MotionForgeColors.border),
                  ),
                  child: Text(
                    action.shortcut!,
                    style: GoogleFonts.jetBrainsMono(
                      fontSize: 10.5,
                      color: MotionForgeColors.textSecondary,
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
