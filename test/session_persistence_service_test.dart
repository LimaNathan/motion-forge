import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motion_forge/models/harness_info.dart';
import 'package:motion_forge/models/project_session.dart';
import 'package:motion_forge/models/voice_preferences.dart';
import 'package:motion_forge/providers/sessions_provider.dart';
import 'package:motion_forge/services/harness_detector_service.dart';
import 'package:motion_forge/services/session_persistence_service.dart';
import 'package:path/path.dart' as p;

class _FakeHarnessDetectorService extends HarnessDetectorService {
  _FakeHarnessDetectorService(this._harnesses);

  final List<HarnessInfo> _harnesses;

  @override
  Future<List<HarnessInfo>> detectHarnesses() async => _harnesses;
}

void main() {
  group('SessionPersistenceService', () {
    late Directory tempDir;
    late String sessionsFilePath;
    late SessionPersistenceService service;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('mf_persistence_test_');
      sessionsFilePath = p.join(tempDir.path, 'nested', 'sessions.json');
      service = SessionPersistenceService(filePathOverride: sessionsFilePath);
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('load returns null when file does not exist', () async {
      final loaded = await service.load();
      expect(loaded, isNull);
    });

    test('save and load round-trip full PersistedWorkspace faithfully', () async {
      const voiceA = VoicePreferences(
        locale: 'en-US',
        voice: 'en-US-AriaNeural',
        rate: '+8%',
        pitch: '-2Hz',
        volume: '+5%',
        phonetic: false,
        normalize: true,
        master: true,
      );

      final sessionA = PersistedSessionRecord(
        id: 'session_1',
        name: 'Campanha A',
        projectPath: p.join(tempDir.path, 'proj_a'),
        harnessKind: HarnessKind.claude,
        activeTab: StudioTab.canvas,
        favoriteMediaIds: const ['media_1', 'media_2'],
        voicePreferences: voiceA,
        commandHistory: const ['echo one', 'render.ps1'],
        lastOpenedAt: DateTime.utc(2026, 11, 26, 10, 30, 0),
      );

      final sessionB = PersistedSessionRecord(
        id: 'session_2',
        name: 'Campanha B',
        projectPath: p.join(tempDir.path, 'proj_b'),
        harnessKind: HarnessKind.codex,
        activeTab: StudioTab.briefing,
        favoriteMediaIds: const [],
        voicePreferences: const VoicePreferences(),
        commandHistory: const ['status'],
        lastOpenedAt: DateTime.utc(2026, 11, 26, 11, 0, 0),
      );

      final workspace = PersistedWorkspace(
        sessions: [sessionA, sessionB],
        activeSessionId: 'session_2',
        showingNewTab: false,
        recentProjects: [sessionB, sessionA],
      );

      await service.save(workspace);

      final file = File(sessionsFilePath);
      expect(await file.exists(), isTrue);
      expect(await File('$sessionsFilePath.tmp').exists(), isFalse);

      final raw = await file.readAsString();
      expect(raw, contains('\n  "activeSessionId": "session_2"'));

      final loaded = await service.load();
      expect(loaded, isNotNull);
      expect(loaded, equals(workspace));
      expect(loaded!.sessions.length, 2);
      expect(loaded.sessions.first.voicePreferences, equals(voiceA));
      expect(loaded.sessions.first.favoriteMediaIds, ['media_1', 'media_2']);
      expect(loaded.recentProjects.length, 2);
      expect(loaded.activeSessionId, 'session_2');
      expect(loaded.showingNewTab, isFalse);
    });

    test('enforces max 50 commands in commandHistory keeping the latest 50', () async {
      final commands = List<String>.generate(75, (i) => 'cmd_$i');
      final record = PersistedSessionRecord(
        id: 's_hist',
        name: 'History Test',
        projectPath: p.join(tempDir.path, 'proj_hist'),
        harnessKind: HarnessKind.agy,
        commandHistory: commands,
        lastOpenedAt: DateTime.utc(2026, 11, 26, 12, 0),
      );

      await service.save(
        PersistedWorkspace(
          sessions: [record],
          activeSessionId: 's_hist',
          showingNewTab: false,
          recentProjects: [record],
        ),
      );

      final loaded = await service.load();
      expect(loaded, isNotNull);
      final loadedHistory = loaded!.sessions.single.commandHistory;
      expect(loadedHistory.length, 50);
      expect(loadedHistory.first, 'cmd_25');
      expect(loadedHistory.last, 'cmd_74');
    });

    test('deduplicates recentProjects by normalized path and caps at 8', () async {
      final duplicateVariant = PersistedSessionRecord(
        id: 'dup',
        name: 'Proj 0 Duplicate',
        projectPath: '${p.join(tempDir.path, 'proj_0')}${Platform.pathSeparator}.',
        harnessKind: HarnessKind.gemini,
        lastOpenedAt: DateTime.utc(2026, 11, 26, 9, 0),
      );

      final records = <PersistedSessionRecord>[
        for (var i = 0; i < 10; i++)
          PersistedSessionRecord(
            id: 'r_$i',
            name: 'Proj $i',
            projectPath: p.join(tempDir.path, 'proj_$i'),
            harnessKind: HarnessKind.claude,
            lastOpenedAt: DateTime.utc(2026, 11, 26, 10, i),
          ),
      ];

      await service.save(
        PersistedWorkspace(
          recentProjects: [records.first, duplicateVariant, ...records.skip(1)],
        ),
      );

      final loaded = await service.load();
      expect(loaded, isNotNull);
      expect(loaded!.recentProjects.length, 8);
      expect(loaded.recentProjects.first.id, 'r_0');
      expect(loaded.recentProjects.any((r) => r.id == 'dup'), isFalse);
      expect(loaded.recentProjects.last.id, 'r_7');
    });

    test('load handles corrupted or non-object JSON gracefully without throwing', () async {
      final file = File(sessionsFilePath);
      await file.parent.create(recursive: true);

      for (final invalidPayload in [
        '',
        '   ',
        '{broken json',
        '[1, 2, 3]',
        '"just a string"',
      ]) {
        await file.writeAsString(invalidPayload, flush: true);
        final loaded = await service.load();
        expect(loaded, isNull, reason: 'Expected null for: $invalidPayload');
      }
    });

    test('defaultFilePath resolves under APPDATA/MotionForge/sessions.json', () {
      final path = SessionPersistenceService.defaultFilePath();
      expect(path, endsWith(p.join('MotionForge', 'sessions.json')));
    });

    test('PersistedSessionRecord.fromSession copies and clamps session data', () {
      final history = List<String>.generate(60, (i) => 'item_$i');
      final session = ProjectSession(
        id: 'live_1',
        name: 'Live Project',
        projectPath: '${tempDir.path}${Platform.pathSeparator}.',
        harness: const HarnessInfo(
          id: 'claude',
          name: 'Claude Code',
          subtitle: 'Anthropic CLI',
          command: 'claude',
          version: '1.0.0',
          isInstalled: true,
          kind: HarnessKind.claude,
          accentColor: Colors.orange,
        ),
        activeTab: StudioTab.canvas,
        favoriteMediaIds: const {'fav_1'},
        commandHistory: history,
        voicePreferences: const VoicePreferences(master: true),
      );

      final record = PersistedSessionRecord.fromSession(
        session,
        lastOpenedAt: DateTime.utc(2026, 11, 26, 12, 0),
      );
      expect(record.id, 'live_1');
      expect(record.projectPath, p.normalize(tempDir.path));
      expect(record.harnessKind, HarnessKind.claude);
      expect(record.activeTab, StudioTab.canvas);
      expect(record.favoriteMediaIds, ['fav_1']);
      expect(record.voicePreferences.master, isTrue);
      expect(record.commandHistory.length, 50);
      expect(record.commandHistory.first, 'item_10');
      expect(record.commandHistory.last, 'item_59');
    });

    test('migrates legacy webview and adjustments activeTab to StudioTab.canvas on load', () async {
      final legacyWebview = PersistedSessionRecord.fromJson({
        'id': 'legacy_1',
        'name': 'Legacy',
        'projectPath': tempDir.path,
        'harnessKind': 'claude',
        'activeTab': 'webview',
        'lastOpenedAt': '2026-11-26T12:00:00Z',
      });
      expect(legacyWebview, isNotNull);
      expect(legacyWebview!.activeTab, StudioTab.canvas);

      final legacyAdjustments = PersistedSessionRecord.fromJson({
        'id': 'legacy_2',
        'name': 'Legacy Adjustments',
        'projectPath': tempDir.path,
        'harnessKind': 'claude',
        'activeTab': 'adjustments',
        'lastOpenedAt': '2026-11-26T12:00:00Z',
      });
      expect(legacyAdjustments, isNotNull);
      expect(legacyAdjustments!.activeTab, StudioTab.canvas);
    });
  });

  group('SessionsNotifier persistence integration', () {
    late Directory tempRoot;
    late Directory projOne;
    late Directory projTwo;
    late String persistencePath;

    const claudeHarness = HarnessInfo(
      id: 'claude',
      name: 'Claude Code',
      subtitle: 'Anthropic CLI',
      command: 'claude',
      version: '1.0.0',
      isInstalled: true,
      kind: HarnessKind.claude,
      accentColor: Colors.orange,
    );

    const powershellHarness = HarnessInfo(
      id: 'powershell',
      name: 'PowerShell',
      subtitle: 'Windows PowerShell',
      command: 'powershell.exe',
      version: '7.4.0',
      isInstalled: true,
      kind: HarnessKind.powershell,
      accentColor: Colors.cyan,
    );

    setUp(() async {
      tempRoot = await Directory.systemTemp.createTemp('mf_notifier_persist_');
      projOne = await Directory(p.join(tempRoot.path, 'proj_one')).create();
      projTwo = await Directory(p.join(tempRoot.path, 'proj_two')).create();
      persistencePath = p.join(tempRoot.path, 'sessions.json');
    });

    tearDown(() async {
      if (await tempRoot.exists()) {
        await tempRoot.delete(recursive: true);
      }
    });

    test('saves debounced workspace on mutations and restores across restarts', () async {
      final service = SessionPersistenceService(filePathOverride: persistencePath);

      final container1 = ProviderContainer(
        overrides: [
          sessionPersistenceServiceProvider.overrideWithValue(service),
          harnessDetectorServiceProvider.overrideWithValue(
            _FakeHarnessDetectorService(const [claudeHarness, powershellHarness]),
          ),
        ],
      );
      final notifier1 = container1.read(sessionsProvider.notifier);
      notifier1.startPtyOnCreate = false;

      final s1 = await notifier1.createSession(
        name: 'Projeto Um',
        projectPath: projOne.path,
        harness: claudeHarness,
      );
      final s2 = await notifier1.createSession(
        name: 'Projeto Dois',
        projectPath: projTwo.path,
        harness: powershellHarness,
      );

      notifier1.selectSession(s1.id);
      notifier1.setStudioTab(s1.id, StudioTab.briefing);
      notifier1.toggleFavoriteMedia(s1.id, 'video_1');
      notifier1.updateVoicePreferences(
        s1.id,
        const VoicePreferences(voice: 'pt-BR-FranciscaNeural', master: true),
      );
      notifier1.addCommandHistory(s1.id, 'echo hello');
      notifier1.addCommandHistory(s1.id, 'echo hello'); // consecutive dup ignored
      notifier1.addCommandHistory(s1.id, 'render.ps1');

      // Wait for 400ms debounced save.
      await Future<void>.delayed(const Duration(milliseconds: 550));
      container1.dispose();

      // Verify persisted file exists and reload in a fresh ProviderContainer
      // where Claude is not installed (should fallback to PowerShell).
      final container2 = ProviderContainer(
        overrides: [
          sessionPersistenceServiceProvider.overrideWithValue(
            SessionPersistenceService(filePathOverride: persistencePath),
          ),
          harnessDetectorServiceProvider.overrideWithValue(
            _FakeHarnessDetectorService(const [powershellHarness]),
          ),
        ],
      );
      addTearDown(container2.dispose);

      final notifier2 = container2.read(sessionsProvider.notifier);
      notifier2.startPtyOnCreate = false;

      await notifier2.restoreSavedSessions();
      // Calling a second time is a no-op.
      await notifier2.restoreSavedSessions();

      final restoredState = container2.read(sessionsProvider);
      expect(restoredState.hasRestored, isTrue);
      expect(restoredState.sessions.length, 2);
      expect(restoredState.showingNewTab, isFalse);
      expect(restoredState.activeSessionId, s1.id);
      expect(restoredState.recentProjects.length, 2);
      expect(restoredState.recentProjects.first.name, 'Projeto Dois');

      final restored1 =
          restoredState.sessions.firstWhere((s) => s.id == s1.id);
      expect(restored1.name, 'Projeto Um');
      expect(restored1.harness.kind, HarnessKind.powershell);
      expect(restored1.activeTab, StudioTab.briefing);
      expect(restored1.favoriteMediaIds, {'video_1'});
      expect(restored1.voicePreferences.voice, 'pt-BR-FranciscaNeural');
      expect(restored1.voicePreferences.master, isTrue);
      expect(restored1.commandHistory, ['echo hello', 'render.ps1']);
      expect(restoredState.sessions.any((s) => s.id == s2.id), isTrue);

      // Closing all sessions preserves recentProjects.
      notifier2.closeSession(s1.id);
      notifier2.closeSession(s2.id);
      final afterClose = container2.read(sessionsProvider);
      expect(afterClose.sessions, isEmpty);
      expect(afterClose.showingNewTab, isTrue);
      expect(afterClose.recentProjects.length, 2);
    });

    test('restoreSavedSessions filters out deleted directories', () async {
      final deletedDirPath = p.join(tempRoot.path, 'deleted_dir');
      final service = SessionPersistenceService(filePathOverride: persistencePath);
      await service.save(
        PersistedWorkspace(
          sessions: [
            PersistedSessionRecord(
              id: 'gone',
              name: 'Gone',
              projectPath: deletedDirPath,
              harnessKind: HarnessKind.claude,
              lastOpenedAt: DateTime.utc(2026, 11, 26, 10, 0),
            ),
            PersistedSessionRecord(
              id: 'alive',
              name: 'Alive',
              projectPath: projOne.path,
              harnessKind: HarnessKind.claude,
              lastOpenedAt: DateTime.utc(2026, 11, 26, 10, 5),
            ),
          ],
          activeSessionId: 'gone',
          showingNewTab: false,
          recentProjects: [
            PersistedSessionRecord(
              id: 'gone',
              name: 'Gone',
              projectPath: deletedDirPath,
              harnessKind: HarnessKind.claude,
              lastOpenedAt: DateTime.utc(2026, 11, 26, 10, 0),
            ),
            PersistedSessionRecord(
              id: 'alive',
              name: 'Alive',
              projectPath: projOne.path,
              harnessKind: HarnessKind.claude,
              lastOpenedAt: DateTime.utc(2026, 11, 26, 10, 5),
            ),
          ],
        ),
      );

      final container = ProviderContainer(
        overrides: [
          sessionPersistenceServiceProvider.overrideWithValue(service),
          harnessDetectorServiceProvider.overrideWithValue(
            _FakeHarnessDetectorService(const [claudeHarness, powershellHarness]),
          ),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(sessionsProvider.notifier);
      notifier.startPtyOnCreate = false;
      await notifier.restoreSavedSessions();

      final state = container.read(sessionsProvider);
      expect(state.hasRestored, isTrue);
      expect(state.sessions.length, 1);
      expect(state.sessions.single.id, 'alive');
      expect(state.activeSessionId, 'alive');
      expect(state.recentProjects.length, 1);
      expect(state.recentProjects.single.id, 'alive');
    });
  });
}
