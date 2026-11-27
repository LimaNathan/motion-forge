import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:motion_forge/models/harness_info.dart';
import 'package:motion_forge/models/project_session.dart';
import 'package:motion_forge/providers/sessions_provider.dart';
import 'package:motion_forge/services/pty_session_controller.dart';
import 'package:motion_forge/theme/motion_forge_theme.dart';
import 'package:motion_forge/widgets/terminal/command_palette_dialog.dart';
import 'package:motion_forge/widgets/terminal/terminal_pane.dart';
import 'package:xterm/xterm.dart';

class _FakePtySessionController extends PtySessionController {
  _FakePtySessionController({
    required super.projectPath,
    required super.harness,
  });

  final List<String> writtenRaw = [];
  final List<String> writtenCommands = [];

  @override
  bool get isRunning => true;

  @override
  Future<void> start() async {}

  @override
  void writeRaw(String text) {
    writtenRaw.add(text);
  }

  @override
  void writeCommand(String cmd) {
    writtenCommands.add(cmd);
    super.writeCommand(cmd);
  }

  @override
  void dispose() {}
}

class _FakeSessionsNotifier extends SessionsNotifier {
  _FakeSessionsNotifier(this._initial, this._pty);

  final SessionsState _initial;
  final PtySessionController _pty;

  @override
  SessionsState build() {
    super.build();
    return _initial;
  }

  @override
  PtySessionController? getPtyController(String sessionId) => _pty;

  @override
  void scheduleSave() {}
}

ProjectSession _makeSession() {
  return ProjectSession(
    id: 'session_1',
    name: 'Test Project',
    projectPath: r'C:\Users\nathan.lima\Projetos\motion-forge',
    harness: const HarnessInfo(
      id: 'claude',
      name: 'Claude Code',
      subtitle: 'Claude CLI',
      command: 'claude',
      version: '1.0.0',
      isInstalled: true,
      kind: HarnessKind.claude,
      accentColor: Color(0xFFF59E0B),
    ),
  );
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('MotionForgeTheme uses Space Grotesk in textTheme', (tester) async {
    final theme = MotionForgeTheme.darkTheme;
    expect(theme.textTheme.bodyMedium?.fontFamily, contains('SpaceGrotesk'));
  });

  testWidgets(
    'TerminalPane forwards letters, Enter, Backspace, arrows, Ctrl+C, Tab, Escape to PTY and opens Ctrl+K palette',
    (tester) async {
      final session = _makeSession();
      final fakePty = _FakePtySessionController(
        projectPath: session.projectPath,
        harness: session.harness,
      );
      final initialState = SessionsState(
        sessions: [session],
        activeSessionId: session.id,
        showingNewTab: false,
      );

      await tester.binding.setSurfaceSize(const Size(1200, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionsProvider.overrideWith(
              () => _FakeSessionsNotifier(initialState, fakePty),
            ),
          ],
          child: MaterialApp(
            theme: MotionForgeTheme.darkTheme,
            home: Scaffold(
              body: TerminalPane(session: session),
            ),
          ),
        ),
      );
      await tester.pump();

      // Clicking inside the terminal area ensures TerminalView has focus.
      await tester.tap(find.byType(TerminalView));
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.keyH);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyI);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyC);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyC);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);

      await tester.pump();

      expect(
        fakePty.writtenRaw,
        containsAllInOrder([
          'h',
          'i',
          '\r',
          '\x7f',
          '\x1b[A',
          '\t',
          '\x1b',
          '\x03',
        ]),
      );

      // Ctrl+K opens CommandPaletteDialog without sending anything to PTY.
      final countBeforeCtrlK = fakePty.writtenRaw.length;
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.keyK);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.keyK);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();

      expect(find.byType(CommandPaletteDialog), findsOneWidget);
      expect(fakePty.writtenRaw.length, countBeforeCtrlK);

      // Closing the palette returns focus to the terminal.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(CommandPaletteDialog), findsNothing);

      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.pump();
      expect(fakePty.writtenRaw.last, 'z');
    },
  );

  testWidgets(
    'CommandInputBar only captures keyboard when clicked and returns focus to TerminalView on submit',
    (tester) async {
      final session = _makeSession();
      final fakePty = _FakePtySessionController(
        projectPath: session.projectPath,
        harness: session.harness,
      );
      final initialState = SessionsState(
        sessions: [session],
        activeSessionId: session.id,
        showingNewTab: false,
      );

      await tester.binding.setSurfaceSize(const Size(1200, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionsProvider.overrideWith(
              () => _FakeSessionsNotifier(initialState, fakePty),
            ),
          ],
          child: MaterialApp(
            theme: MotionForgeTheme.darkTheme,
            home: Scaffold(
              body: TerminalPane(session: session),
            ),
          ),
        ),
      );
      await tester.pump();

      // Initially typing goes straight to TerminalView, not CommandInputBar.
      await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      await tester.pump();
      expect(fakePty.writtenRaw, ['a']);

      // Clicking CommandInputBar focuses its TextField.
      await tester.tap(find.byType(TextField));
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'status');
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pump();

      expect(fakePty.writtenCommands, ['status']);

      // After submitting, focus returns to TerminalView.
      await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
      await tester.pump();
      expect(fakePty.writtenRaw.last, 'b');
    },
  );

  testWidgets(
    'TerminalPane sends ESC+CR (\\x1b\\r) on Shift+Enter and CR (\\r) on plain Enter',
    (tester) async {
      final session = _makeSession();
      final fakePty = _FakePtySessionController(
        projectPath: session.projectPath,
        harness: session.harness,
      );
      final initialState = SessionsState(
        sessions: [session],
        activeSessionId: session.id,
        showingNewTab: false,
      );

      await tester.binding.setSurfaceSize(const Size(1200, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionsProvider.overrideWith(
              () => _FakeSessionsNotifier(initialState, fakePty),
            ),
          ],
          child: MaterialApp(
            theme: MotionForgeTheme.darkTheme,
            home: Scaffold(
              body: TerminalPane(session: session),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.byType(TerminalView));
      await tester.pump();

      // Shift+Enter sends newline without submit (\x1b\r).
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.numpadEnter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.numpadEnter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);

      // Plain Enter still submits with \r.
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump(const Duration(milliseconds: 350));

      expect(fakePty.writtenRaw, ['\x1b\r', '\x1b\r', '\r']);
    },
  );

  testWidgets(
    'TerminalPane buffers Windows dead keys so accented vowels and dead+space do not duplicate',
    (tester) async {
      final session = _makeSession();
      final fakePty = _FakePtySessionController(
        projectPath: session.projectPath,
        harness: session.harness,
      );
      final initialState = SessionsState(
        sessions: [session],
        activeSessionId: session.id,
        showingNewTab: false,
      );

      await tester.binding.setSurfaceSize(const Size(1200, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionsProvider.overrideWith(
              () => _FakeSessionsNotifier(initialState, fakePty),
            ),
          ],
          child: MaterialApp(
            theme: MotionForgeTheme.darkTheme,
            home: Scaffold(
              body: TerminalPane(session: session),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.byType(TerminalView));
      await tester.pump(const Duration(milliseconds: 350));

      // ~ + a -> ã (not ~ã)
      await tester.sendKeyEvent(LogicalKeyboardKey.quote, character: '~');
      await tester.sendKeyEvent(LogicalKeyboardKey.keyA, character: 'ã');

      // ´ + e -> é
      await tester.sendKeyEvent(
        LogicalKeyboardKey.bracketLeft,
        character: '´',
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.keyE, character: 'é');

      // ^ + o -> ô
      await tester.sendKeyEvent(LogicalKeyboardKey.quote, character: '^');
      await tester.sendKeyEvent(LogicalKeyboardKey.keyO, character: 'ô');

      // ` + a -> à
      await tester.sendKeyEvent(LogicalKeyboardKey.backquote, character: '`');
      await tester.sendKeyEvent(LogicalKeyboardKey.keyA, character: 'à');

      // ¨ + u -> ü
      await tester.sendKeyEvent(LogicalKeyboardKey.digit6, character: '¨');
      await tester.sendKeyEvent(LogicalKeyboardKey.keyU, character: 'ü');

      // Direct ç key -> ç
      await tester.sendKeyEvent(LogicalKeyboardKey.semicolon, character: 'ç');

      // ~ + Space (Windows WM_CHAR emits '~') -> ~
      await tester.sendKeyEvent(LogicalKeyboardKey.quote, character: '~');
      await tester.sendKeyEvent(LogicalKeyboardKey.space, character: '~');

      // ~ + Space (fallback space character) -> ~
      await tester.sendKeyEvent(LogicalKeyboardKey.quote, character: '~');
      await tester.sendKeyEvent(LogicalKeyboardKey.space, character: ' ');

      // ~ + Shift + A -> Ã (modifier preserved across dead key)
      await tester.sendKeyEvent(LogicalKeyboardKey.quote, character: '~');
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyA, character: 'Ã');
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);

      // Non-combining ~ + / -> ~/
      await tester.sendKeyEvent(LogicalKeyboardKey.quote, character: '~');
      await tester.sendKeyEvent(LogicalKeyboardKey.slash, character: '/');

      await tester.pump();

      expect(
        fakePty.writtenRaw,
        ['ã', 'é', 'ô', 'à', 'ü', 'ç', '~', '~', 'Ã', '~', '/'],
      );
    },
  );

  testWidgets(
    'TerminalPane uses native Cascadia Mono font with fallbacks and legible ANSI theme',
    (tester) async {
      final session = _makeSession();
      final fakePty = _FakePtySessionController(
        projectPath: session.projectPath,
        harness: session.harness,
      );
      final initialState = SessionsState(
        sessions: [session],
        activeSessionId: session.id,
        showingNewTab: false,
      );

      await tester.binding.setSurfaceSize(const Size(1200, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionsProvider.overrideWith(
              () => _FakeSessionsNotifier(initialState, fakePty),
            ),
          ],
          child: MaterialApp(
            theme: MotionForgeTheme.darkTheme,
            home: Scaffold(
              body: TerminalPane(session: session),
            ),
          ),
        ),
      );
      await tester.pump();

      final terminalView = tester.widget<TerminalView>(
        find.byType(TerminalView),
      );
      expect(terminalView.textStyle.fontFamily, 'Cascadia Mono');
      expect(
        terminalView.textStyle.fontFamilyFallback,
        containsAll(['Consolas', 'Courier New', 'Segoe UI Symbol', 'Segoe UI Emoji']),
      );
      expect(
        MotionForgeTheme.terminalTheme.black,
        isNot(MotionForgeTheme.terminalTheme.background),
      );
      expect(
        MotionForgeTheme.terminalTheme.brightBlack.computeLuminance(),
        greaterThan(MotionForgeTheme.terminalTheme.black.computeLuminance()),
      );
    },
  );
}
