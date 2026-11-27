import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motion_forge/models/delivery_context.dart';
import 'package:motion_forge/models/harness_info.dart';
import 'package:motion_forge/models/media_item.dart';
import 'package:motion_forge/models/project_session.dart';
import 'package:motion_forge/services/project_watcher_service.dart';
import 'package:path/path.dart' as p;

void main() {
  group('ProjectWatcherService multi-delivery', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('motion_forge_watcher_');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('formatDeliveryLabel formats folder names cleanly', () {
      expect(
        ProjectWatcherService.formatDeliveryLabel('vertical-9x16'),
        'Vertical 9x16',
      );
      expect(
        ProjectWatcherService.formatDeliveryLabel('promo_01'),
        'Promo 01',
      );
      expect(
        ProjectWatcherService.formatDeliveryLabel('horizontal'),
        'Horizontal',
      );
      expect(ProjectWatcherService.formatDeliveryLabel(''), 'Principal');
      expect(ProjectWatcherService.formatDeliveryLabel('.'), 'Principal');
    });

    test('inferAspectRatio resolves from motion-forge.theme.json format and folder/file names', () {
      expect(
        ProjectWatcherService.inferAspectRatio(
          themeContent: '{"format": "horizontal"}',
          folderName: 'vertical-9x16',
        ),
        '16:9',
      );
      expect(
        ProjectWatcherService.inferAspectRatio(
          themeContent: '{"format": "vertical"}',
          folderName: 'horizontal-16x9',
        ),
        '9:16',
      );
      expect(
        ProjectWatcherService.inferAspectRatio(
          themeContent: '{"format": "square"}',
          folderName: 'horizontal-16x9',
        ),
        '1:1',
      );
      expect(
        ProjectWatcherService.inferAspectRatio(folderName: 'vertical-9x16'),
        '9:16',
      );
      expect(
        ProjectWatcherService.inferAspectRatio(folderName: 'horizontal-16x9'),
        '16:9',
      );
      expect(
        ProjectWatcherService.inferAspectRatio(fileName: 'clip_reels.mp4'),
        '9:16',
      );
      expect(
        ProjectWatcherService.inferAspectRatio(fileName: 'banner_16_9.mp4'),
        '16:9',
      );
      expect(
        ProjectWatcherService.inferAspectRatio(fileName: 'feed_1x1.mp4'),
        '1:1',
      );
      expect(
        ProjectWatcherService.inferAspectRatio(
          folderName: 'promo_01',
          fileName: 'final.mp4',
        ),
        isNull,
      );
    });

    test('scanOnce discovers multiple deliveries, root audio, aspect ratios, and scene configs', () async {
      Future<void> createFile(String relPath, [String content = '']) async {
        final file = File(p.join(tempDir.path, relPath));
        await file.parent.create(recursive: true);
        await file.writeAsString(content);
      }

      await createFile('vertical-9x16/out/v1.mp4', 'video-v1');
      await createFile('vertical-9x16/motion-forge.scene.json', '{"template":"benchmark"}');

      await createFile('horizontal-16x9/out/h1.mp4', 'video-h1');
      await createFile('horizontal-16x9/motion-forge.scene.json', '{"template":"deploy"}');

      await createFile('assets/audio/vo.mp3', 'audio-vo');

      final watcher = ProjectWatcherService(tempDir.path);
      addTearDown(watcher.dispose);

      final snapshot = await watcher.scanOnce();

      expect(snapshot.mediaItems, hasLength(3));

      final v1 = snapshot.mediaItems.firstWhere((item) => item.name == 'v1.mp4');
      expect(v1.kind, MediaKind.video);
      expect(v1.deliveryGroup, 'Vertical 9x16');
      expect(v1.aspectRatioLabel, '9:16');
      expect(v1.label, 'vertical-9x16/out/v1.mp4');

      final h1 = snapshot.mediaItems.firstWhere((item) => item.name == 'h1.mp4');
      expect(h1.kind, MediaKind.video);
      expect(h1.deliveryGroup, 'Horizontal 16x9');
      expect(h1.aspectRatioLabel, '16:9');
      expect(h1.label, 'horizontal-16x9/out/h1.mp4');

      final vo = snapshot.mediaItems.firstWhere((item) => item.name == 'vo.mp3');
      expect(vo.kind, MediaKind.audio);
      expect(vo.deliveryGroup, 'Principal');
      expect(vo.aspectRatioLabel, isNull);
      expect(vo.label, 'assets/audio/vo.mp3');

      expect(v1.deliveryPath, p.join(tempDir.path, 'vertical-9x16'));
      expect(h1.deliveryPath, p.join(tempDir.path, 'horizontal-16x9'));
      expect(vo.deliveryPath, tempDir.path);

      expect(snapshot.deliveries, hasLength(3));
      final rootDelivery = snapshot.deliveries.firstWhere((d) => d.id == 'root');
      expect(
        rootDelivery.voiceAudioPath,
        p.join(tempDir.path, 'assets', 'audio', 'vo.mp3'),
      );
      final verticalDelivery =
          snapshot.deliveries.firstWhere((d) => d.id == 'vertical-9x16');
      expect(
        verticalDelivery.sceneConfigPath,
        p.join(tempDir.path, 'vertical-9x16', 'motion-forge.scene.json'),
      );
      expect(
        snapshot.sceneConfigPath,
        p.join(tempDir.path, 'horizontal-16x9', 'motion-forge.scene.json'),
      );
    });

    test('scanOnce populates DeliveryContext assets, scene, theme, sound, voice timestamps, and fallback paths', () async {
      Future<void> createFile(String relPath, [String content = '']) async {
        final file = File(p.join(tempDir.path, relPath));
        await file.parent.create(recursive: true);
        await file.writeAsString(content);
      }

      await createFile(
        'motion-forge-16x9/motion-forge.scene.json',
        '{"template": "benchmark"}',
      );
      await createFile(
        'motion-forge-16x9/motion-forge.theme.json',
        '{"format": "horizontal", "palette": "fosforo"}',
      );
      await createFile(
        'motion-forge-16x9/motion-forge.sound.json',
        '{"masterVolume": 0.85}',
      );
      await createFile('motion-forge-16x9/assets/audio/vo_timestamps.json', '[]');
      await createFile('motion-forge-16x9/assets/audio/vo.mp3', 'voice');
      await createFile('motion-forge-16x9/assets/audio/roteiro.txt', 'Ola');
      await createFile('motion-forge-16x9/out/render.mp4', 'mp4');

      await createFile(
        'videos/reels-9x16/motion-forge.theme.json',
        '{"format": "vertical", "palette": "ciano"}',
      );
      await createFile('videos/reels-9x16/assets/audio/narracao_timestamps.json', '[]');
      await createFile('videos/reels-9x16/assets/audio/narracao.wav', 'wav');
      await createFile('videos/reels-9x16/roteiro.txt', 'Roteiro reels');

      // Empty folder without project signals should be ignored.
      await Directory(p.join(tempDir.path, 'rascunhos')).create(recursive: true);

      final watcher = ProjectWatcherService(tempDir.path);
      addTearDown(watcher.dispose);

      final snapshot = await watcher.scanOnce();

      expect(snapshot.deliveries, hasLength(2));
      expect(
        snapshot.sceneConfigPath,
        p.join(tempDir.path, 'motion-forge-16x9', 'motion-forge.scene.json'),
      );
      expect(
        snapshot.themeConfigPath,
        p.join(tempDir.path, 'motion-forge-16x9', 'motion-forge.theme.json'),
      );
      expect(
        snapshot.soundConfigPath,
        p.join(tempDir.path, 'motion-forge-16x9', 'motion-forge.sound.json'),
      );

      final d16x9 = snapshot.deliveries.firstWhere((d) => d.id == 'motion-forge-16x9');
      expect(d16x9.label, 'Motion Forge 16x9');
      expect(d16x9.aspectRatioLabel, '16:9');
      expect(
        d16x9.sceneConfigPath,
        p.join(tempDir.path, 'motion-forge-16x9', 'motion-forge.scene.json'),
      );
      expect(
        d16x9.themeConfigPath,
        p.join(tempDir.path, 'motion-forge-16x9', 'motion-forge.theme.json'),
      );
      expect(
        d16x9.soundConfigPath,
        p.join(tempDir.path, 'motion-forge-16x9', 'motion-forge.sound.json'),
      );
      expect(
        d16x9.voiceAudioPath,
        p.join(tempDir.path, 'motion-forge-16x9', 'assets', 'audio', 'vo.mp3'),
      );
      expect(
        d16x9.voiceTimestampsPath,
        p.join(tempDir.path, 'motion-forge-16x9', 'assets', 'audio', 'vo_timestamps.json'),
      );
      expect(
        d16x9.voiceScriptPath,
        p.join(tempDir.path, 'motion-forge-16x9', 'assets', 'audio', 'roteiro.txt'),
      );

      final dReels = snapshot.deliveries.firstWhere((d) => d.id == 'videos/reels-9x16');
      expect(dReels.aspectRatioLabel, '9:16');
      expect(
        dReels.voiceAudioPath,
        p.join(tempDir.path, 'videos', 'reels-9x16', 'assets', 'audio', 'narracao.wav'),
      );
      expect(
        dReels.voiceTimestampsPath,
        p.join(tempDir.path, 'videos', 'reels-9x16', 'assets', 'audio', 'narracao_timestamps.json'),
      );
      expect(
        dReels.voiceScriptPath,
        p.join(tempDir.path, 'videos', 'reels-9x16', 'roteiro.txt'),
      );
    });

    test('ProjectSession.activeDelivery resolves by normalized deliveryPath, label fallback, and signal fallback', () {
      const harness = HarnessInfo(
        id: 'ps',
        name: 'PowerShell',
        subtitle: 'PS',
        command: 'powershell.exe',
        version: null,
        isInstalled: true,
        kind: HarnessKind.powershell,
        accentColor: Color(0xFF0EA5E9),
      );

      const dRoot = DeliveryContext(
        id: 'root',
        label: 'Principal',
        directoryPath: r'C:\proj',
      );
      const d16x9 = DeliveryContext(
        id: '16x9',
        label: '16x9',
        directoryPath: r'C:\proj\16x9',
        themeConfigPath: r'C:\proj\16x9\motion-forge.theme.json',
        soundConfigPath: r'C:\proj\16x9\motion-forge.sound.json',
      );

      final media16x9 = MediaItem(
        id: 'm1',
        path: r'C:\proj\16x9\out\v.mp4',
        name: 'v.mp4',
        label: '16x9/out/v.mp4',
        kind: MediaKind.video,
        modifiedAt: DateTime(2026),
        sizeBytes: 10,
        deliveryGroup: 'OtherGroup',
        deliveryPath: 'c:/proj/16x9/',
      );

      final sessionByPath = ProjectSession(
        id: 's1',
        name: 'Test',
        projectPath: r'C:\proj',
        harness: harness,
        deliveries: const [dRoot, d16x9],
        mediaItems: [media16x9],
        selectedMediaId: 'm1',
      );
      expect(sessionByPath.activeDelivery, d16x9);
      expect(
        sessionByPath.themeConfigPath,
        r'C:\proj\16x9\motion-forge.theme.json',
      );
      expect(
        sessionByPath.soundConfigPath,
        r'C:\proj\16x9\motion-forge.sound.json',
      );

      final mediaByLabel = MediaItem(
        id: 'm2',
        path: r'C:\proj\16x9\out\v2.mp4',
        name: 'v2.mp4',
        label: '16x9/out/v2.mp4',
        kind: MediaKind.video,
        modifiedAt: DateTime(2026),
        sizeBytes: 10,
        deliveryGroup: '16x9',
      );
      final sessionByLabel = ProjectSession(
        id: 's2',
        name: 'Test',
        projectPath: r'C:\proj',
        harness: harness,
        deliveries: const [dRoot, d16x9],
        mediaItems: [mediaByLabel],
        selectedMediaId: 'm2',
      );
      expect(sessionByLabel.activeDelivery, d16x9);

      const sessionBySignal = ProjectSession(
        id: 's3',
        name: 'Test',
        projectPath: r'C:\proj',
        harness: harness,
        deliveries: [dRoot, d16x9],
      );
      expect(sessionBySignal.activeDelivery, d16x9);
    });
  });
}
