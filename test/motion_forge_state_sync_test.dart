import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motion_forge/models/harness_info.dart';
import 'package:motion_forge/models/media_item.dart';
import 'package:motion_forge/models/project_session.dart';
import 'package:motion_forge/models/voice_preferences.dart';
import 'package:motion_forge/providers/sessions_provider.dart';
import 'package:motion_forge/services/motion_forge_state_sync_service.dart';
import 'package:path/path.dart' as p;

Future<void> _waitUntil(
  Future<bool> Function() condition, {
  Duration timeout = const Duration(seconds: 3),
  Duration pollInterval = const Duration(milliseconds: 25),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    if (await condition()) return;
    await Future<void>.delayed(pollInterval);
  }
  expect(await condition(), isTrue);
}

void main() {
  HarnessInfo makeHarness() {
    return const HarnessInfo(
      id: 'claude',
      name: 'Claude',
      subtitle: 'Claude Code',
      command: 'claude',
      version: '1.0.0',
      isInstalled: true,
      kind: HarnessKind.claude,
      accentColor: Colors.orange,
    );
  }

  group('VoicePreferences', () {
    test('provides expected defaults and supports toJson/fromJson/copyWith/equality', () {
      const defaults = VoicePreferences();
      expect(defaults.locale, 'pt-BR');
      expect(defaults.voice, 'pt-BR-AntonioNeural');
      expect(defaults.rate, '+14%');
      expect(defaults.pitch, '+0Hz');
      expect(defaults.volume, '+0%');
      expect(defaults.phonetic, isTrue);
      expect(defaults.normalize, isTrue);
      expect(defaults.master, isFalse);

      final updated = defaults.copyWith(
        voice: 'pt-BR-FranciscaNeural',
        rate: '+5%',
        master: true,
      );
      expect(updated, isNot(equals(defaults)));

      final decoded = VoicePreferences.fromJson(updated.toJson());
      expect(decoded, equals(updated));
      expect(decoded.hashCode, equals(updated.hashCode));

      final partial = VoicePreferences.fromJson(const {
        'voice': 'en-US-AriaNeural',
        'phonetic': 123,
      });
      expect(partial.voice, 'en-US-AriaNeural');
      expect(partial.locale, defaults.locale);
      expect(partial.phonetic, isTrue);
    });
  });

  group('MotionForgeStateSyncService', () {
    late Directory tempDir;
    late MotionForgeStateSyncService service;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('motion_forge_sync_');
      service = MotionForgeStateSyncService();
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('writeState exports state.json with selectedMedia, favoriteMedia, deliveries, and voicePreferences', () async {
      final videoPath = p.join(tempDir.path, 'vertical-9x16', 'out', 'reel.mp4');
      final audioPath = p.join(tempDir.path, 'assets', 'audio', 'vo.mp3');

      final videoItem = MediaItem(
        id: p.normalize(videoPath),
        path: videoPath,
        name: 'reel.mp4',
        label: 'vertical-9x16/out/reel.mp4',
        kind: MediaKind.video,
        modifiedAt: DateTime.utc(2026, 1, 1, 12, 0),
        sizeBytes: 2048,
        deliveryGroup: 'Vertical 9x16',
        aspectRatioLabel: '9:16',
      );

      final audioItem = MediaItem(
        id: p.normalize(audioPath),
        path: audioPath,
        name: 'vo.mp3',
        label: 'assets/audio/vo.mp3',
        kind: MediaKind.audio,
        modifiedAt: DateTime.utc(2026, 1, 1, 11, 0),
        sizeBytes: 512,
        deliveryGroup: 'Principal',
      );

      const prefs = VoicePreferences(
        locale: 'en-US',
        voice: 'en-US-JennyNeural',
        rate: '+8%',
        pitch: '-2Hz',
        volume: '+4%',
        phonetic: false,
        normalize: true,
        master: true,
      );

      final session = ProjectSession(
        id: 's1',
        name: 'Campanha Teste',
        projectPath: tempDir.path,
        harness: makeHarness(),
        activeTab: StudioTab.briefing,
        mediaItems: [videoItem, audioItem],
        selectedMediaId: videoItem.id,
        favoriteMediaIds: {audioItem.id},
        voicePreferences: prefs,
      );

      final stateFile = await service.writeState(session);
      expect(
        stateFile.path,
        p.join(tempDir.path, '.motion-forge', 'state.json'),
      );
      expect(await stateFile.exists(), isTrue);

      final raw = await stateFile.readAsString();
      expect(raw, contains('\n  "projectName": "Campanha Teste"'));

      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      expect(DateTime.tryParse(decoded['updatedAt'] as String), isNotNull);
      expect(decoded['projectName'], 'Campanha Teste');
      expect(decoded['projectPath'], tempDir.path);
      expect(decoded['activeStudioTab'], 'briefing');
      expect(decoded['deliveries'], ['Principal', 'Vertical 9x16']);

      expect(decoded['selectedMedia'], {
        'path': p.normalize(videoPath),
        'name': 'reel.mp4',
        'kind': 'video',
        'deliveryGroup': 'Vertical 9x16',
        'aspectRatio': '9:16',
      });

      expect(decoded['favoriteMedia'], [
        {
          'path': p.normalize(audioPath),
          'name': 'vo.mp3',
          'kind': 'audio',
          'deliveryGroup': 'Principal',
          'aspectRatio': null,
        },
      ]);

      expect(decoded['voicePreferences'], prefs.toJson());
    });

    test('parseCommandLine parses all 4 actions and safely ignores invalid lines', () {
      final focus = MotionForgeStateSyncService.parseCommandLine(
        '{"action":"focus_tab","tab":"briefing"}',
      );
      expect(focus, isA<FocusTabCommand>());
      expect((focus as FocusTabCommand).tab, StudioTab.briefing);

      final focusCanvas = MotionForgeStateSyncService.parseCommandLine(
        '{"action":"focus_tab","tab":"canvas"}',
      );
      expect(focusCanvas, isA<FocusTabCommand>());
      expect((focusCanvas as FocusTabCommand).tab, StudioTab.canvas);

      final focusLegacyWebview = MotionForgeStateSyncService.parseCommandLine(
        '{"action":"focus_tab","tab":"webview"}',
      );
      expect(focusLegacyWebview, isA<FocusTabCommand>());
      expect((focusLegacyWebview as FocusTabCommand).tab, StudioTab.canvas);

      final focusLegacyAdjustments =
          MotionForgeStateSyncService.parseCommandLine(
        '{"action":"focus_tab","tab":"adjustments"}',
      );
      expect(focusLegacyAdjustments, isA<FocusTabCommand>());
      expect((focusLegacyAdjustments as FocusTabCommand).tab, StudioTab.canvas);

      final select = MotionForgeStateSyncService.parseCommandLine(
        '{"action":"select_media","path":"out/final.mp4"}',
      );
      expect(select, isA<SelectMediaCommand>());
      expect((select as SelectMediaCommand).path, 'out/final.mp4');

      final openTab = MotionForgeStateSyncService.parseCommandLine(
        r'{"action":"open_tab","path":"C:\\Projetos\\outro","name":"Outro"}',
      );
      expect(openTab, isA<OpenTabCommand>());
      expect((openTab as OpenTabCommand).path, r'C:\Projetos\outro');
      expect(openTab.name, 'Outro');

      final updateVoice = MotionForgeStateSyncService.parseCommandLine(
        '{"action":"update_voice","locale":"es-ES","voice":"es-ES-AlvaroNeural","rate":"-5%","pitch":"+3Hz","volume":"+10%","phonetic":false,"normalize":false,"master":true}',
      );
      expect(updateVoice, isA<UpdateVoiceCommand>());
      final applied = (updateVoice as UpdateVoiceCommand).applyTo(
        const VoicePreferences(),
      );
      expect(applied.locale, 'es-ES');
      expect(applied.voice, 'es-ES-AlvaroNeural');
      expect(applied.rate, '-5%');
      expect(applied.pitch, '+3Hz');
      expect(applied.volume, '+10%');
      expect(applied.phonetic, isFalse);
      expect(applied.normalize, isFalse);
      expect(applied.master, isTrue);

      for (final invalid in [
        '',
        '   ',
        '{broken json',
        '[]',
        '"just a string"',
        '{"action":"unknown"}',
        '{"action":"focus_tab","tab":"nope"}',
        '{"action":"select_media","path":""}',
        '{"action":"open_tab"}',
      ]) {
        expect(
          MotionForgeStateSyncService.parseCommandLine(invalid),
          isNull,
          reason: 'Expected null for: $invalid',
        );
      }
    });

    test('watchCommands streams appended commands and ignores malformed JSON lines', () async {
      final received = <MotionForgeCommand>[];
      final watcher = await service.watchCommands(
        projectPath: tempDir.path,
        debounce: const Duration(milliseconds: 30),
        onCommand: received.add,
      );
      addTearDown(watcher.dispose);

      final commandsFile = File(
        p.join(tempDir.path, '.motion-forge', 'commands.jsonl'),
      );

      await commandsFile.writeAsString(
        '{"action":"focus_tab","tab":"adjustments"}\n'
        '{not valid json\n'
        '\n'
        '{"action":"select_media","path":"out/video.mp4"}\n',
        flush: true,
      );

      await Future<void>.delayed(const Duration(milliseconds: 220));
      await watcher.processPending();

      expect(received.length, 2);
      expect((received[0] as FocusTabCommand).tab, StudioTab.canvas);
      expect((received[1] as SelectMediaCommand).path, 'out/video.mp4');

      await commandsFile.writeAsString(
        '{"action":"open_tab","path":"C:/temp/other","name":"Other"}\n'
        '{"action":"update_voice","voice":"pt-BR-FranciscaNeural","master":true}\n',
        mode: FileMode.append,
        flush: true,
      );

      await Future<void>.delayed(const Duration(milliseconds: 220));
      await watcher.processPending();

      expect(received.length, 4);
      expect((received[2] as OpenTabCommand).path, 'C:/temp/other');
      expect((received[2] as OpenTabCommand).name, 'Other');
      expect((received[3] as UpdateVoiceCommand).voice, 'pt-BR-FranciscaNeural');
      expect((received[3] as UpdateVoiceCommand).master, isTrue);
    });
  });

  group('SessionsNotifier state & commands integration', () {
    late Directory projectDir;
    late Directory secondProjectDir;

    setUp(() async {
      projectDir = await Directory.systemTemp.createTemp('mf_session_main_');
      secondProjectDir =
          await Directory.systemTemp.createTemp('mf_session_second_');
    });

    tearDown(() async {
      await Future<void>.delayed(const Duration(milliseconds: 40));
      for (final dir in [projectDir, secondProjectDir]) {
        if (await dir.exists()) {
          try {
            await dir.delete(recursive: true);
          } catch (_) {}
        }
      }
    });

    test('executes all 4 commands from commands.jsonl and exports debounced state.json', () async {
      final video1 = File(p.join(projectDir.path, 'out', 'v1.mp4'));
      final video2 = File(p.join(projectDir.path, 'out', 'v2.mp4'));
      await video1.parent.create(recursive: true);
      await video1.writeAsString('v1');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await video2.writeAsString('v2');

      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(sessionsProvider.notifier);
      notifier.startPtyOnCreate = false;

      final harness = makeHarness();
      final session = await notifier.createSession(
        name: 'Projeto Principal',
        projectPath: projectDir.path,
        harness: harness,
      );

      // Wait for initial debounced state.json export.
      final stateFile = File(
        p.join(projectDir.path, '.motion-forge', 'state.json'),
      );
      await _waitUntil(() => stateFile.exists());
      expect(await stateFile.exists(), isTrue);

      final commandsFile = File(
        p.join(projectDir.path, '.motion-forge', 'commands.jsonl'),
      );
      final secondPathJson = secondProjectDir.path.replaceAll('\\', '/');
      await commandsFile.writeAsString(
        '{"action":"focus_tab","tab":"results"}\n'
        '{invalid-json\n'
        '{"action":"select_media","path":"out/v1.mp4"}\n'
        '{"action":"update_voice","locale":"en-US","voice":"en-US-AriaNeural","rate":"+10%","pitch":"-1Hz","volume":"+5%","phonetic":false,"normalize":false,"master":true}\n'
        '{"action":"open_tab","path":"$secondPathJson","name":"Segundo Projeto"}\n',
        flush: true,
      );

      // Wait for directory watcher + debounce + async open_tab session creation + debounced state.json export.
      await _waitUntil(() async {
        final state = container.read(sessionsProvider);
        if (state.sessions.length < 2) return false;
        if (!await stateFile.exists()) return false;
        try {
          final decoded =
              jsonDecode(await stateFile.readAsString()) as Map<String, dynamic>;
          final selected = decoded['selectedMedia'] as Map<String, dynamic>?;
          final voice = decoded['voicePreferences'] as Map<String, dynamic>?;
          return decoded['activeStudioTab'] == 'results' &&
              selected?['name'] == 'v1.mp4' &&
              voice?['voice'] == 'en-US-AriaNeural';
        } catch (_) {
          return false;
        }
      });

      final state = container.read(sessionsProvider);
      expect(state.sessions.length, 2);

      final primary = state.sessions.firstWhere((s) => s.id == session.id);
      expect(primary.activeTab, StudioTab.results);
      expect(primary.selectedMedia?.name, 'v1.mp4');
      expect(primary.voicePreferences, const VoicePreferences(
        locale: 'en-US',
        voice: 'en-US-AriaNeural',
        rate: '+10%',
        pitch: '-1Hz',
        volume: '+5%',
        phonetic: false,
        normalize: false,
        master: true,
      ));

      final opened = state.sessions.last;
      expect(opened.name, 'Segundo Projeto');
      expect(p.normalize(opened.projectPath), p.normalize(secondProjectDir.path));
      expect(opened.harness.kind, harness.kind);

      final exported =
          jsonDecode(await stateFile.readAsString()) as Map<String, dynamic>;
      expect(exported['activeStudioTab'], 'results');
      expect((exported['selectedMedia'] as Map<String, dynamic>)['name'], 'v1.mp4');
      expect(
        (exported['voicePreferences'] as Map<String, dynamic>)['voice'],
        'en-US-AriaNeural',
      );
    });
  });
}
