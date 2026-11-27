import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:motion_forge/models/harness_info.dart';
import 'package:motion_forge/models/project_session.dart';
import 'package:motion_forge/providers/sessions_provider.dart';
import 'package:motion_forge/theme/motion_forge_theme.dart';
import 'package:motion_forge/widgets/topbar/motion_forge_topbar.dart';

class _FakeSessionsNotifier extends SessionsNotifier {
  _FakeSessionsNotifier(this._initial);

  final SessionsState _initial;

  @override
  SessionsState build() => _initial;
}

ProjectSession _makeSession(String id, String name) {
  return ProjectSession(
    id: id,
    name: name,
    projectPath: r'C:\Users\nathan.lima\Videos\motion forge',
    harness: const HarnessInfo(
      id: 'agy',
      name: 'Antigravity CLI',
      subtitle: 'AGY Agent',
      command: 'agy',
      version: '1.5.17',
      isInstalled: true,
      kind: HarnessKind.agy,
      accentColor: MotionForgeColors.accent,
    ),
  );
}

void main() {
  const windowManagerChannel = MethodChannel('window_manager');

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(windowManagerChannel, (call) async {
      if (call.method == 'isMaximized') return false;
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(windowManagerChannel, null);
  });

  Future<void> pumpTopBar(
    WidgetTester tester, {
    required SessionsState initialState,
    double width = 1400,
  }) async {
    await tester.binding.setSurfaceSize(Size(width, 100));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionsProvider.overrideWith(() => _FakeSessionsNotifier(initialState)),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: MotionForgeTopBar(),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('pins window controls to the extreme right with 0 tabs', (tester) async {
    await pumpTopBar(
      tester,
      initialState: const SessionsState(sessions: [], showingNewTab: true),
    );

    final closeRect = tester.getRect(find.byTooltip('Fechar'));
    final maxRect = tester.getRect(find.byTooltip('Maximizar'));
    final minRect = tester.getRect(find.byTooltip('Minimizar'));

    expect(closeRect.right, closeTo(1400.0, 0.1));
    expect(maxRect.right, closeTo(closeRect.left, 0.1));
    expect(minRect.right, closeTo(maxRect.left, 0.1));
  });

  testWidgets('pins window controls to the extreme right with 1 tab', (tester) async {
    final session = _makeSession('s1', 'motion forge');
    await pumpTopBar(
      tester,
      initialState: SessionsState(
        sessions: [session],
        activeSessionId: session.id,
        showingNewTab: false,
      ),
    );

    final closeRect = tester.getRect(find.byTooltip('Fechar'));
    expect(closeRect.right, closeTo(1400.0, 0.1));
  });

  testWidgets('pins window controls to the extreme right when many tabs overflow', (tester) async {
    final sessions = List.generate(
      12,
      (i) => _makeSession('s$i', 'Projeto Muito Longo Número $i'),
    );
    await pumpTopBar(
      tester,
      initialState: SessionsState(
        sessions: sessions,
        activeSessionId: sessions.first.id,
        showingNewTab: false,
      ),
    );

    final closeRect = tester.getRect(find.byTooltip('Fechar'));
    expect(closeRect.right, closeTo(1400.0, 0.1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows unread scene update dot when hasUnreadSceneUpdate is true', (tester) async {
    final sessionWithUpdate = _makeSession('s1', 'Projeto Cena').copyWith(
      hasUnreadSceneUpdate: true,
    );
    await pumpTopBar(
      tester,
      initialState: SessionsState(
        sessions: [sessionWithUpdate],
        activeSessionId: sessionWithUpdate.id,
        showingNewTab: false,
      ),
    );

    final dotFinder = find.byWidgetPredicate(
      (w) =>
          w is Container &&
          w.decoration is BoxDecoration &&
          (w.decoration as BoxDecoration).shape == BoxShape.circle &&
          (w.decoration as BoxDecoration).color == MotionForgeColors.accent,
    );
    expect(dotFinder, findsOneWidget);
  });
}
