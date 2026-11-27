import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../models/harness_info.dart';
import '../models/media_item.dart';
import '../models/project_session.dart';
import '../models/voice_preferences.dart';
import '../services/harness_detector_service.dart';
import '../services/motion_forge_state_sync_service.dart';
import '../services/project_watcher_service.dart';
import '../services/pty_session_controller.dart';
import '../services/session_persistence_service.dart';

/// Shared detector service provider for probing CLI harnesses and tools.
final harnessDetectorServiceProvider = Provider<HarnessDetectorService>(
  (ref) => HarnessDetectorService(),
);

/// Probed list of AI CLI harnesses and PowerShell.
final harnessesProvider =
    AsyncNotifierProvider<HarnessesNotifier, List<HarnessInfo>>(
      HarnessesNotifier.new,
    );

class HarnessesNotifier extends AsyncNotifier<List<HarnessInfo>> {
  @override
  Future<List<HarnessInfo>> build() {
    return ref.read(harnessDetectorServiceProvider).detectHarnesses();
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(harnessDetectorServiceProvider).detectHarnesses(),
    );
  }
}

/// Probed status of `ffmpeg`, `python`, `edge_tts`, and skill scripts path.
final environmentStatusProvider =
    AsyncNotifierProvider<EnvironmentStatusNotifier, EnvironmentStatus>(
      EnvironmentStatusNotifier.new,
    );

class EnvironmentStatusNotifier extends AsyncNotifier<EnvironmentStatus> {
  @override
  Future<EnvironmentStatus> build() {
    return ref.read(harnessDetectorServiceProvider).detectEnvironment();
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(harnessDetectorServiceProvider).detectEnvironment(),
    );
  }
}

/// Shared persistence service provider for saving and restoring workspace tabs.
final sessionPersistenceServiceProvider = Provider<SessionPersistenceService>(
  (ref) => SessionPersistenceService(),
);

/// Root UI state for open project sessions and active workspace tab.
@immutable
class SessionsState {
  const SessionsState({
    this.sessions = const [],
    this.activeSessionId,
    this.showingNewTab = true,
    this.recentProjects = const [],
    this.hasRestored = false,
  });

  final List<ProjectSession> sessions;
  final String? activeSessionId;
  final bool showingNewTab;
  final List<PersistedSessionRecord> recentProjects;
  final bool hasRestored;

  ProjectSession? get activeSession {
    if (showingNewTab || activeSessionId == null) return null;
    for (final session in sessions) {
      if (session.id == activeSessionId) return session;
    }
    return null;
  }

  SessionsState copyWith({
    List<ProjectSession>? sessions,
    String? activeSessionId,
    bool clearActiveSessionId = false,
    bool? showingNewTab,
    List<PersistedSessionRecord>? recentProjects,
    bool? hasRestored,
  }) {
    return SessionsState(
      sessions: sessions ?? this.sessions,
      activeSessionId: clearActiveSessionId
          ? null
          : (activeSessionId ?? this.activeSessionId),
      showingNewTab: showingNewTab ?? this.showingNewTab,
      recentProjects: recentProjects ?? this.recentProjects,
      hasRestored: hasRestored ?? this.hasRestored,
    );
  }
}

/// Manages open project sessions, their PTY controllers, and file watchers.
final sessionsProvider = NotifierProvider<SessionsNotifier, SessionsState>(
  SessionsNotifier.new,
);

class SessionsNotifier extends Notifier<SessionsState> {
  static const Duration _stateSyncDebounce = Duration(milliseconds: 200);
  static const Duration _persistenceDebounce = Duration(milliseconds: 400);

  final MotionForgeStateSyncService _stateSyncService =
      MotionForgeStateSyncService();
  final Map<String, PtySessionController> _ptyControllers = {};
  final Map<String, ProjectWatcherService> _watchers = {};
  final Map<String, StreamSubscription<ProjectSnapshot>> _watcherSubs = {};
  final Map<String, MotionForgeCommandWatcher> _commandWatchers = {};
  final Map<String, Timer> _stateSyncTimers = {};
  Timer? _persistenceSaveTimer;
  Future<void>? _restoreFuture;
  int _nextId = 1;
  bool _disposed = false;

  @visibleForTesting
  bool startPtyOnCreate = true;

  SessionPersistenceService get _persistenceService =>
      ref.read(sessionPersistenceServiceProvider);

  @override
  SessionsState build() {
    _disposed = false;
    _restoreFuture = null;
    ref.onDispose(_disposeAll);
    return const SessionsState();
  }

  /// Restores previously persisted sessions and recent projects from disk once.
  Future<void> restoreSavedSessions() {
    return _restoreFuture ??= _performRestoreSavedSessions();
  }

  Future<void> _performRestoreSavedSessions() async {
    if (_disposed) return;

    final workspace = await _persistenceService.load();
    if (_disposed) return;

    if (workspace == null) {
      state = state.copyWith(hasRestored: true);
      return;
    }

    List<HarnessInfo> harnesses;
    try {
      harnesses = await ref.read(harnessesProvider.future);
    } catch (_) {
      harnesses = const [];
    }
    if (_disposed) return;

    final validRecents = PersistedWorkspace.dedupeRecentProjects(
      workspace.recentProjects
          .where((r) => Directory(r.projectPath).existsSync())
          .toList(),
    );

    final openPathKeys = state.sessions
        .map((s) => PersistedWorkspace.normalizePathKey(s.projectPath))
        .toSet();
    final restoredSessions = <ProjectSession>[];
    final restoredIdBySavedId = <String, String>{};

    for (final record in workspace.sessions) {
      final normalizedPath = p.normalize(record.projectPath);
      if (!Directory(normalizedPath).existsSync()) continue;

      final pathKey = PersistedWorkspace.normalizePathKey(normalizedPath);
      if (!openPathKeys.add(pathKey)) continue;

      final resolvedId = _isIdAvailable(record.id, restoredSessions)
          ? record.id
          : _allocateSessionId();
      restoredIdBySavedId[record.id] = resolvedId;

      final harness = _resolveHarness(record.harnessKind, harnesses);
      final session = ProjectSession(
        id: resolvedId,
        name: record.name,
        projectPath: normalizedPath,
        harness: harness,
        activeTab: record.activeTab,
        favoriteMediaIds: record.favoriteMediaIds.toSet(),
        voicePreferences: record.voicePreferences,
        commandHistory: PersistedSessionRecord.clampCommandHistory(
          record.commandHistory,
        ),
      );

      _registerSessionControllers(session);
      restoredSessions.add(session);
    }

    final mergedSessions = [...state.sessions, ...restoredSessions];
    String? nextActiveId = state.activeSessionId;
    if (nextActiveId == null && mergedSessions.isNotEmpty) {
      final mappedActive = workspace.activeSessionId != null
          ? restoredIdBySavedId[workspace.activeSessionId!]
          : null;
      nextActiveId = mappedActive ?? mergedSessions.first.id;
    }

    final nextShowingNewTab = mergedSessions.isEmpty
        ? true
        : (state.sessions.isNotEmpty
            ? state.showingNewTab
            : workspace.showingNewTab);

    state = state.copyWith(
      sessions: mergedSessions,
      activeSessionId: nextActiveId,
      clearActiveSessionId: nextActiveId == null,
      showingNewTab: nextShowingNewTab,
      recentProjects: validRecents,
      hasRestored: true,
    );

    for (final session in restoredSessions) {
      if (_disposed) break;
      _scheduleStateSync(session.id);
      await _startSessionControllers(session.id, session.projectPath);
    }
  }

  /// Creates and activates a new session, spawning its PTY and project watcher.
  Future<ProjectSession> createSession({
    required String name,
    required String projectPath,
    required HarnessInfo harness,
    StudioTab activeTab = StudioTab.canvas,
    Set<String> favoriteMediaIds = const {},
    VoicePreferences voicePreferences = const VoicePreferences(),
    List<String> commandHistory = const [],
  }) async {
    final normalizedPath = p.normalize(projectPath);
    final id = _allocateSessionId();

    final session = ProjectSession(
      id: id,
      name: name,
      projectPath: normalizedPath,
      harness: harness,
      activeTab: activeTab,
      favoriteMediaIds: Set<String>.unmodifiable(favoriteMediaIds),
      voicePreferences: voicePreferences,
      commandHistory: PersistedSessionRecord.clampCommandHistory(commandHistory),
    );

    _registerSessionControllers(session);

    final recentRecord = PersistedSessionRecord.fromSession(session);
    final updatedRecents = PersistedWorkspace.dedupeRecentProjects([
      recentRecord,
      ...state.recentProjects,
    ]);

    state = state.copyWith(
      sessions: [...state.sessions, session],
      activeSessionId: id,
      showingNewTab: false,
      recentProjects: updatedRecents,
    );
    _scheduleStateSync(id);
    scheduleSave();

    await _startSessionControllers(id, normalizedPath);

    return _findSession(id) ?? session;
  }

  /// Selects an existing session tab and hides the new-tab launcher.
  void selectSession(String id) {
    if (_findSession(id) == null) return;
    if (state.activeSessionId == id && !state.showingNewTab) return;
    state = state.copyWith(
      activeSessionId: id,
      showingNewTab: false,
    );
    scheduleSave();
  }

  /// Closes a session, terminating its PTY and watcher subscriptions.
  void closeSession(String id) {
    _disposeSessionResources(id);

    final remaining = state.sessions.where((s) => s.id != id).toList();
    if (remaining.isEmpty) {
      state = state.copyWith(
        sessions: const [],
        clearActiveSessionId: true,
        showingNewTab: true,
      );
      scheduleSave();
      return;
    }

    final nextActiveId = state.activeSessionId == id
        ? remaining.last.id
        : state.activeSessionId;

    state = state.copyWith(
      sessions: remaining,
      activeSessionId: nextActiveId,
    );
    scheduleSave();
  }

  /// Switches to the New Session launcher view.
  void showNewTab() {
    if (state.showingNewTab) return;
    state = state.copyWith(showingNewTab: true);
    scheduleSave();
  }

  /// Switches the active studio tab for [sessionId].
  void setStudioTab(String sessionId, StudioTab tab) {
    var changed = false;
    _updateSession(sessionId, (session) {
      final nextUnread = tab == StudioTab.canvas
          ? false
          : session.hasUnreadSceneUpdate;
      if (session.activeTab == tab &&
          session.hasUnreadSceneUpdate == nextUnread) {
        return session;
      }
      changed = true;
      return session.copyWith(
        activeTab: tab,
        hasUnreadSceneUpdate: nextUnread,
      );
    });
    if (changed) {
      _scheduleStateSync(sessionId);
      scheduleSave();
    }
  }

  /// Selects a media item for playback in the Results studio tab.
  void selectMedia(String sessionId, String mediaId) {
    var changed = false;
    _updateSession(sessionId, (session) {
      if (session.selectedMediaId == mediaId) return session;
      changed = true;
      return session.copyWith(selectedMediaId: mediaId);
    });
    if (changed) {
      _scheduleStateSync(sessionId);
    }
  }

  /// Toggles favorite status for [mediaId] in [sessionId].
  void toggleFavoriteMedia(String sessionId, String mediaId) {
    _updateSession(sessionId, (session) {
      final nextFavorites = Set<String>.from(session.favoriteMediaIds);
      if (!nextFavorites.add(mediaId)) {
        nextFavorites.remove(mediaId);
      }
      return session.copyWith(favoriteMediaIds: nextFavorites);
    });
    _scheduleStateSync(sessionId);
    scheduleSave();
  }

  /// Updates Edge-TTS voiceover preferences for [sessionId].
  void updateVoicePreferences(String sessionId, VoicePreferences prefs) {
    var changed = false;
    _updateSession(sessionId, (session) {
      if (session.voicePreferences == prefs) return session;
      changed = true;
      return session.copyWith(voicePreferences: prefs);
    });
    if (changed) {
      _scheduleStateSync(sessionId);
      scheduleSave();
    }
  }

  /// Appends [cmd] to the session command history (avoiding consecutive duplicates).
  void addCommandHistory(String sessionId, String cmd) {
    final trimmed = cmd.trim();
    if (trimmed.isEmpty) return;

    var changed = false;
    _updateSession(sessionId, (session) {
      final history = session.commandHistory;
      if (history.isNotEmpty && history.last == trimmed) {
        return session;
      }
      changed = true;
      return session.copyWith(
        commandHistory: PersistedSessionRecord.clampCommandHistory([
          ...history,
          trimmed,
        ]),
      );
    });
    if (changed) {
      scheduleSave();
    }
  }

  /// Schedules a debounced workspace persistence write to disk.
  void scheduleSave() {
    if (_disposed) return;
    _persistenceSaveTimer?.cancel();
    _persistenceSaveTimer = Timer(_persistenceDebounce, () {
      _persistenceSaveTimer = null;
      if (_disposed) return;
      unawaited(_saveWorkspaceSafely());
    });
  }

  /// Forces an immediate filesystem rescan for [sessionId].
  Future<void> refreshProject(String sessionId) async {
    final watcher = _watchers[sessionId];
    if (watcher == null) return;
    final snapshot = await watcher.refresh();
    _applySnapshot(sessionId, snapshot);
  }

  /// Returns the active [PtySessionController] for [sessionId], if any.
  PtySessionController? getPtyController(String sessionId) {
    return _ptyControllers[sessionId];
  }

  void _applySnapshot(String sessionId, ProjectSnapshot snapshot) {
    if (_disposed) return;
    _updateSession(sessionId, (session) {
      final selectedStillExists = snapshot.mediaItems.any(
        (item) => item.id == session.selectedMediaId,
      );
      final nextSelectedMediaId = selectedStillExists
          ? session.selectedMediaId
          : (snapshot.mediaItems.isNotEmpty
              ? snapshot.mediaItems.first.id
              : null);

      final prevScenePath = session.sceneConfigPath;
      final updated = session.copyWith(
        deliveries: snapshot.deliveries,
        mediaItems: snapshot.mediaItems,
        selectedMediaId: nextSelectedMediaId,
        clearSelectedMediaId: nextSelectedMediaId == null,
        sceneConfigPath: snapshot.sceneConfigPath,
        clearSceneConfigPath: snapshot.sceneConfigPath == null,
        themeConfigPath: snapshot.themeConfigPath,
        clearThemeConfigPath: snapshot.themeConfigPath == null,
        soundConfigPath: snapshot.soundConfigPath,
        clearSoundConfigPath: snapshot.soundConfigPath == null,
        briefingFilePath: snapshot.briefingFilePath,
        clearBriefingFilePath: snapshot.briefingFilePath == null,
      );

      final nextScenePath = updated.sceneConfigPath;
      final sceneUpdated = nextScenePath != null && nextScenePath != prevScenePath;
      if (sceneUpdated && updated.activeTab != StudioTab.canvas) {
        return updated.copyWith(hasUnreadSceneUpdate: true);
      }
      return updated;
    });
    _scheduleStateSync(sessionId);
  }

  Future<void> _startCommandWatcher(String sessionId, String projectPath) async {
    try {
      final commandWatcher = await _stateSyncService.watchCommands(
        projectPath: projectPath,
        onCommand: (command) => unawaited(_handleCommand(sessionId, command)),
      );
      if (_disposed || _findSession(sessionId) == null) {
        await commandWatcher.dispose();
        return;
      }
      _commandWatchers[sessionId] = commandWatcher;
    } catch (_) {
      // Command watching is best-effort and must not disrupt session startup.
    }
  }

  Future<void> _handleCommand(
    String sessionId,
    MotionForgeCommand command,
  ) async {
    if (_disposed) return;
    final session = _findSession(sessionId);
    if (session == null) return;

    switch (command) {
      case FocusTabCommand(:final tab):
        setStudioTab(sessionId, tab);

      case SelectMediaCommand(:final path):
        var matched = _matchMediaByPath(session, path);
        if (matched == null) {
          await refreshProject(sessionId);
          if (_disposed) return;
          final refreshed = _findSession(sessionId);
          if (refreshed != null) {
            matched = _matchMediaByPath(refreshed, path);
          }
        }
        if (matched != null) {
          selectMedia(sessionId, matched.id);
        }

      case OpenTabCommand(:final path, :final name):
        final targetPath = p.normalize(
          p.isAbsolute(path) ? path : p.join(session.projectPath, path),
        );
        if (!await Directory(targetPath).exists()) return;
        if (_disposed) return;
        final tabName = (name != null && name.trim().isNotEmpty)
            ? name.trim()
            : (p.basename(targetPath).isNotEmpty
                ? p.basename(targetPath)
                : targetPath);
        await createSession(
          name: tabName,
          projectPath: targetPath,
          harness: session.harness,
        );

      case UpdateVoiceCommand():
        updateVoicePreferences(
          sessionId,
          command.applyTo(session.voicePreferences),
        );
    }
  }

  MediaItem? _matchMediaByPath(ProjectSession session, String rawPath) {
    final resolved = p.normalize(
      p.isAbsolute(rawPath) ? rawPath : p.join(session.projectPath, rawPath),
    );
    final targetKey = Platform.isWindows ? resolved.toLowerCase() : resolved;

    for (final item in session.mediaItems) {
      final itemPath = p.normalize(item.path);
      final itemKey = Platform.isWindows ? itemPath.toLowerCase() : itemPath;
      if (itemKey == targetKey) return item;
    }
    return null;
  }

  void _scheduleStateSync(String sessionId) {
    if (_disposed) return;
    _stateSyncTimers[sessionId]?.cancel();
    _stateSyncTimers[sessionId] = Timer(_stateSyncDebounce, () {
      _stateSyncTimers.remove(sessionId);
      if (_disposed) return;
      final current = _findSession(sessionId);
      if (current == null) return;
      unawaited(_writeStateSafely(current));
    });
  }

  Future<void> _writeStateSafely(ProjectSession session) async {
    try {
      await _stateSyncService.writeState(session);
    } catch (_) {
      // State export is best-effort and must not interrupt UI operations.
    }
  }

  Future<void> _saveWorkspaceSafely() async {
    try {
      final workspace = PersistedWorkspace(
        sessions: state.sessions
            .map((s) => PersistedSessionRecord.fromSession(s))
            .toList(),
        activeSessionId: state.activeSessionId,
        showingNewTab: state.showingNewTab,
        recentProjects: state.recentProjects,
      );
      await _persistenceService.save(workspace);
    } catch (_) {
      // Workspace persistence is best-effort and must not interrupt UI operations.
    }
  }

  String _allocateSessionId() {
    return 'session_${_nextId++}_${DateTime.now().millisecondsSinceEpoch}';
  }

  bool _isIdAvailable(String candidate, List<ProjectSession> pending) {
    if (state.sessions.any((s) => s.id == candidate)) return false;
    if (pending.any((s) => s.id == candidate)) return false;
    return !_ptyControllers.containsKey(candidate);
  }

  HarnessInfo _resolveHarness(
    HarnessKind preferredKind,
    List<HarnessInfo> harnesses,
  ) {
    for (final harness in harnesses) {
      if (harness.kind == preferredKind && harness.isInstalled) {
        return harness;
      }
    }
    for (final harness in harnesses) {
      if (harness.kind == HarnessKind.powershell && harness.isInstalled) {
        return harness;
      }
    }
    for (final harness in harnesses) {
      if (harness.isInstalled) {
        return harness;
      }
    }
    return const HarnessInfo(
      id: 'powershell',
      name: 'PowerShell',
      subtitle: 'Windows PowerShell',
      command: 'powershell.exe',
      version: null,
      isInstalled: true,
      kind: HarnessKind.powershell,
      accentColor: Color(0xFF0EA5E9),
    );
  }

  void _registerSessionControllers(ProjectSession session) {
    final id = session.id;
    final ptyController = PtySessionController(
      projectPath: session.projectPath,
      harness: session.harness,
      onMediaSaved: (_) => unawaited(refreshProject(id)),
    );
    _ptyControllers[id] = ptyController;

    final watcher = ProjectWatcherService(session.projectPath);
    _watchers[id] = watcher;
    _watcherSubs[id] = watcher.stream.listen(
      (snapshot) => _applySnapshot(id, snapshot),
    );
  }

  Future<void> _startSessionControllers(String id, String projectPath) async {
    final ptyController = _ptyControllers[id];
    final watcher = _watchers[id];
    if (ptyController == null || watcher == null) return;

    if (startPtyOnCreate) {
      ptyController.start();
    }
    await _startCommandWatcher(id, projectPath);
    if (_disposed || _watchers[id] != watcher) return;
    final initialSnapshot = await watcher.start();
    _applySnapshot(id, initialSnapshot);
  }

  void _updateSession(
    String sessionId,
    ProjectSession Function(ProjectSession current) transform,
  ) {
    if (_disposed) return;
    final index = state.sessions.indexWhere((s) => s.id == sessionId);
    if (index < 0) return;

    final current = state.sessions[index];
    final updated = transform(current);
    if (identical(current, updated)) return;

    final nextList = [...state.sessions];
    nextList[index] = updated;
    state = state.copyWith(sessions: nextList);
  }

  ProjectSession? _findSession(String id) {
    for (final session in state.sessions) {
      if (session.id == id) return session;
    }
    return null;
  }

  void _disposeSessionResources(String id) {
    _stateSyncTimers.remove(id)?.cancel();
    unawaited(_commandWatchers.remove(id)?.dispose());
    _watcherSubs.remove(id)?.cancel();
    _watchers.remove(id)?.dispose();
    _ptyControllers.remove(id)?.dispose();
  }

  void _disposeAll() {
    _disposed = true;
    _persistenceSaveTimer?.cancel();
    _persistenceSaveTimer = null;
    for (final timer in _stateSyncTimers.values) {
      timer.cancel();
    }
    _stateSyncTimers.clear();
    for (final watcher in _commandWatchers.values) {
      unawaited(watcher.dispose());
    }
    _commandWatchers.clear();
    for (final sub in _watcherSubs.values) {
      sub.cancel();
    }
    _watcherSubs.clear();
    for (final watcher in _watchers.values) {
      watcher.dispose();
    }
    _watchers.clear();
    for (final pty in _ptyControllers.values) {
      pty.dispose();
    }
    _ptyControllers.clear();
  }
}
