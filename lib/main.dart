import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:media_kit/media_kit.dart';
import 'package:window_manager/window_manager.dart';

import 'providers/sessions_provider.dart';
import 'theme/motion_forge_theme.dart';
import 'widgets/new_tab/new_session_view.dart';
import 'widgets/topbar/motion_forge_topbar.dart';
import 'widgets/workspace/workspace_view.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  await windowManager.ensureInitialized();

  const windowOptions = WindowOptions(
    size: Size(1400, 860),
    minimumSize: Size(1060, 660),
    center: true,
    backgroundColor: MotionForgeColors.bgBase,
    titleBarStyle: TitleBarStyle.hidden,
    title: 'Motion Forge',
  );

  await windowManager.waitUntilReadyToShow(windowOptions, () async {
    await windowManager.show();
    await windowManager.focus();
  });

  runApp(const ProviderScope(child: MotionForgeApp()));
}

/// Root application widget configuring the dark Motion Forge theme.
class MotionForgeApp extends StatelessWidget {
  const MotionForgeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Motion Forge',
      debugShowCheckedModeBanner: false,
      theme: MotionForgeTheme.darkTheme,
      home: const MotionForgeShell(),
    );
  }
}

/// Top-level frameless desktop shell managing the top bar and persistent workspaces.
class MotionForgeShell extends ConsumerStatefulWidget {
  const MotionForgeShell({super.key});

  @override
  ConsumerState<MotionForgeShell> createState() => _MotionForgeShellState();
}

class _MotionForgeShellState extends ConsumerState<MotionForgeShell> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (!mounted) return;
      unawaited(ref.read(sessionsProvider.notifier).restoreSavedSessions());
    });
  }

  @override
  Widget build(BuildContext context) {
    final sessionsState = ref.watch(sessionsProvider);
    final sessions = sessionsState.sessions;
    final showNewTab = sessionsState.showingNewTab || sessions.isEmpty;

    final activeIndex = sessions.isEmpty
        ? 0
        : sessions
            .indexWhere((s) => s.id == sessionsState.activeSessionId)
            .clamp(0, sessions.length - 1);

    return Scaffold(
      backgroundColor: MotionForgeColors.bgBase,
      body: Column(
        children: [
          const MotionForgeTopBar(),
          Expanded(
            child: Stack(
              children: [
                if (sessions.isNotEmpty)
                  Offstage(
                    offstage: showNewTab,
                    child: IndexedStack(
                      index: activeIndex,
                      children: [
                        for (final session in sessions)
                          WorkspaceView(
                            key: ValueKey(session.id),
                            session: session,
                          ),
                      ],
                    ),
                  ),
                if (showNewTab) const NewSessionView(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
