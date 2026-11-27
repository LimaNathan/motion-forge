import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../models/project_session.dart';
import '../../providers/sessions_provider.dart';
import '../../theme/motion_forge_theme.dart';
import 'command_palette_dialog.dart';

/// Bottom command bar supporting internal slash actions, PTY pass-through,
/// command history navigation, and Tab autocompletion.
class CommandInputBar extends ConsumerStatefulWidget {
  const CommandInputBar({
    super.key,
    required this.session,
    this.onOpenCommandPalette,
    this.onCommandSubmitted,
  });

  final ProjectSession session;
  final VoidCallback? onOpenCommandPalette;
  final VoidCallback? onCommandSubmitted;

  @override
  ConsumerState<CommandInputBar> createState() => _CommandInputBarState();
}

class _CommandInputBarState extends ConsumerState<CommandInputBar> {
  static const List<String> _slashCommands = [
    '/motion',
    '/canvas',
    '/preview',
    '/sound',
    '/briefing',
    '/ajustes',
    '/resultados',
  ];

  final TextEditingController _controller = TextEditingController();
  late final FocusNode _focusNode;

  int _historyIndex = -1;
  String _draftInput = '';

  @override
  void initState() {
    super.initState();
    _focusNode = FocusNode(onKeyEvent: _handleKeyEvent);
  }

  @override
  void didUpdateWidget(covariant CommandInputBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session.id != widget.session.id) {
      _historyIndex = -1;
      _draftInput = '';
      _controller.clear();
    }
  }

  @override
  void dispose() {
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }

    if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
      _cycleHistoryUp();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
      _cycleHistoryDown();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.tab) {
      _autocompleteSlashCommand();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _cycleHistoryUp() {
    final history = widget.session.commandHistory;
    if (history.isEmpty) return;

    if (_historyIndex == -1) {
      _draftInput = _controller.text;
      _historyIndex = history.length - 1;
    } else if (_historyIndex > 0) {
      _historyIndex--;
    }

    _setInputText(history[_historyIndex]);
  }

  void _cycleHistoryDown() {
    final history = widget.session.commandHistory;
    if (_historyIndex == -1 || history.isEmpty) return;

    if (_historyIndex < history.length - 1) {
      _historyIndex++;
      _setInputText(history[_historyIndex]);
    } else {
      _historyIndex = -1;
      _setInputText(_draftInput);
    }
  }

  void _autocompleteSlashCommand() {
    final raw = _controller.text.trim();
    if (raw.isEmpty) {
      _setInputText(_slashCommands.first);
      return;
    }

    final exactIndex = _slashCommands.indexOf(raw.toLowerCase());
    if (exactIndex >= 0) {
      final nextIndex = (exactIndex + 1) % _slashCommands.length;
      _setInputText(_slashCommands[nextIndex]);
      return;
    }

    final normalized = raw.startsWith('/') ? raw.toLowerCase() : '/${raw.toLowerCase()}';
    final match = _slashCommands.firstWhere(
      (cmd) => cmd.startsWith(normalized),
      orElse: () => '',
    );

    if (match.isNotEmpty) {
      _setInputText(match);
    }
  }

  void _setInputText(String value) {
    _controller.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
    _focusNode.requestFocus();
  }

  void _submit() {
    final text = _controller.text.trim();
    if (text.isEmpty) return;

    final notifier = ref.read(sessionsProvider.notifier);
    final lower = text.toLowerCase();

    switch (lower) {
      case '/canvas':
      case '/preview':
      case '/sound':
      case '/ajustes':
        notifier.setStudioTab(widget.session.id, StudioTab.canvas);
        break;
      case '/briefing':
        notifier.setStudioTab(widget.session.id, StudioTab.briefing);
        break;
      case '/resultados':
      case '/results':
        notifier.setStudioTab(widget.session.id, StudioTab.results);
        break;
      default:
        final ptyController = notifier.getPtyController(widget.session.id);
        ptyController?.writeCommand(text);
        notifier.addCommandHistory(widget.session.id, text);
    }

    _historyIndex = -1;
    _draftInput = '';
    _controller.clear();
    _focusNode.unfocus();
    widget.onCommandSubmitted?.call();
  }

  void _triggerPalette() {
    if (widget.onOpenCommandPalette != null) {
      widget.onOpenCommandPalette!();
    } else {
      CommandPaletteDialog.show(context, session: widget.session);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: const BoxDecoration(
        color: MotionForgeColors.bgSurface,
        border: Border(
          top: BorderSide(color: MotionForgeColors.border),
        ),
      ),
      child: Row(
        children: [
          Text(
            '/',
            style: GoogleFonts.jetBrainsMono(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: MotionForgeColors.accent,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _controller,
              focusNode: _focusNode,
              style: GoogleFonts.jetBrainsMono(
                fontSize: 13,
                color: MotionForgeColors.textPrimary,
              ),
              cursorColor: MotionForgeColors.accent,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                hintText: 'Digite um comando...',
                hintStyle: GoogleFonts.jetBrainsMono(
                  fontSize: 13,
                  color: MotionForgeColors.textMuted,
                ),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 8),
              ),
            ),
          ),
          const SizedBox(width: 8),
          _InputHintChip(
            label: '↑ Histórico',
            onTap: _cycleHistoryUp,
          ),
          const SizedBox(width: 6),
          _InputHintChip(
            label: 'Tab Completar',
            onTap: _autocompleteSlashCommand,
          ),
          const SizedBox(width: 6),
          _InputHintChip(
            label: 'Ctrl + K Comandos',
            onTap: _triggerPalette,
          ),
        ],
      ),
    );
  }
}

class _InputHintChip extends StatelessWidget {
  const _InputHintChip({
    required this.label,
    required this.onTap,
  });

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      hoverColor: MotionForgeColors.bgHover,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: MotionForgeColors.bgElevated,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: MotionForgeColors.border),
        ),
        child: Text(
          label,
          style: GoogleFonts.jetBrainsMono(
            fontSize: 11,
            color: MotionForgeColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
