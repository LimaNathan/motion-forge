import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motion_forge/engine/forge_engine.dart';
import 'package:motion_forge/engine/templates/template_helpers.dart';
import 'package:motion_forge/services/forge_video_exporter.dart';
import 'package:motion_forge/services/skill_config_parser.dart';
import 'package:path/path.dart' as p;

void main() {
  group('ForgePhysics & ForgePrng', () {
    test('ForgePrng Mulberry32 is deterministic for identical seeds', () {
      final a = ForgePrng(1337);
      final b = ForgePrng(1337);
      final c = ForgePrng(7331);

      final seqA = List.generate(12, (_) => a.nextUint32());
      final seqB = List.generate(12, (_) => b.nextUint32());
      final seqC = List.generate(12, (_) => c.nextUint32());

      expect(seqA, seqB);
      expect(seqA, isNot(seqC));
      expect(a.nextDouble(), inInclusiveRange(0.0, 1.0));
    });

    test('spring, dampedSettle, staggerCascade and easing curves behave cleanly', () {
      expect(clamp01(-0.5), 0.0);
      expect(clamp01(1.5), 1.0);
      expect(lerpNum(10, 20, 0.25), 12.5);
      expect(invLerp(10, 20, 15), 0.5);
      expect(remap(5, 0, 10, 100, 200), 150.0);
      expect(subProgress(2.5, 2.0, 4.0), 0.25);

      expect(easeOutCubic(0.0), 0.0);
      expect(easeOutCubic(1.0), 1.0);
      expect(easeInOutQuart(0.5), 0.5);
      expect(easeOutExpo(1.0), 1.0);

      expect(spring(0.0), 0.0);
      expect(spring(1.5), closeTo(1.0, 0.01));

      expect(dampedSettle(0.0), 0.0);
      expect(dampedSettle(0.55), closeTo(1.0, 0.001));
      expect(dampedSettle(0.25), greaterThan(0.5));

      expect(staggerCascade(2, 0.10, step: 0.08), 0.0);
      expect(staggerCascade(0, 0.60, step: 0.08, duration: 0.45), closeTo(1.0, 0.001));
    });
  });

  group('ForgePalettes & ForgeGrid', () {
    test('provides all 4 official Motion Forge palettes', () {
      expect(
        ForgePalettes.all.keys,
        containsAll(['fosforo', 'ambar', 'papel-tecnico', 'ciano']),
      );

      expect(ForgePalettes.byId('fosforo').bg, const Color(0xFF0A0F0A));
      expect(ForgePalettes.byId('fosforo').accent, const Color(0xFF39FF88));
      expect(ForgePalettes.byId('ambar').bg, const Color(0xFF120D06));
      expect(ForgePalettes.byId('ambar').accent, const Color(0xFFFFB020));
      expect(ForgePalettes.byId('papel-tecnico').bg, const Color(0xFFF3F1EA));
      expect(ForgePalettes.byId('papel-tecnico').accent, const Color(0xFFFF5B1F));
      expect(ForgePalettes.byId('ciano').bg, const Color(0xFF06121A));
      expect(ForgePalettes.byId('ciano').accent, const Color(0xFF22D3EE));

      expect(parseHexColor('#FF5B1F', const Color(0xFF000000)), const Color(0xFFFF5B1F));
      expect(parseHexColor('invalid', const Color(0xFF123456)), const Color(0xFF123456));

      final theme = const ForgeThemeConfig().applyPalettePreset('ciano');
      final resolved = ForgePalette.fromThemeConfig(theme);
      expect(resolved.id, 'ciano');
      expect(resolved.accent, const Color(0xFF22D3EE));
    });

    test('resolves all 4 new palettes in ForgePalettes.byId and ForgeThemeConfig.presets', () {
      const newPalettes = ['acido', 'fogo-editorial', 'estudio-claro', 'monocromo'];
      expect(ForgePalettes.all.keys, containsAll(newPalettes));
      expect(ForgeThemeConfig.presets.keys, containsAll(newPalettes));

      for (final id in newPalettes) {
        final palette = ForgePalettes.byId(id);
        final preset = ForgeThemeConfig.presets[id]!;
        expect(palette.id, id);
        expect(preset.id, id);
        expect(palette.bg, parseHexColor(preset.background, const Color(0xFF000000)));
        expect(palette.fg, parseHexColor(preset.foreground, const Color(0xFF000000)));
        expect(palette.accent, parseHexColor(preset.accent, const Color(0xFF000000)));
        expect(palette.error, parseHexColor(preset.error, const Color(0xFF000000)));

        final theme = const ForgeThemeConfig().applyPalettePreset(id);
        final fromTheme = ForgePalette.fromThemeConfig(theme);
        expect(fromTheme.id, id);
        expect(fromTheme.bg, palette.bg);
        expect(fromTheme.fg, palette.fg);
        expect(fromTheme.accent, palette.accent);
        expect(fromTheme.error, palette.error);
      }
    });

    test('ForgeGrid computes proportional Reels safe margins and columns', () {
      final finalGrid = ForgeGrid.fromSize(
        ForgeFormat.vertical.baseSize,
        ForgeFormat.vertical,
      );
      expect(finalGrid.scale, 1.0);
      expect(finalGrid.safeRect.left, 72.0);
      expect(finalGrid.safeRect.top, 180.0);
      expect(finalGrid.safeRect.right, 1080.0 - 72.0);
      expect(finalGrid.safeRect.bottom, 1920.0 - 320.0);
      expect(finalGrid.colW(finalGrid.columns), closeTo(finalGrid.safeRect.width, 0.001));

      final draftGrid = ForgeGrid.fromSize(
        ForgeFormat.vertical.draftSize,
        ForgeFormat.vertical,
      );
      expect(draftGrid.scale, closeTo(720 / 1080, 0.0001));
      expect(draftGrid.safeRect.top, closeTo(120.0, 0.001));
      expect(draftGrid.safeRect.bottom, closeTo(1280.0 - 320.0 * (2 / 3), 0.001));
    });

    test('ForgeGrid responsive helpers and ctaRect stay within safeRect across all 3 formats', () {
      for (final format in ForgeFormat.values) {
        final grid = ForgeGrid.fromSize(format.baseSize, format);
        expect(grid.isVertical, format == ForgeFormat.vertical);
        expect(grid.isSquare, format == ForgeFormat.square);
        expect(grid.isHorizontal, format == ForgeFormat.horizontal);

        expect(grid.yFrac(0.0), closeTo(grid.safeRect.top, 0.001));
        expect(grid.yFrac(1.0), closeTo(grid.safeRect.bottom, 0.001));
        expect(grid.yFrac(-0.5), closeTo(grid.safeRect.top, 0.001));
        expect(grid.yFrac(1.5), closeTo(grid.safeRect.bottom, 0.001));
        expect(grid.hFrac(0.5), closeTo(grid.safeRect.height * 0.5, 0.001));
        expect(
          grid.typeScale,
          closeTo(
            format == ForgeFormat.vertical
                ? 1.0
                : (format == ForgeFormat.square ? 0.82 : 0.84),
            0.0001,
          ),
        );

        final overflowing = Rect.fromLTWH(
          grid.safeRect.left - 50,
          grid.safeRect.top - 50,
          grid.safeRect.width + 200,
          grid.safeRect.height + 400,
        );
        final clamped = grid.clampRectToSafe(overflowing);
        expect(clamped.left, greaterThanOrEqualTo(grid.safeRect.left));
        expect(clamped.top, greaterThanOrEqualTo(grid.safeRect.top));
        expect(clamped.right, lessThanOrEqualTo(grid.safeRect.right));
        expect(clamped.bottom, lessThanOrEqualTo(grid.safeRect.bottom));

        final cta = TemplateHelpers.ctaRect(grid);
        expect(cta.left, greaterThanOrEqualTo(grid.safeRect.left));
        expect(cta.top, greaterThanOrEqualTo(grid.safeRect.top));
        expect(cta.right, lessThanOrEqualTo(grid.safeRect.right));
        expect(cta.bottom, lessThanOrEqualTo(grid.safeRect.bottom));
      }
    });
  });

  group('ForgeSceneDocument', () {
    const templateIds = [
      'benchmark',
      'commit',
      'bug-hunt',
      'stack-compare',
      'deploy',
      'custom',
    ];

    test('round-trips all 5 templates and custom block scenes', () {
      for (final id in templateIds) {
        final doc = ForgeSceneDocument.forTemplate(id);
        final jsonStr = doc.toJsonString();
        final reparsed = ForgeSceneDocument.fromJsonString(jsonStr);
        expect(reparsed, doc, reason: 'Round-trip mismatch for $id');
      }

      final squareBench = ForgeSceneDocument.forTemplate('benchmark', format: 'square');
      expect(squareBench.format, 'square');
      final customDoc = ForgeSceneDocument.forTemplate('custom', format: 'horizontal');
      expect(customDoc.format, 'horizontal');
      expect(customDoc.toJsonString(), isNot(contains('1080x1920 @ 30fps ready')));
    });
  });

  group('Canvas Rendering & Export (All Templates + Custom)', () {
    const templates = [
      'benchmark',
      'commit',
      'bug-hunt',
      'stack-compare',
      'deploy',
      'custom',
    ];

    test('renders every template across vertical, square, and horizontal in draft and finalRender', () async {
      final exporter = const ForgeVideoExporter();
      const formatSizes = <String, Map<ForgeRenderMode, Size>>{
        'vertical': {
          ForgeRenderMode.draft: Size(720, 1280),
          ForgeRenderMode.finalRender: Size(1080, 1920),
        },
        'square': {
          ForgeRenderMode.draft: Size(720, 720),
          ForgeRenderMode.finalRender: Size(1080, 1080),
        },
        'horizontal': {
          ForgeRenderMode.draft: Size(1280, 720),
          ForgeRenderMode.finalRender: Size(1920, 1080),
        },
      };

      for (final entry in formatSizes.entries) {
        final formatId = entry.key;
        final modeSizes = entry.value;

        for (final templateId in templates) {
          final scene = ForgeSceneDocument.forTemplate(templateId, format: formatId);
          final spec = ForgeTemplateRegistry.resolve(templateId);
          final theme = const ForgeThemeConfig()
              .applyPalettePreset(spec.defaultPalette)
              .copyWith(format: formatId);
          final duration = ForgeFrameRenderer.resolveDurationSec(scene);
          final timestamps = [
            0.25,
            duration * 0.25,
            duration * 0.48,
            duration * 0.72,
            duration * 0.92,
          ];

          for (final mode in ForgeRenderMode.values) {
            final expectedSize = modeSizes[mode]!;

            for (final t in timestamps) {
              final image = await exporter.renderFrameImage(
                timeSec: t,
                scene: scene,
                theme: theme,
                mode: mode,
              );
              try {
                expect(
                  image.width,
                  expectedSize.width.round(),
                  reason: '$templateId ($formatId, ${mode.name}, t=$t) width mismatch',
                );
                expect(
                  image.height,
                  expectedSize.height.round(),
                  reason: '$templateId ($formatId, ${mode.name}, t=$t) height mismatch',
                );
                final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
                expect(bytes, isNotNull);
                expect(
                  bytes!.lengthInBytes,
                  expectedSize.width.round() * expectedSize.height.round() * 4,
                );
              } finally {
                image.dispose();
              }
            }
          }
        }
      }
    });

    test('custom scene supports col, colSpan, and yFrac across formats', () async {
      final exporter = const ForgeVideoExporter();
      const customScene = ForgeSceneDocument(
        template: 'custom',
        palette: 'ciano',
        format: 'horizontal',
        duration: 4.0,
        blocks: [
          ForgeSceneBlock(
            start: 0.0,
            end: 4.0,
            kind: 'terminal',
            payload: {
              'col': 0,
              'colSpan': 6,
              'yFrac': 0.2,
              'command': r'$ forge test',
              'output': 'ok',
            },
          ),
          ForgeSceneBlock(
            start: 0.0,
            end: 4.0,
            kind: 'bars',
            payload: {
              'col': 6,
              'colSpan': 6,
              'yFrac': 0.2,
              'items': [
                {'label': 'A', 'value': 80, 'valueText': '80ms'},
                {'label': 'B', 'value': 20, 'valueText': '20ms'},
              ],
            },
          ),
          ForgeSceneBlock(
            start: 0.0,
            end: 4.0,
            kind: 'cta',
            payload: {'col': 0, 'colSpan': 12, 'yFrac': 0.85, 'text': '> done_'},
          ),
        ],
      );

      final image = await exporter.renderFrameImage(
        timeSec: 2.0,
        scene: customScene,
        theme: const ForgeThemeConfig(format: 'horizontal'),
        mode: ForgeRenderMode.finalRender,
      );
      try {
        expect(image.width, 1920);
        expect(image.height, 1080);
      } finally {
        image.dispose();
      }
    });

    test('exports PNG frame and valid deterministic PCM 16-bit WAV for all 5 templates', () async {
      final tempDir = await Directory.systemTemp.createTemp('forge_engine_test_');
      try {
        final exporter = const ForgeVideoExporter();

        // PNG frame check without ffmpeg.
        final benchScene = ForgeSceneDocument.forTemplate('benchmark');
        final pngPath = '${tempDir.path}${Platform.pathSeparator}bench_frame.png';
        final pngFile = await exporter.exportFramePng(
          outputPath: pngPath,
          timeSec: 8.8,
          scene: benchScene,
          theme: const ForgeThemeConfig(),
          mode: ForgeRenderMode.draft,
        );
        expect(await pngFile.exists(), isTrue);
        final pngBytes = await pngFile.readAsBytes();
        // PNG magic header: 89 50 4E 47 0D 0A 1A 0A
        expect(pngBytes.sublist(0, 8), [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);

        // WAV PCM 16-bit check for all 5 core templates.
        const coreTemplates = [
          'benchmark',
          'commit',
          'bug-hunt',
          'stack-compare',
          'deploy',
        ];
        final sound = const ForgeSoundConfig(
          sfxEnabled: true,
          sfxToggles: {
            'keyClick': true,
            'terminalBeep': true,
            'relayTick': true,
            'glitchBurst': true,
          },
        );

        for (final id in coreTemplates) {
          final scene = ForgeSceneDocument.forTemplate(id);
          final wavPath = '${tempDir.path}${Platform.pathSeparator}$id.wav';
          final wavFile = await exporter.exportSfxWav(
            outputPath: wavPath,
            scene: scene,
            sound: sound,
          );
          expect(await wavFile.exists(), isTrue);
          final wavBytes = await wavFile.readAsBytes();
          expect(wavBytes.length, greaterThan(44));
          expect(String.fromCharCodes(wavBytes.sublist(0, 4)), 'RIFF');
          expect(String.fromCharCodes(wavBytes.sublist(8, 12)), 'WAVE');
          expect(String.fromCharCodes(wavBytes.sublist(12, 16)), 'fmt ');
          expect(String.fromCharCodes(wavBytes.sublist(36, 40)), 'data');

          final header = ByteData.sublistView(wavBytes, 0, 44);
          expect(header.getUint16(20, Endian.little), 1); // PCM
          expect(header.getUint16(22, Endian.little), 1); // Mono
          expect(header.getUint32(24, Endian.little), 44100);
          expect(header.getUint16(34, Endian.little), 16); // 16-bit

          // Determinism check.
          final events = ForgeFrameRenderer.buildSfxEvents(scene);
          final dur = ForgeFrameRenderer.resolveDurationSec(scene);
          final wavBytes2 = ForgeSfxSynth.renderToWavBytes(events, dur, sound: sound);
          expect(wavBytes2, wavBytes);
        }
      } finally {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      }
    });
  });

  group('ForgeVideoExporter Audio Resolution & FFmpeg Args', () {
    test('resolveAudioInputs finds latest voice, resolves music, and ignores *_sfx.wav', () async {
      final tempDir = await Directory.systemTemp.createTemp('forge_audio_res_');
      try {
        final audioDir = Directory(p.join(tempDir.path, 'assets', 'audio'));
        await audioDir.create(recursive: true);

        final musicFile = File(p.join(audioDir.path, 'music.mp3'));
        await musicFile.writeAsBytes([1, 2, 3]);

        final sfxFile = File(p.join(audioDir.path, 'take_sfx.wav'));
        await sfxFile.writeAsBytes([4, 5, 6]);

        final olderVoice = File(p.join(audioDir.path, 'voice_v1.wav'));
        await olderVoice.writeAsBytes([7, 8, 9]);
        await olderVoice.setLastModified(DateTime(2025, 1, 1, 10, 0));

        final newerVoice = File(p.join(audioDir.path, 'voice_v2.m4a'));
        await newerVoice.writeAsBytes([10, 11, 12]);
        await newerVoice.setLastModified(DateTime(2025, 1, 1, 12, 0));

        // Newer *_sfx.wav should still be ignored.
        await sfxFile.setLastModified(DateTime(2025, 1, 1, 14, 0));
        // Music file is newer too, must not be picked as voice.
        await musicFile.setLastModified(DateTime(2025, 1, 1, 15, 0));

        const sound = ForgeSoundConfig(musicTrack: 'assets/audio/music.mp3');
        final resolved = ForgeVideoExporter.resolveAudioInputs(
          baseDir: tempDir.path,
          sound: sound,
        );

        expect(resolved.hasMusic, isTrue);
        expect(resolved.musicPath, p.normalize(musicFile.path));
        expect(resolved.hasVoice, isTrue);
        expect(resolved.voicePath, p.normalize(newerVoice.path));

        // When only *_sfx.wav and missing music exist, neither should resolve.
        await olderVoice.delete();
        await newerVoice.delete();
        await musicFile.delete();

        final emptyResolved = ForgeVideoExporter.resolveAudioInputs(
          baseDir: tempDir.path,
          sound: sound,
        );
        expect(emptyResolved.hasMusic, isFalse);
        expect(emptyResolved.musicPath, isNull);
        expect(emptyResolved.hasVoice, isFalse);
        expect(emptyResolved.voicePath, isNull);
      } finally {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      }
    });

    test('buildFfmpegArgs covers SFX-only, SFX+Voice, and SFX+Voice+Music', () {
      const sound = ForgeSoundConfig(
        voiceVolumeDb: 1.5,
        musicGainDb: -18.0,
        duckingDb: -10.0,
        fadeInSec: 0.3,
        targetLufs: -14.0,
        truePeakDb: -1.5,
      );

      // 1. SFX-only
      final sfxOnly = ForgeVideoExporter.buildFfmpegArgs(
        width: 1080,
        height: 1920,
        fps: 30,
        sfxWavPath: '/tmp/sfx.wav',
        outputPath: '/tmp/out.mp4',
        sound: sound,
      );
      expect(sfxOnly, contains('-shortest'));
      expect(sfxOnly, contains('libx264'));
      expect(sfxOnly, contains('aac'));
      expect(sfxOnly, isNot(contains('-filter_complex')));
      expect(sfxOnly.last, '/tmp/out.mp4');

      // 2. SFX + Voice
      final sfxVoice = ForgeVideoExporter.buildFfmpegArgs(
        width: 1080,
        height: 1920,
        fps: 30,
        sfxWavPath: '/tmp/sfx.wav',
        outputPath: '/tmp/out_voice.mp4',
        sound: sound,
        audioInputs: const ForgeAudioInputs(voicePath: '/tmp/voice.mp3'),
      );
      final voiceFcIdx = sfxVoice.indexOf('-filter_complex');
      expect(voiceFcIdx, greaterThan(-1));
      final voiceFilter = sfxVoice[voiceFcIdx + 1];
      expect(sfxVoice, contains('/tmp/voice.mp3'));
      expect(voiceFilter, contains('[2:a]volume=1.5dB[avoice]'));
      expect(voiceFilter, contains('[1:a][avoice]amix=inputs=2:duration=first:dropout_transition=0[amix]'));
      expect(voiceFilter, contains('loudnorm=I=-14.0:TP=-1.5:LRA=11[aout]'));
      expect(voiceFilter, isNot(contains('sidechaincompress')));
      expect(sfxVoice, containsAllInOrder(['-map', '0:v:0', '-map', '[aout]']));

      // 3. SFX + Voice + Music
      final sfxVoiceMusic = ForgeVideoExporter.buildFfmpegArgs(
        width: 1080,
        height: 1920,
        fps: 30,
        sfxWavPath: '/tmp/sfx.wav',
        outputPath: '/tmp/out_full.mp4',
        sound: sound,
        audioInputs: const ForgeAudioInputs(
          voicePath: '/tmp/voice.mp3',
          musicPath: '/tmp/music.mp3',
        ),
      );
      final fullFcIdx = sfxVoiceMusic.indexOf('-filter_complex');
      expect(fullFcIdx, greaterThan(-1));
      final fullFilter = sfxVoiceMusic[fullFcIdx + 1];
      expect(sfxVoiceMusic, contains('/tmp/voice.mp3'));
      expect(sfxVoiceMusic, contains('/tmp/music.mp3'));
      expect(fullFilter, contains('[2:a]volume=1.5dB,asplit=2[avoice][avoice_sc]'));
      expect(fullFilter, contains('[3:a]volume=-18.0dB,afade=t=in:st=0:d=0.3[amusic_pre]'));
      expect(fullFilter, contains('sidechaincompress='));
      expect(fullFilter, contains('[1:a][avoice][amusic]amix=inputs=3:duration=first:dropout_transition=0[amix]'));
      expect(fullFilter, contains('loudnorm=I=-14.0:TP=-1.5:LRA=11[aout]'));
      expect(sfxVoiceMusic, containsAllInOrder(['-map', '0:v:0', '-map', '[aout]']));
    });
  });

  group('New Native Templates & Custom Blocks', () {
    const newTemplates = [
      'brand-anchor',
      'bento-hub',
      'app-flow',
      'saas-tour',
      'kinetic-cube',
      'iso-edge',
      'halftone-reel',
    ];

    test('registers all 7 new templates, resolves defaults, and builds non-empty SFX events', () {
      for (final id in newTemplates) {
        final spec = ForgeTemplateRegistry.byId(id);
        expect(spec, isNotNull, reason: 'Missing ForgeTemplateRegistry entry for $id');
        expect(spec!.id, id);
        expect(ForgeTemplateRegistry.resolve(id).id, id);

        final doc = ForgeSceneDocument.forTemplate(id);
        expect(doc.template, id);
        expect(doc.palette, spec.defaultPalette);
        expect(doc.duration, spec.defaultDurationSec);
        expect(doc.data, isNotEmpty);
        expect(ForgeSceneDocument.fromJsonString(doc.toJsonString()), doc);

        final sfxEvents = ForgeFrameRenderer.buildSfxEvents(doc);
        expect(sfxEvents, isNotEmpty, reason: 'Expected non-empty SFX events for $id');
      }
    });

    test('paints all 7 new templates cleanly across vertical, horizontal, and square formats', () async {
      final exporter = const ForgeVideoExporter();

      for (final format in ForgeFormat.values) {
        for (final id in newTemplates) {
          final scene = ForgeSceneDocument.forTemplate(id, format: format.id);
          final spec = ForgeTemplateRegistry.resolve(id);
          final theme = const ForgeThemeConfig()
              .applyPalettePreset(spec.defaultPalette)
              .copyWith(format: format.id);
          final duration = ForgeFrameRenderer.resolveDurationSec(scene);
          final timestamps = [0.25, duration * 0.5, duration * 0.9];

          for (final t in timestamps) {
            final image = await exporter.renderFrameImage(
              timeSec: t,
              scene: scene,
              theme: theme,
              mode: ForgeRenderMode.draft,
            );
            try {
              expect(
                image.width,
                format.draftSize.width.round(),
                reason: '$id (${format.id}, t=$t) width mismatch',
              );
              expect(
                image.height,
                format.draftSize.height.round(),
                reason: '$id (${format.id}, t=$t) height mismatch',
              );
            } finally {
              image.dispose();
            }
          }
        }
      }
    });

    test('paints new custom block kinds via CustomSceneRenderer cleanly', () async {
      const customBlocksScene = ForgeSceneDocument(
        template: 'custom',
        palette: 'estudio-claro',
        format: 'vertical',
        duration: 5.0,
        blocks: [
          ForgeSceneBlock(
            start: 0.0,
            end: 5.0,
            kind: 'line-chart',
            payload: {
              'col': 0,
              'colSpan': 6,
              'yFrac': 0.05,
              'values': [18, 32, 27, 49, 64],
              'labels': ['W1', 'W2', 'W3', 'W4', 'W5'],
              'highlightIndex': 4,
              'tooltipValue': '64ms',
              'tooltipBadge': '-32%',
              'tooltipSub': 'p95 latency',
            },
          ),
          ForgeSceneBlock(
            start: 0.0,
            end: 5.0,
            kind: 'donut',
            payload: {
              'col': 0,
              'colSpan': 3,
              'yFrac': 0.36,
              'centerValue': '99.4%',
              'centerLabel': 'UPTIME',
              'slices': [
                {'label': 'Edge', 'value': 60, 'color': '#6C63FF'},
                {'label': 'Core', 'value': 25},
                {'label': 'Cache', 'value': 15},
              ],
            },
          ),
          ForgeSceneBlock(
            start: 0.0,
            end: 5.0,
            kind: 'halftone-sphere',
            payload: {
              'col': 3,
              'colSpan': 3,
              'yFrac': 0.36,
              'tiltX': 0.3,
              'speed': 1.1,
            },
          ),
          ForgeSceneBlock(
            start: 0.0,
            end: 5.0,
            kind: 'iso-stack',
            payload: {
              'col': 0,
              'colSpan': 6,
              'yFrac': 0.62,
              'layers': ['API', 'Queue', 'Worker', 'Store'],
              'wireframe': false,
            },
          ),
          ForgeSceneBlock(
            start: 0.0,
            end: 5.0,
            kind: 'glass-card',
            payload: {
              'col': 0,
              'colSpan': 6,
              'yFrac': 0.84,
              'title': 'THROUGHPUT',
              'value': '1.89M',
              'subtitle': '+18% this week',
            },
          ),
        ],
      );

      for (final format in ForgeFormat.values) {
        final scopedScene = ForgeSceneDocument(
          template: customBlocksScene.template,
          palette: customBlocksScene.palette,
          format: format.id,
          duration: customBlocksScene.duration,
          blocks: customBlocksScene.blocks,
        );
        final size = format.draftSize;
        final grid = ForgeGrid.fromSize(size, format);
        final palette = ForgePalettes.byId('estudio-claro');

        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder);
        CustomSceneRenderer.paint(
          canvas,
          size,
          grid,
          palette,
          scopedScene,
          2.5,
        );
        final picture = recorder.endRecording();
        final image = await picture.toImage(size.width.round(), size.height.round());
        try {
          expect(image.width, size.width.round());
          expect(image.height, size.height.round());
          final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
          expect(bytes, isNotNull);
        } finally {
          image.dispose();
          picture.dispose();
        }
      }
    });
  });
}
