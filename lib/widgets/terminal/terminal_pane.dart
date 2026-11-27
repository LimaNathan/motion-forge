import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:path/path.dart' as p;
import 'package:xterm/xterm.dart';

import '../../models/harness_info.dart';
import '../../models/project_session.dart';
import '../../providers/sessions_provider.dart';
import '../../services/pty_session_controller.dart';
import '../../theme/motion_forge_theme.dart';
import '../common/harness_icon.dart';
import 'command_input_bar.dart';
import 'command_palette_dialog.dart';

/// Left-hand terminal workspace containing status bar, xterm view, and command bar.
class TerminalPane extends ConsumerStatefulWidget {
  const TerminalPane({super.key, required this.session});

  final ProjectSession session;

  @override
  ConsumerState<TerminalPane> createState() => _TerminalPaneState();
}

class _TerminalPaneState extends ConsumerState<TerminalPane> {
  static const Set<String> _deadKeyChars = {
    '~',
    '´',
    '^',
    '`',
    '¨',
    '˜',
    'ˆ',
    'ˋ',
    'ˊ',
    '\u0300',
    '\u0301',
    '\u0302',
    '\u0303',
    '\u0308',
  };

  static final Set<LogicalKeyboardKey> _modifierKeys = {
    LogicalKeyboardKey.shift,
    LogicalKeyboardKey.shiftLeft,
    LogicalKeyboardKey.shiftRight,
    LogicalKeyboardKey.control,
    LogicalKeyboardKey.controlLeft,
    LogicalKeyboardKey.controlRight,
    LogicalKeyboardKey.alt,
    LogicalKeyboardKey.altLeft,
    LogicalKeyboardKey.altRight,
    LogicalKeyboardKey.meta,
    LogicalKeyboardKey.metaLeft,
    LogicalKeyboardKey.metaRight,
    LogicalKeyboardKey.capsLock,
    LogicalKeyboardKey.numLock,
    LogicalKeyboardKey.scrollLock,
    LogicalKeyboardKey.fn,
    LogicalKeyboardKey.fnLock,
  };

  final TerminalController _terminalController = TerminalController();
  final FocusNode _terminalFocusNode = FocusNode();
  String? _pendingDeadKey;

  @override
  void initState() {
    super.initState();
    _terminalFocusNode.addListener(_handleTerminalFocusChange);
    _scheduleTerminalFocus();
  }

  @override
  void didUpdateWidget(covariant TerminalPane oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session.id != widget.session.id) {
      _pendingDeadKey = null;
    }
  }

  @override
  void dispose() {
    _terminalFocusNode.removeListener(_handleTerminalFocusChange);
    _terminalFocusNode.dispose();
    _terminalController.dispose();
    super.dispose();
  }

  void _handleTerminalFocusChange() {
    if (!_terminalFocusNode.hasFocus) {
      _pendingDeadKey = null;
    }
  }

  void _requestTerminalFocus() {
    if (!mounted) return;
    if (!_terminalFocusNode.hasFocus) {
      _terminalFocusNode.requestFocus();
    }
  }

  void _scheduleTerminalFocus() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _requestTerminalFocus();
    });
  }

  Future<void> _openCommandPalette() async {
    await CommandPaletteDialog.show(context, session: widget.session);
    _requestTerminalFocus();
  }

  void _clearTerminal() {
    final pty = ref
        .read(sessionsProvider.notifier)
        .getPtyController(widget.session.id);
    pty?.writeRaw('\x0c');
    _requestTerminalFocus();
  }

  KeyEventResult? _handleDeadKeyEvent(
    KeyEvent event,
    PtySessionController? pty,
  ) {
    final char = event.character;

    if (event is KeyRepeatEvent) {
      if (char != null && _deadKeyChars.contains(char)) {
        return KeyEventResult.handled;
      }
      return null;
    }

    if (event is! KeyDownEvent) {
      return null;
    }

    if (_pendingDeadKey == null) {
      if (char != null && _deadKeyChars.contains(char)) {
        _pendingDeadKey = char;
        return KeyEventResult.handled;
      }
      return null;
    }

    final pending = _pendingDeadKey!;

    if (event.logicalKey == LogicalKeyboardKey.backspace) {
      _pendingDeadKey = null;
      return KeyEventResult.handled;
    }

    if (event.logicalKey == LogicalKeyboardKey.space) {
      _pendingDeadKey = null;
      if (char == pending) {
        return KeyEventResult.ignored;
      }
      pty?.writeRaw(pending);
      return KeyEventResult.handled;
    }

    final isControlOrEmpty =
        char == null ||
        char.isEmpty ||
        char.runes.first < 0x20 ||
        char.runes.first == 0x7F;
    if (isControlOrEmpty) {
      _pendingDeadKey = null;
      pty?.writeRaw(pending);
      return null;
    }

    if (_deadKeyChars.contains(char)) {
      if (char == pending) {
        _pendingDeadKey = null;
        pty?.writeRaw(pending);
        return KeyEventResult.ignored;
      }
      pty?.writeRaw(pending);
      _pendingDeadKey = char;
      return KeyEventResult.handled;
    }

    if (char.length > 1 && char.startsWith(pending)) {
      _pendingDeadKey = null;
      return KeyEventResult.ignored;
    }

    if (char.length == 1 && char.runes.first <= 0x7E) {
      _pendingDeadKey = null;
      pty?.writeRaw(pending);
      return KeyEventResult.ignored;
    }

    _pendingDeadKey = null;
    return KeyEventResult.ignored;
  }

  KeyEventResult _handleTerminalKeyEvent(FocusNode node, KeyEvent event) {
    final pty = ref
        .read(sessionsProvider.notifier)
        .getPtyController(widget.session.id);

    final ctrl = HardwareKeyboard.instance.isControlPressed;
    final alt = HardwareKeyboard.instance.isAltPressed;
    final meta = HardwareKeyboard.instance.isMetaPressed;
    final shift = HardwareKeyboard.instance.isShiftPressed;

    final isCtrlK =
        event.logicalKey == LogicalKeyboardKey.keyK &&
        ctrl &&
        !alt &&
        !meta &&
        !shift;

    if (isCtrlK) {
      if (event is KeyDownEvent) {
        _pendingDeadKey = null;
        unawaited(_openCommandPalette());
        return KeyEventResult.handled;
      }
      if (event is KeyRepeatEvent) {
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }

    if (event is KeyUpEvent || _modifierKeys.contains(event.logicalKey)) {
      return KeyEventResult.ignored;
    }

    if (!ctrl && !alt && !meta) {
      final deadKeyResult = _handleDeadKeyEvent(event, pty);
      if (deadKeyResult != null) {
        return deadKeyResult;
      }
    } else if (_pendingDeadKey != null) {
      _pendingDeadKey = null;
    }

    final isEnter =
        event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.numpadEnter;
    if (isEnter && shift && !ctrl && !alt && !meta) {
      if (event is KeyDownEvent || event is KeyRepeatEvent) {
        pty?.writeRaw('\x1b\r');
        return KeyEventResult.handled;
      }
    }

    return KeyEventResult.ignored;
  }

  String _summarizeProjectPath(String fullPath) {
    final parts = p.split(fullPath);
    if (parts.length <= 2) return fullPath;
    return '...${p.separator}${parts[parts.length - 2]}${p.separator}${parts.last}';
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(
      sessionsProvider.select(
        (s) => !s.showingNewTab && s.activeSessionId == widget.session.id,
      ),
      (previous, next) {
        if (next && previous != true) {
          _scheduleTerminalFocus();
        }
      },
    );

    final ptyController = ref
        .read(sessionsProvider.notifier)
        .getPtyController(widget.session.id);

    final useHardwareKeyboardOnly =
        Platform.isWindows || Platform.isLinux || Platform.isMacOS;

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.keyK, control: true):
            _openCommandPalette,
      },
      child: Container(
        color: MotionForgeColors.bgBase,
        child: Column(
          children: [
            _TerminalStatusBar(
              harnessKind: widget.session.harness.kind,
              harnessName: widget.session.harness.name,
              shortPath: _summarizeProjectPath(widget.session.projectPath),
              fullPath: widget.session.projectPath,
              onOpenPalette: _openCommandPalette,
              onClearTerminal: _clearTerminal,
            ),
            Expanded(
              child: ptyController == null
                  ? const Center(
                      child: Text(
                        'Sessão de terminal não iniciada.',
                        style: TextStyle(color: MotionForgeColors.textMuted),
                      ),
                    )
                  : Listener(
                      behavior: HitTestBehavior.translucent,
                      onPointerDown: (_) => _requestTerminalFocus(),
                      child: TerminalView(
                        ptyController.terminal,
                        key: ValueKey(widget.session.id),
                        controller: _terminalController,
                        focusNode: _terminalFocusNode,
                        theme: MotionForgeTheme.terminalTheme,
                        textStyle: const TerminalStyle(
                          fontFamily: 'Cascadia Mono',
                          fontFamilyFallback: [
                            'Consolas',
                            'Courier New',
                            'Segoe UI Symbol',
                            'Segoe UI Emoji',
                            'monospace',
                          ],
                          fontSize: 13.5,
                        ),
                        padding: const EdgeInsets.all(16),
                        autofocus: true,
                        hardwareKeyboardOnly: useHardwareKeyboardOnly,
                        onKeyEvent: _handleTerminalKeyEvent,
                      ),
                    ),
            ),
            CommandInputBar(
              session: widget.session,
              onOpenCommandPalette: _openCommandPalette,
              onCommandSubmitted: _requestTerminalFocus,
            ),
          ],
        ),
      ),
    );
  }
}

class _TerminalStatusBar extends StatelessWidget {
  const _TerminalStatusBar({
    required this.harnessKind,
    required this.harnessName,
    required this.shortPath,
    required this.fullPath,
    required this.onOpenPalette,
    required this.onClearTerminal,
  });

  final HarnessKind harnessKind;
  final String harnessName;
  final String shortPath;
  final String fullPath;
  final VoidCallback onOpenPalette;
  final VoidCallback onClearTerminal;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: const BoxDecoration(
        color: MotionForgeColors.bgSurface,
        border: Border(
          bottom: BorderSide(color: MotionForgeColors.border),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: MotionForgeColors.bgElevated,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: MotionForgeColors.border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: const BoxDecoration(
                    color: MotionForgeColors.success,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                HarnessIcon(
                  kind: harnessKind,
                  size: 13,
                ),
                const SizedBox(width: 5),
                Text(
                  harnessName,
                  style: const TextStyle(
                    color: MotionForgeColors.textPrimary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Tooltip(
              message: fullPath,
              waitDuration: const Duration(milliseconds: 300),
              child: Text(
                shortPath,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.jetBrainsMono(
                  fontSize: 11.5,
                  color: MotionForgeColors.textSecondary,
                ),
              ),
            ),
          ),
          _StatusActionButton(
            tooltip: 'Paleta de comandos (Ctrl+K)',
            icon: Icons.keyboard_command_key_rounded,
            label: 'Ctrl+K',
            onPressed: onOpenPalette,
          ),
          const SizedBox(width: 4),
          _StatusActionButton(
            tooltip: 'Limpar terminal (Ctrl+L)',
            icon: Icons.cleaning_services_outlined,
            onPressed: onClearTerminal,
          ),
        ],
      ),
    );
  }
}

class _StatusActionButton extends StatelessWidget {
  const _StatusActionButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.label,
  });

  final String tooltip;
  final IconData icon;
  final String? label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(6),
        hoverColor: MotionForgeColors.bgHover,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: MotionForgeColors.textSecondary),
              if (label != null) ...[
                const SizedBox(width: 4),
                Text(
                  label!,
                  style: GoogleFonts.jetBrainsMono(
                    fontSize: 11,
                    color: MotionForgeColors.textSecondary,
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
