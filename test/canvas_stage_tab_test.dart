import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:motion_forge/engine/forge_engine.dart';
import 'package:motion_forge/models/harness_info.dart';
import 'package:motion_forge/models/project_session.dart';
import 'package:motion_forge/providers/sessions_provider.dart';
import 'package:motion_forge/services/ffmpeg_installer_service.dart';
import 'package:motion_forge/services/harness_detector_service.dart';
import 'package:motion_forge/services/skill_config_parser.dart';
import 'package:motion_forge/services/tts_service.dart';
import 'package:motion_forge/theme/motion_forge_theme.dart';
import 'package:motion_forge/widgets/studio/adjustments/voice_adjustments_section.dart';
import 'package:motion_forge/widgets/studio/canvas_stage_tab.dart';
import 'package:path/path.dart' as p;

class _FakeEnvNotifier extends EnvironmentStatusNotifier {
  @override
  Future<EnvironmentStatus> build() async => const EnvironmentStatus(
    hasFfmpeg: false,
    hasPython: true,
    hasEdgeTts: true,
    skillScriptsPath: null,
  );
}

class _FakeTtsService extends TtsService {
  @override
  Future<List<VoiceOption>> listVoices() async => TtsService.fallbackVoices;
}

class _FakeFfmpegInstallerService extends FfmpegInstallerService {
  _FakeFfmpegInstallerService({required this.onInstall});

  final Future<FfmpegInstallResult> Function(
    void Function(FfmpegInstallProgress)? onProgress,
  ) onInstall;

  int installCalls = 0;

  @override
  Future<FfmpegInstallResult> install({
    void Function(FfmpegInstallProgress)? onProgress,
  }) {
    installCalls++;
    return onInstall(onProgress);
  }
}

class _FakeSessionsNotifier extends SessionsNotifier {
  _FakeSessionsNotifier(this._initial);

  final SessionsState _initial;
  int refreshCalls = 0;

  @override
  SessionsState build() => _initial;

  @override
  Future<void> refreshProject(String sessionId) async {
    refreshCalls++;
  }
}

void main() {
  late Directory tempDir;

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('mf_canvas_stage_test_');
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

  Future<void> flushRealIo(
    WidgetTester tester, {
    bool Function()? until,
    int maxSteps = 45,
  }) async {
    for (var i = 0; i < maxSteps; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 25));
      if (until != null && until()) {
        return;
      }
    }
  }

  testWidgets(
    'CanvasStageTab shows 5 visual template cards when scene.json is missing, creates scene+theme on click, edits live, and exports PNG & SFX WAV',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 950));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final session = ProjectSession(
        id: 's1',
        name: 'Canvas Test',
        projectPath: tempDir.path,
        harness: harness,
        activeTab: StudioTab.canvas,
      );

      final fakeNotifier = _FakeSessionsNotifier(
        SessionsState(
          sessions: [session],
          activeSessionId: session.id,
          showingNewTab: false,
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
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
        ),
      );
      await flushRealIo(tester);

      // Initially no motion-forge.scene.json -> displays TemplateGalleryView.
      expect(
        find.text('Nenhuma cena viva neste projeto (motion-forge.scene.json)'),
        findsOneWidget,
      );
      expect(
        find.text('Gerar cena com o Agente (Briefing)'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('template_card_benchmark')), findsOneWidget);
      expect(find.byKey(const Key('template_card_commit')), findsOneWidget);
      expect(find.byKey(const Key('template_card_bug-hunt')), findsOneWidget);
      expect(
        find.byKey(const Key('template_card_stack-compare')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('template_card_deploy')), findsOneWidget);
      expect(find.byType(CustomPaint), findsAtLeastNWidgets(5));

      // Click Deploy card -> creates scene.json + theme.json and enters Live Studio.
      final sceneFile = File(p.join(tempDir.path, 'motion-forge.scene.json'));
      final themeFile = File(p.join(tempDir.path, 'motion-forge.theme.json'));
      await tester.ensureVisible(find.byKey(const Key('template_card_deploy')));
      await tester.tap(find.byKey(const Key('template_card_deploy')));
      await flushRealIo(
        tester,
        until: () =>
            fakeNotifier.refreshCalls >= 1 &&
            sceneFile.existsSync() &&
            themeFile.existsSync(),
      );

      expect(sceneFile.existsSync(), isTrue);
      expect(themeFile.existsSync(), isTrue);
      expect(fakeNotifier.refreshCalls, greaterThanOrEqualTo(1));

      final createdScene = ForgeSceneDocument.fromJsonString(
        sceneFile.readAsStringSync(),
      );
      expect(createdScene.template, 'deploy');
      expect(createdScene.palette, 'fosforo');

      // Live Studio viewport and side inspector are visible.
      expect(find.byType(AspectRatio), findsOneWidget);
      expect(find.text('Draft 720×1280'), findsOneWidget);
      expect(find.text('Final 1080×1920'), findsOneWidget);
      expect(find.byKey(const Key('inspector_tab_scene')), findsOneWidget);
      expect(find.byKey(const Key('inspector_tab_visual')), findsOneWidget);
      expect(find.byKey(const Key('inspector_tab_sound')), findsOneWidget);
      expect(find.byKey(const Key('inspector_tab_voice')), findsOneWidget);

      // Edit scene status text live in Cena sub-tab and verify debounced save.
      await tester.enterText(
        find.byKey(const Key('scene_field_status')),
        'RELEASED LIVE',
      );
      await flushRealIo(
        tester,
        until: () =>
            sceneFile.readAsStringSync().contains('RELEASED LIVE'),
      );
      final updatedScene = ForgeSceneDocument.fromJsonString(
        sceneFile.readAsStringSync(),
      );
      expect(updatedScene.data['status'], 'RELEASED LIVE');

      // Switch to Visual sub-tab and pick Ciano palette -> updates both theme and scene.
      await tester.tap(find.byKey(const Key('inspector_tab_visual')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('inspector_palette_ciano')));
      await flushRealIo(
        tester,
        until: () =>
            themeFile.readAsStringSync().contains('"ciano"') &&
            sceneFile.readAsStringSync().contains('"ciano"'),
      );
      final savedTheme = SkillConfigParser.parseThemeJson(
        themeFile.readAsStringSync(),
      );
      final savedScene = ForgeSceneDocument.fromJsonString(
        sceneFile.readAsStringSync(),
      );
      expect(savedTheme.palette, 'ciano');
      expect(savedScene.palette, 'ciano');

      // Toggle mode Draft <-> Final.
      await tester.tap(find.text('Final 1080×1920'));
      await tester.pump();
      await tester.tap(find.text('Draft 720×1280'));
      await tester.pump();

      // Export PNG frame (does not require ffmpeg).
      ScaffoldMessenger.of(
        tester.element(find.byType(CanvasStageTab)),
      ).clearSnackBars();
      await tester.pumpAndSettle();
      final pngFile = File(p.join(tempDir.path, 'out', 'deploy_frame.png'));
      await tester.tap(find.text('PNG'));
      await flushRealIo(tester, until: () => pngFile.existsSync());
      expect(pngFile.existsSync(), isTrue);
      expect(pngFile.lengthSync(), greaterThan(0));

      // Export SFX WAV (does not require ffmpeg).
      ScaffoldMessenger.of(
        tester.element(find.byType(CanvasStageTab)),
      ).clearSnackBars();
      await tester.pumpAndSettle();
      final wavFile = File(
        p.join(tempDir.path, 'assets', 'audio', 'deploy_sfx.wav'),
      );
      await tester.tap(find.text('SFX WAV'));
      await flushRealIo(tester, until: () => wavFile.existsSync());
      expect(wavFile.existsSync(), isTrue);
      expect(wavFile.lengthSync(), greaterThan(44));
    },
  );

  testWidgets(
    'CanvasStageTab shows FFmpeg missing banner with 1-click install and hides it after successful installation',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 950));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      // Seed motion-forge.scene.json so Live Studio opens immediately.
      File(p.join(tempDir.path, 'motion-forge.scene.json')).writeAsStringSync(
        ForgeSceneDocument.forTemplate('benchmark').toJsonString(),
      );

      final session = ProjectSession(
        id: 's_ffmpeg',
        name: 'FFmpeg Install Test',
        projectPath: tempDir.path,
        harness: harness,
        activeTab: StudioTab.canvas,
      );

      final fakeNotifier = _FakeSessionsNotifier(
        SessionsState(
          sessions: [session],
          activeSessionId: session.id,
          showingNewTab: false,
        ),
      );

      String? resolvedPath;
      final installCompleter = Completer<FfmpegInstallResult>();
      final fakeInstaller = _FakeFfmpegInstallerService(
        onInstall: (onProgress) {
          onProgress?.call(
            const FfmpegInstallProgress(
              stage: 'Baixando FFmpeg...',
              progress: 0.5,
            ),
          );
          return installCompleter.future;
        },
      );

      await tester.pumpWidget(
        ProviderScope(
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
                ffmpegInstaller: fakeInstaller,
                ffmpegPathResolver: () async => resolvedPath,
              ),
            ),
          ),
        ),
      );
      await flushRealIo(tester);

      expect(
        find.byKey(const Key('canvas_ffmpeg_missing_banner')),
        findsOneWidget,
      );
      expect(
        find.text('FFmpeg não encontrado — necessário para exportar MP4'),
        findsOneWidget,
      );
      expect(find.text('Instalar FFmpeg'), findsOneWidget);

      await tester.tap(find.text('Instalar FFmpeg'));
      await tester.pump();

      expect(fakeInstaller.installCalls, 1);
      expect(find.text('Baixando FFmpeg...'), findsOneWidget);
      expect(find.text('50%'), findsOneWidget);

      resolvedPath = r'C:\MotionForge\tools\ffmpeg\bin\ffmpeg.exe';
      installCompleter.complete(
        FfmpegInstallResult(
          installed: true,
          executablePath: resolvedPath,
          message: 'FFmpeg instalado com sucesso.',
          method: 'download',
        ),
      );
      await flushRealIo(tester);

      expect(
        find.byKey(const Key('canvas_ffmpeg_missing_banner')),
        findsNothing,
      );
      expect(find.text('Instalar FFmpeg'), findsNothing);
      expect(
        find.text('FFmpeg instalado e pronto para exportar MP4!'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'TemplateGalleryView switches 9:16 -> 1:1 -> 16:9, updates mini-previews, and creates scene+theme in chosen format',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 950));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final session = ProjectSession(
        id: 's_gallery_fmt',
        name: 'Gallery Format Test',
        projectPath: tempDir.path,
        harness: harness,
        activeTab: StudioTab.canvas,
      );

      final fakeNotifier = _FakeSessionsNotifier(
        SessionsState(
          sessions: [session],
          activeSessionId: session.id,
          showingNewTab: false,
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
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
        ),
      );
      await flushRealIo(tester);

      // Default format is 9:16 (vertical).
      expect(find.text('1080×1920'), findsAtLeastNWidgets(5));
      for (final ratio in tester.widgetList<AspectRatio>(
        find.byType(AspectRatio),
      )) {
        expect(ratio.aspectRatio, closeTo(9 / 16, 0.001));
      }

      // Switch to 1:1 (square).
      await tester.tap(find.byKey(const Key('gallery_format_square')));
      await tester.pump();
      expect(find.text('1080×1080'), findsAtLeastNWidgets(5));
      for (final ratio in tester.widgetList<AspectRatio>(
        find.byType(AspectRatio),
      )) {
        expect(ratio.aspectRatio, closeTo(1.0, 0.001));
      }

      // Switch to 16:9 (horizontal).
      await tester.tap(find.byKey(const Key('gallery_format_horizontal')));
      await tester.pump();
      expect(find.text('1920×1080'), findsAtLeastNWidgets(5));
      for (final ratio in tester.widgetList<AspectRatio>(
        find.byType(AspectRatio),
      )) {
        expect(ratio.aspectRatio, closeTo(16 / 9, 0.001));
      }

      // Create Benchmark scene from gallery while 16:9 is selected.
      final sceneFile = File(p.join(tempDir.path, 'motion-forge.scene.json'));
      final themeFile = File(p.join(tempDir.path, 'motion-forge.theme.json'));
      await tester.ensureVisible(find.byKey(const Key('template_card_benchmark')));
      await tester.tap(find.byKey(const Key('template_card_benchmark')));
      await flushRealIo(
        tester,
        until: () =>
            fakeNotifier.refreshCalls >= 1 &&
            sceneFile.existsSync() &&
            themeFile.existsSync(),
      );

      final createdScene = ForgeSceneDocument.fromJsonString(
        sceneFile.readAsStringSync(),
      );
      final createdTheme = SkillConfigParser.parseThemeJson(
        themeFile.readAsStringSync(),
      );
      expect(createdScene.format, 'horizontal');
      expect(createdTheme.format, 'horizontal');
      expect(createdTheme.preview['width'], 1280);
      expect(createdTheme.preview['height'], 720);
      expect(find.text('Draft 1280×720'), findsOneWidget);
      expect(find.text('Final 1920×1080'), findsOneWidget);

      // Go back to gallery, switch to 1:1 (square), and select Deploy.
      await tester.tap(find.text('Trocar modelo').first);
      await tester.pump();
      await tester.tap(find.byKey(const Key('gallery_format_square')));
      await tester.pump();
      await tester.ensureVisible(find.byKey(const Key('template_card_deploy')));
      await tester.tap(find.byKey(const Key('template_card_deploy')));
      await flushRealIo(
        tester,
        until: () =>
            fakeNotifier.refreshCalls >= 2 &&
            sceneFile.readAsStringSync().contains('"deploy"') &&
            sceneFile.readAsStringSync().contains('"square"') &&
            themeFile.readAsStringSync().contains('"square"'),
      );

      final squareScene = ForgeSceneDocument.fromJsonString(
        sceneFile.readAsStringSync(),
      );
      final squareTheme = SkillConfigParser.parseThemeJson(
        themeFile.readAsStringSync(),
      );
      expect(squareScene.format, 'square');
      expect(squareTheme.format, 'square');
      expect(squareTheme.preview['width'], 720);
      expect(squareTheme.preview['height'], 720);
      expect(find.text('Draft 720×720'), findsOneWidget);
      expect(find.text('Final 1080×1080'), findsOneWidget);
    },
  );

  testWidgets(
    'CanvasStageTab top bar quick format selector updates scene.json, theme.json, and resolution labels live',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 950));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final sceneFile = File(p.join(tempDir.path, 'motion-forge.scene.json'))
        ..writeAsStringSync(
          ForgeSceneDocument.forTemplate('benchmark')
              .copyWith(format: 'vertical')
              .toJsonString(),
        );
      final themeFile = File(p.join(tempDir.path, 'motion-forge.theme.json'))
        ..writeAsStringSync(
          SkillConfigParser.serializeThemeJson(
            const ForgeThemeConfig(format: 'vertical'),
          ),
        );

      final session = ProjectSession(
        id: 's_topbar_fmt',
        name: 'TopBar Format Test',
        projectPath: tempDir.path,
        harness: harness,
        activeTab: StudioTab.canvas,
      );

      final fakeNotifier = _FakeSessionsNotifier(
        SessionsState(
          sessions: [session],
          activeSessionId: session.id,
          showingNewTab: false,
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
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
        ),
      );
      await flushRealIo(tester);

      expect(find.text('Draft 720×1280'), findsOneWidget);
      expect(find.text('Final 1080×1920'), findsOneWidget);

      // 1:1 square
      await tester.tap(find.byKey(const Key('canvas_format_square')));
      await flushRealIo(
        tester,
        until: () =>
            sceneFile.readAsStringSync().contains('"square"') &&
            themeFile.readAsStringSync().contains('"square"'),
      );
      expect(find.text('Draft 720×720'), findsOneWidget);
      expect(find.text('Final 1080×1080'), findsOneWidget);
      final squareTheme = SkillConfigParser.parseThemeJson(
        themeFile.readAsStringSync(),
      );
      expect(squareTheme.preview['width'], 720);
      expect(squareTheme.preview['height'], 720);

      // 16:9 horizontal
      await tester.tap(find.byKey(const Key('canvas_format_horizontal')));
      await flushRealIo(
        tester,
        until: () =>
            sceneFile.readAsStringSync().contains('"horizontal"') &&
            themeFile.readAsStringSync().contains('"horizontal"'),
      );
      expect(find.text('Draft 1280×720'), findsOneWidget);
      expect(find.text('Final 1920×1080'), findsOneWidget);

      // Back to 9:16 vertical
      await tester.tap(find.byKey(const Key('canvas_format_vertical')));
      await flushRealIo(
        tester,
        until: () =>
            sceneFile.readAsStringSync().contains('"vertical"') &&
            themeFile.readAsStringSync().contains('"vertical"'),
      );
      expect(find.text('Draft 720×1280'), findsOneWidget);
      expect(find.text('Final 1080×1920'), findsOneWidget);
    },
  );

  testWidgets(
    'CanvasStageTab _onThemeEdited syncs scene.json when theme.format is already horizontal and scene.format was vertical',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 950));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final sceneFile = File(p.join(tempDir.path, 'motion-forge.scene.json'))
        ..writeAsStringSync(
          ForgeSceneDocument.forTemplate('benchmark')
              .copyWith(format: 'vertical')
              .toJsonString(),
        );
      final themeFile = File(p.join(tempDir.path, 'motion-forge.theme.json'))
        ..writeAsStringSync(
          SkillConfigParser.serializeThemeJson(
            const ForgeThemeConfig(format: 'horizontal'),
          ),
        );

      final session = ProjectSession(
        id: 's_desync_fix',
        name: 'Desync Regression Test',
        projectPath: tempDir.path,
        harness: harness,
        activeTab: StudioTab.canvas,
      );

      final fakeNotifier = _FakeSessionsNotifier(
        SessionsState(
          sessions: [session],
          activeSessionId: session.id,
          showingNewTab: false,
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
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
        ),
      );
      await flushRealIo(tester);

      // Initially scene.format ('vertical') overrides theme.format ('horizontal').
      expect(find.text('Draft 720×1280'), findsOneWidget);

      // Select 16:9 in SceneInspectorPanel Visual tab -> triggers _onThemeEdited
      // even though _theme.format was already 'horizontal'.
      await tester.tap(find.byKey(const Key('inspector_tab_visual')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('inspector_format_horizontal')));
      await flushRealIo(
        tester,
        until: () => sceneFile.readAsStringSync().contains('"horizontal"'),
      );

      final syncedScene = ForgeSceneDocument.fromJsonString(
        sceneFile.readAsStringSync(),
      );
      final syncedTheme = SkillConfigParser.parseThemeJson(
        themeFile.readAsStringSync(),
      );
      expect(syncedScene.format, 'horizontal');
      expect(syncedTheme.format, 'horizontal');
      expect(syncedTheme.preview['width'], 1280);
      expect(syncedTheme.preview['height'], 720);
      expect(find.text('Draft 1280×720'), findsOneWidget);
    },
  );
}
