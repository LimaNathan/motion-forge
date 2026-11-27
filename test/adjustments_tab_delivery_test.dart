import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:motion_forge/engine/forge_engine.dart';
import 'package:motion_forge/models/delivery_context.dart';
import 'package:motion_forge/models/harness_info.dart';
import 'package:motion_forge/models/media_item.dart';
import 'package:motion_forge/models/project_session.dart';
import 'package:motion_forge/providers/sessions_provider.dart';
import 'package:motion_forge/services/harness_detector_service.dart';
import 'package:motion_forge/services/skill_config_parser.dart';
import 'package:motion_forge/services/tts_service.dart';
import 'package:motion_forge/theme/motion_forge_theme.dart';
import 'package:motion_forge/widgets/studio/adjustments/voice_adjustments_section.dart';
import 'package:motion_forge/widgets/studio/canvas_stage_tab.dart';
import 'package:path/path.dart' as p;

class _FakeSessionsNotifier extends SessionsNotifier {
  _FakeSessionsNotifier(this._initial);

  final SessionsState _initial;
  String? lastSelectedMediaId;
  StudioTab? lastStudioTab;
  int refreshCalls = 0;

  @override
  SessionsState build() => _initial;

  @override
  void selectMedia(String sessionId, String mediaId) {
    lastSelectedMediaId = mediaId;
  }

  @override
  void setStudioTab(String sessionId, StudioTab tab) {
    lastStudioTab = tab;
  }

  @override
  Future<void> refreshProject(String sessionId) async {
    refreshCalls++;
  }
}

class _FakeEnvNotifier extends EnvironmentStatusNotifier {
  @override
  Future<EnvironmentStatus> build() async => const EnvironmentStatus(
    hasFfmpeg: true,
    hasPython: true,
    hasEdgeTts: true,
    skillScriptsPath: null,
  );
}

class _FakeTtsService extends TtsService {
  @override
  Future<List<VoiceOption>> listVoices() async => TtsService.fallbackVoices;
}

void main() {
  late Directory tempDir;

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('mf_inspector_delivery_');
  });

  tearDown(() {
    if (tempDir.existsSync()) {
      try {
        tempDir.deleteSync(recursive: true);
      } catch (_) {}
    }
  });

  const harness = HarnessInfo(
    id: 'ps',
    name: 'PowerShell',
    subtitle: 'PS',
    command: 'powershell.exe',
    version: null,
    isInstalled: true,
    kind: HarnessKind.powershell,
    accentColor: MotionForgeColors.accent,
  );

  File writeProjectFileSync(String relPath, String content) {
    final file = File(p.join(tempDir.path, relPath));
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(content);
    return file;
  }

  Future<void> flushRealIo(
    WidgetTester tester, {
    bool Function()? until,
    int steps = 40,
    int stepMs = 20,
  }) async {
    for (var i = 0; i < steps; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(Duration(milliseconds: stepMs)),
      );
      await tester.pump(const Duration(milliseconds: 25));
      if (until != null && until()) {
        return;
      }
    }
  }

  testWidgets(
    'CanvasStageTab live inspector binds Scene, Visual, Sound, and Voice sections to activeDelivery and follows selectedMediaId changes',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 950));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final vo16 = writeProjectFileSync('16x9/assets/audio/vo.mp3', 'mp3');
      final ts16 = writeProjectFileSync(
        '16x9/assets/audio/vo_timestamps.json',
        jsonEncode({
          'voice': 'pt-BR-FranciscaNeural',
          'rate': '+20%',
          'pitch': '+2Hz',
          'volume': '+0%',
          'phonetic_enabled': true,
          'mastered_lufs': -14.0,
          'original_text': 'Roteiro horizontal 16x9',
          'duration': 28.4,
          'word_count': 4,
        }),
      );
      final scene16 = writeProjectFileSync(
        '16x9/motion-forge.scene.json',
        ForgeSceneDocument.forTemplate('benchmark')
            .copyWith(format: 'horizontal')
            .toJsonString(),
      );
      final theme16 = writeProjectFileSync(
        '16x9/motion-forge.theme.json',
        SkillConfigParser.serializeThemeJson(
          const ForgeThemeConfig(
            palette: 'fosforo',
            template: 'benchmark',
            format: 'horizontal',
            headingFont: 'Sora',
            monoFont: 'JetBrains Mono',
          ),
        ),
      );
      final sound16 = writeProjectFileSync(
        '16x9/motion-forge.sound.json',
        SkillConfigParser.serializeSoundJson(
          const ForgeSoundConfig(
            masterVolume: 0.75,
            musicTrack: 'assets/audio/synth16.mp3',
          ),
        ),
      );
      final render16 = writeProjectFileSync('16x9/out/video16.mp4', 'mp4');

      final script9 = writeProjectFileSync(
        '9x16/assets/audio/roteiro.txt',
        'Roteiro vertical fallback',
      );
      final scene9 = writeProjectFileSync(
        '9x16/motion-forge.scene.json',
        ForgeSceneDocument.forTemplate('deploy').toJsonString(),
      );
      final theme9 = writeProjectFileSync(
        '9x16/motion-forge.theme.json',
        SkillConfigParser.serializeThemeJson(
          const ForgeThemeConfig(
            palette: 'ciano',
            template: 'deploy',
            format: 'vertical',
            headingFont: 'Space Grotesk',
            monoFont: 'Fira Code',
          ),
        ),
      );
      final sound9 = writeProjectFileSync(
        '9x16/motion-forge.sound.json',
        SkillConfigParser.serializeSoundJson(
          const ForgeSoundConfig(
            masterVolume: 0.9,
            musicTrack: 'assets/audio/pulse9.mp3',
            sfxEnabled: false,
          ),
        ),
      );
      final render9 = writeProjectFileSync('9x16/out/reels9.mp4', 'mp4');

      final d16 = DeliveryContext(
        id: '16x9',
        label: 'Motion Forge 16x9',
        directoryPath: p.join(tempDir.path, '16x9'),
        aspectRatioLabel: '16:9',
        sceneConfigPath: scene16.path,
        themeConfigPath: theme16.path,
        soundConfigPath: sound16.path,
        voiceAudioPath: vo16.path,
        voiceTimestampsPath: ts16.path,
      );
      final d9 = DeliveryContext(
        id: '9x16',
        label: 'Vertical 9x16',
        directoryPath: p.join(tempDir.path, '9x16'),
        aspectRatioLabel: '9:16',
        sceneConfigPath: scene9.path,
        themeConfigPath: theme9.path,
        soundConfigPath: sound9.path,
        voiceScriptPath: script9.path,
      );

      final mVideo16 = MediaItem(
        id: render16.path,
        path: render16.path,
        name: 'video16.mp4',
        label: 'video16.mp4',
        kind: MediaKind.video,
        modifiedAt: DateTime(2026),
        sizeBytes: 100,
        deliveryGroup: 'Motion Forge 16x9',
        deliveryPath: d16.directoryPath,
        aspectRatioLabel: '16:9',
      );
      final mVo16 = MediaItem(
        id: vo16.path,
        path: vo16.path,
        name: 'vo.mp3',
        label: 'vo.mp3',
        kind: MediaKind.audio,
        modifiedAt: DateTime(2026),
        sizeBytes: 50,
        deliveryGroup: 'Motion Forge 16x9',
        deliveryPath: d16.directoryPath,
      );
      final mVideo9 = MediaItem(
        id: render9.path,
        path: render9.path,
        name: 'reels9.mp4',
        label: 'reels9.mp4',
        kind: MediaKind.video,
        modifiedAt: DateTime(2026),
        sizeBytes: 100,
        deliveryGroup: 'Vertical 9x16',
        deliveryPath: d9.directoryPath,
        aspectRatioLabel: '9:16',
      );

      final session1 = ProjectSession(
        id: 's1',
        name: 'Projeto Teste',
        projectPath: tempDir.path,
        harness: harness,
        activeTab: StudioTab.canvas,
        deliveries: [d16, d9],
        mediaItems: [mVideo16, mVo16, mVideo9],
        selectedMediaId: mVideo16.id,
      );

      final fakeNotifier = _FakeSessionsNotifier(
        SessionsState(
          sessions: [session1],
          activeSessionId: 's1',
          showingNewTab: false,
        ),
      );

      Widget buildApp(ProjectSession session) {
        return ProviderScope(
          overrides: [
            sessionsProvider.overrideWith(() => fakeNotifier),
            environmentStatusProvider.overrideWith(() => _FakeEnvNotifier()),
            ttsServiceProvider.overrideWithValue(_FakeTtsService()),
          ],
          child: MaterialApp(
            theme: MotionForgeTheme.darkTheme,
            home: Scaffold(
              body: CanvasStageTab(
                session: session,
                ffmpegPathResolver: () async => r'C:\fake\ffmpeg.exe',
              ),
            ),
          ),
        );
      }

      await tester.pumpWidget(buildApp(session1));
      await flushRealIo(
        tester,
        until: () =>
            find.text('Áudio: Voz + SFX').evaluate().isNotEmpty,
      );

      // Live Studio loads Benchmark 16:9 and shows detected audio badge.
      expect(find.text('Benchmark'), findsAtLeastNWidgets(1));
      expect(find.text('Áudio: Voz + SFX'), findsOneWidget);

      // Switch to Voz inspector tab and check timestamps metadata & active card.
      await tester.tap(find.byKey(const Key('inspector_tab_voice')));
      await flushRealIo(
        tester,
        until: () => find.text('28.4s').evaluate().isNotEmpty,
      );
      expect(find.text('Locução ativa deste vídeo'), findsOneWidget);
      expect(find.text('28.4s'), findsOneWidget);
      expect(find.text('-14.0 LUFS'), findsOneWidget);
      expect(find.text('Roteiro horizontal 16x9'), findsOneWidget);
      expect(find.text('Atualizar Locução deste Vídeo'), findsOneWidget);

      // Clicking "Ouvir" selects vo.mp3 and focuses StudioTab.results.
      await tester.tap(find.text('Ouvir'));
      await tester.pump();
      expect(fakeNotifier.lastSelectedMediaId, mVo16.id);
      expect(fakeNotifier.lastStudioTab, StudioTab.results);

      // Switch to Som inspector tab for d16 (motion-forge.sound.json).
      await tester.tap(find.byKey(const Key('inspector_tab_sound')));
      await tester.pump();
      expect(find.text('75%'), findsOneWidget);
      expect(find.text('assets/audio/synth16.mp3'), findsOneWidget);

      // Edit musicTrack and verify debounced auto-save updates motion-forge.sound.json.
      await tester.enterText(
        find.byKey(const Key('sound_field_musicTrack')),
        'assets/audio/synth16_v2.mp3',
      );
      await flushRealIo(tester, steps: 20, stepMs: 25);
      final savedSound16 = SkillConfigParser.parseSoundJson(
        File(sound16.path).readAsStringSync(),
      );
      expect(savedSound16.masterVolume, 0.75);
      expect(savedSound16.musicTrack, 'assets/audio/synth16_v2.mp3');

      // Switch to Visual inspector tab and verify d16's motion-forge.theme.json ('Sora').
      await tester.tap(find.byKey(const Key('inspector_tab_visual')));
      await tester.pump();
      expect(find.text('Sora'), findsAtLeastNWidgets(1));

      // Changing selectedMediaId to 9x16 switches activeDelivery cleanly.
      final session2 = session1.copyWith(selectedMediaId: mVideo9.id);
      await tester.pumpWidget(buildApp(session2));
      await flushRealIo(tester);

      expect(find.text('Deploy'), findsAtLeastNWidgets(1));
      expect(find.text('Space Grotesk'), findsAtLeastNWidgets(1));
      expect(find.text('Fira Code'), findsAtLeastNWidgets(1));

      // Check Voz section for 9x16 (no audio, fallback roteiro.txt).
      await tester.tap(find.byKey(const Key('inspector_tab_voice')));
      await flushRealIo(
        tester,
        until: () => find.text('Gerar Locução').evaluate().isNotEmpty,
      );
      expect(
        find.text('Nenhuma locução vinculada a esta entrega — crie uma abaixo'),
        findsOneWidget,
      );
      expect(find.text('Roteiro vertical fallback'), findsOneWidget);
      expect(find.text('Gerar Locução'), findsOneWidget);
    },
  );
}
