import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:motion_forge/services/skill_config_parser.dart';

void main() {
  group('ForgeThemeConfig & SkillConfigParser (motion-forge.theme.json)', () {
    const sampleThemeJson = '''
{
  "palette": "ambar",
  "template": "bug-hunt",
  "format": "horizontal",
  "headingFont": "Sora",
  "monoFont": "Fira Code",
  "background": "#120D06",
  "foreground": "#F5E6CC",
  "accent": "#FFB020",
  "error": "#FF4D4D",
  "textures": {
    "dotGrid": false,
    "scanlines": true,
    "filmNoise": false,
    "crtVignette": true,
    "gridPulse": false
  },
  "motion": {
    "springStiffness": 320,
    "springDamping": 20,
    "snapZoom": false,
    "handheldNoise": true,
    "customMotionFlag": "keep"
  },
  "preview": {
    "width": 1280,
    "height": 720,
    "fps": 30,
    "badge": "BUG HUNT",
    "customPreviewNote": 42
  },
  "customRoot": {
    "author": "motion-forge",
    "tags": ["dev", "cli"]
  }
}
''';

    test('presets contains the 4 official Motion Forge palettes', () {
      expect(
        ForgeThemeConfig.presets.keys,
        containsAll(['fosforo', 'ambar', 'papel-tecnico', 'ciano']),
      );

      final fosforo = ForgeThemeConfig.presets['fosforo']!;
      expect(fosforo.background, '#0A0F0A');
      expect(fosforo.foreground, '#D8F5D0');
      expect(fosforo.accent, '#39FF88');
      expect(fosforo.error, '#FF4D4D');

      final ambar = ForgeThemeConfig.presets['ambar']!;
      expect(ambar.background, '#120D06');
      expect(ambar.foreground, '#F5E6CC');
      expect(ambar.accent, '#FFB020');
      expect(ambar.error, '#FF4D4D');

      final papel = ForgeThemeConfig.presets['papel-tecnico']!;
      expect(papel.background, '#F3F1EA');
      expect(papel.foreground, '#141414');
      expect(papel.accent, '#FF5B1F');
      expect(papel.error, '#D92D20');

      final ciano = ForgeThemeConfig.presets['ciano']!;
      expect(ciano.background, '#06121A');
      expect(ciano.foreground, '#E6F6FF');
      expect(ciano.accent, '#22D3EE');
      expect(ciano.error, '#FF4D4D');
    });

    test('defaultThemeJson produces valid fosforo benchmark defaults', () {
      final parsed = SkillConfigParser.parseThemeJson(
        SkillConfigParser.defaultThemeJson(),
      );

      expect(parsed.palette, 'fosforo');
      expect(parsed.template, 'benchmark');
      expect(parsed.format, 'vertical');
      expect(parsed.headingFont, 'Space Grotesk');
      expect(parsed.monoFont, 'JetBrains Mono');
      expect(parsed.background, '#0A0F0A');
      expect(parsed.foreground, '#D8F5D0');
      expect(parsed.accent, '#39FF88');
      expect(parsed.error, '#FF4D4D');
      expect(parsed.textures, {
        'dotGrid': true,
        'scanlines': false,
        'filmNoise': true,
        'crtVignette': false,
        'gridPulse': true,
      });
      expect(parsed.motion['springStiffness'], 260);
      expect(parsed.motion['springDamping'], 24);
      expect(parsed.motion['snapZoom'], true);
      expect(parsed.motion['handheldNoise'], false);
      expect(parsed.preview['width'], 720);
      expect(parsed.preview['height'], 1280);
      expect(parsed.preview['fps'], 24);
      expect(parsed.preview['badge'], 'FORGE DRAFT');
    });

    test('parseThemeJson parses all fields and preserves unknown extra keys', () {
      final parsed = SkillConfigParser.parseThemeJson(sampleThemeJson);

      expect(parsed.palette, 'ambar');
      expect(parsed.template, 'bug-hunt');
      expect(parsed.format, 'horizontal');
      expect(parsed.headingFont, 'Sora');
      expect(parsed.monoFont, 'Fira Code');
      expect(parsed.background, '#120D06');
      expect(parsed.foreground, '#F5E6CC');
      expect(parsed.accent, '#FFB020');
      expect(parsed.error, '#FF4D4D');
      expect(parsed.textures['scanlines'], true);
      expect(parsed.textures['crtVignette'], true);
      expect(parsed.textures['dotGrid'], false);
      expect(parsed.motion['springStiffness'], 320);
      expect(parsed.motion['springDamping'], 20);
      expect(parsed.motion['snapZoom'], false);
      expect(parsed.motion['handheldNoise'], true);
      expect(parsed.motion['customMotionFlag'], 'keep');
      expect(parsed.preview['width'], 1280);
      expect(parsed.preview['height'], 720);
      expect(parsed.preview['fps'], 30);
      expect(parsed.preview['badge'], 'BUG HUNT');
      expect(parsed.preview['customPreviewNote'], 42);
      expect(parsed.extra, {
        'customRoot': {
          'author': 'motion-forge',
          'tags': ['dev', 'cli'],
        },
      });
    });

    test('serializeThemeJson updates values while preserving unknown extra keys', () {
      final parsed = SkillConfigParser.parseThemeJson(sampleThemeJson);
      final updated = parsed
          .applyPalettePreset('ciano')
          .copyWith(
            template: 'deploy',
            format: 'square',
            headingFont: 'Inter',
            monoFont: 'IBM Plex Mono',
            textures: {
              ...parsed.textures,
              'gridPulse': true,
            },
            motion: {
              ...parsed.motion,
              'springStiffness': 280,
            },
          );

      final out = SkillConfigParser.serializeThemeJson(updated);
      final decoded = jsonDecode(out) as Map<String, dynamic>;

      expect(decoded['customRoot'], {
        'author': 'motion-forge',
        'tags': ['dev', 'cli'],
      });
      expect(
        (decoded['motion'] as Map<String, dynamic>)['customMotionFlag'],
        'keep',
      );
      expect(
        (decoded['preview'] as Map<String, dynamic>)['customPreviewNote'],
        42,
      );

      final reparsed = SkillConfigParser.parseThemeJson(out);
      expect(reparsed.palette, 'ciano');
      expect(reparsed.background, '#06121A');
      expect(reparsed.foreground, '#E6F6FF');
      expect(reparsed.accent, '#22D3EE');
      expect(reparsed.template, 'deploy');
      expect(reparsed.format, 'square');
      expect(reparsed.headingFont, 'Inter');
      expect(reparsed.monoFont, 'IBM Plex Mono');
      expect(reparsed.textures['gridPulse'], true);
      expect(reparsed.motion['springStiffness'], 280);
    });
  });

  group('ForgeSoundConfig & SkillConfigParser (motion-forge.sound.json)', () {
    const sampleSoundJson = '''
{
  "masterVolume": 0.9,
  "voiceVolumeDb": 1.5,
  "musicTrack": "assets/audio/synth.mp3",
  "musicGainDb": -18.5,
  "duckingDb": -12,
  "fadeInSec": 0.4,
  "fadeOutSec": 0.8,
  "targetLufs": -16,
  "truePeakDb": -1.0,
  "sfxEnabled": false,
  "sfxVolumeDb": -9.5,
  "sfxToggles": {
    "keyClick": true,
    "terminalBeep": false,
    "relayTick": true,
    "glitchBurst": true
  },
  "extraMeta": {
    "engine": "ffmpeg",
    "seed": 7
  }
}
''';

    test('defaultSoundJson produces expected Motion Forge audio defaults', () {
      final parsed = SkillConfigParser.parseSoundJson(
        SkillConfigParser.defaultSoundJson(),
      );

      expect(parsed.masterVolume, 0.85);
      expect(parsed.voiceVolumeDb, 0.0);
      expect(parsed.musicTrack, 'assets/audio/music.mp3');
      expect(parsed.musicGainDb, -16.0);
      expect(parsed.duckingDb, -10.0);
      expect(parsed.fadeInSec, 0.25);
      expect(parsed.fadeOutSec, 0.6);
      expect(parsed.targetLufs, -14.0);
      expect(parsed.truePeakDb, -1.5);
      expect(parsed.sfxEnabled, true);
      expect(parsed.sfxVolumeDb, -6.0);
      expect(parsed.sfxToggles, {
        'keyClick': true,
        'terminalBeep': true,
        'relayTick': true,
        'glitchBurst': false,
      });
    });

    test('parseSoundJson and serializeSoundJson preserve extra keys', () {
      final parsed = SkillConfigParser.parseSoundJson(sampleSoundJson);
      expect(parsed.masterVolume, 0.9);
      expect(parsed.voiceVolumeDb, 1.5);
      expect(parsed.musicTrack, 'assets/audio/synth.mp3');
      expect(parsed.musicGainDb, -18.5);
      expect(parsed.duckingDb, -12.0);
      expect(parsed.fadeInSec, 0.4);
      expect(parsed.fadeOutSec, 0.8);
      expect(parsed.targetLufs, -16.0);
      expect(parsed.truePeakDb, -1.0);
      expect(parsed.sfxEnabled, false);
      expect(parsed.sfxVolumeDb, -9.5);
      expect(parsed.sfxToggles['terminalBeep'], false);
      expect(parsed.sfxToggles['glitchBurst'], true);
      expect(parsed.extra, {
        'extraMeta': {'engine': 'ffmpeg', 'seed': 7},
      });

      final updated = parsed.copyWith(
        masterVolume: 0.75,
        voiceVolumeDb: -1.0,
        musicTrack: 'assets/audio/ambient.mp3',
        sfxEnabled: true,
        sfxToggles: {
          ...parsed.sfxToggles,
          'terminalBeep': true,
        },
      );

      final out = SkillConfigParser.serializeSoundJson(updated);
      final decoded = jsonDecode(out) as Map<String, dynamic>;
      expect(decoded['extraMeta'], {'engine': 'ffmpeg', 'seed': 7});

      final reparsed = SkillConfigParser.parseSoundJson(out);
      expect(reparsed.masterVolume, 0.75);
      expect(reparsed.voiceVolumeDb, -1.0);
      expect(reparsed.musicTrack, 'assets/audio/ambient.mp3');
      expect(reparsed.sfxEnabled, true);
      expect(reparsed.sfxToggles['terminalBeep'], true);
      expect(reparsed.sfxToggles['glitchBurst'], true);
    });
  });
}
