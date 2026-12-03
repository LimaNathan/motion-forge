import 'dart:convert';

import 'package:flutter/foundation.dart';

/// Color preset definition for Motion Forge themes.
@immutable
class ForgePalettePreset {
  const ForgePalettePreset({
    required this.id,
    required this.label,
    required this.background,
    required this.foreground,
    required this.accent,
    required this.error,
  });

  final String id;
  final String label;
  final String background;
  final String foreground;
  final String accent;
  final String error;
}

/// Visual configuration contract for `motion-forge.theme.json`.
@immutable
class ForgeThemeConfig {
  const ForgeThemeConfig({
    this.palette = 'fosforo',
    this.template = 'benchmark',
    this.format = 'vertical',
    this.headingFont = 'Space Grotesk',
    this.monoFont = 'JetBrains Mono',
    this.background = '#0A0F0A',
    this.foreground = '#D8F5D0',
    this.accent = '#39FF88',
    this.error = '#FF4D4D',
    this.textures = defaultTextures,
    this.motion = defaultMotion,
    this.preview = defaultPreview,
    this.extra = const {},
  });

  static const List<String> supportedPalettes = [
    'fosforo',
    'ambar',
    'papel-tecnico',
    'ciano',
    'acido',
    'fogo-editorial',
    'estudio-claro',
    'monocromo',
  ];

  static const List<String> supportedTemplates = [
    'benchmark',
    'commit',
    'bug-hunt',
    'stack-compare',
    'deploy',
    'custom',
  ];

  static const List<String> supportedFormats = [
    'vertical',
    'horizontal',
    'square',
  ];

  static const List<String> supportedHeadingFonts = [
    'Space Grotesk',
    'Sora',
    'Inter',
    'IBM Plex Sans',
  ];

  static const List<String> supportedMonoFonts = [
    'JetBrains Mono',
    'Fira Code',
    'IBM Plex Mono',
  ];

  static const Map<String, bool> defaultTextures = {
    'dotGrid': true,
    'scanlines': false,
    'filmNoise': true,
    'crtVignette': false,
    'gridPulse': true,
  };

  static const Map<String, dynamic> defaultMotion = {
    'springStiffness': 260,
    'springDamping': 24,
    'snapZoom': true,
    'handheldNoise': false,
  };

  static const Map<String, dynamic> defaultPreview = {
    'width': 720,
    'height': 1280,
    'fps': 24,
    'badge': 'FORGE DRAFT',
  };

  static const Map<String, ForgePalettePreset> presets = {
    'fosforo': ForgePalettePreset(
      id: 'fosforo',
      label: 'Fósforo',
      background: '#0A0F0A',
      foreground: '#D8F5D0',
      accent: '#39FF88',
      error: '#FF4D4D',
    ),
    'ambar': ForgePalettePreset(
      id: 'ambar',
      label: 'Âmbar',
      background: '#120D06',
      foreground: '#F5E6CC',
      accent: '#FFB020',
      error: '#FF4D4D',
    ),
    'papel-tecnico': ForgePalettePreset(
      id: 'papel-tecnico',
      label: 'Papel técnico',
      background: '#F3F1EA',
      foreground: '#141414',
      accent: '#FF5B1F',
      error: '#D92D20',
    ),
    'ciano': ForgePalettePreset(
      id: 'ciano',
      label: 'Ciano',
      background: '#06121A',
      foreground: '#E6F6FF',
      accent: '#22D3EE',
      error: '#FF4D4D',
    ),
    'acido': ForgePalettePreset(
      id: 'acido',
      label: 'Ácido Brutal',
      background: '#5DFF7A',
      foreground: '#061409',
      accent: '#061409',
      error: '#D92D20',
    ),
    'fogo-editorial': ForgePalettePreset(
      id: 'fogo-editorial',
      label: 'Fogo Editorial',
      background: '#2D0501',
      foreground: '#FFF6F0',
      accent: '#F46B2A',
      error: '#FF4D4D',
    ),
    'estudio-claro': ForgePalettePreset(
      id: 'estudio-claro',
      label: 'Estúdio Claro',
      background: '#D8DBE2',
      foreground: '#111217',
      accent: '#6C63FF',
      error: '#E53935',
    ),
    'monocromo': ForgePalettePreset(
      id: 'monocromo',
      label: 'Monocromo 1-Bit',
      background: '#050507',
      foreground: '#FFFFFF',
      accent: '#00FF90',
      error: '#FF4D4D',
    ),
  };

  final String palette;
  final String template;
  final String format;
  final String headingFont;
  final String monoFont;
  final String background;
  final String foreground;
  final String accent;
  final String error;
  final Map<String, bool> textures;
  final Map<String, dynamic> motion;
  final Map<String, dynamic> preview;
  final Map<String, dynamic> extra;

  ForgeThemeConfig copyWith({
    String? palette,
    String? template,
    String? format,
    String? headingFont,
    String? monoFont,
    String? background,
    String? foreground,
    String? accent,
    String? error,
    Map<String, bool>? textures,
    Map<String, dynamic>? motion,
    Map<String, dynamic>? preview,
    Map<String, dynamic>? extra,
  }) {
    return ForgeThemeConfig(
      palette: palette ?? this.palette,
      template: template ?? this.template,
      format: format ?? this.format,
      headingFont: headingFont ?? this.headingFont,
      monoFont: monoFont ?? this.monoFont,
      background: background ?? this.background,
      foreground: foreground ?? this.foreground,
      accent: accent ?? this.accent,
      error: error ?? this.error,
      textures: textures ?? this.textures,
      motion: motion ?? this.motion,
      preview: preview ?? this.preview,
      extra: extra ?? this.extra,
    );
  }

  /// Returns a copy with colors updated from [presets[presetId]] if found.
  ForgeThemeConfig applyPalettePreset(String presetId) {
    final preset = presets[presetId];
    if (preset == null) return copyWith(palette: presetId);
    return copyWith(
      palette: preset.id,
      background: preset.background,
      foreground: preset.foreground,
      accent: preset.accent,
      error: preset.error,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ForgeThemeConfig &&
        other.palette == palette &&
        other.template == template &&
        other.format == format &&
        other.headingFont == headingFont &&
        other.monoFont == monoFont &&
        other.background == background &&
        other.foreground == foreground &&
        other.accent == accent &&
        other.error == error &&
        mapEquals(other.textures, textures) &&
        mapEquals(other.motion, motion) &&
        mapEquals(other.preview, preview) &&
        mapEquals(other.extra, extra);
  }

  @override
  int get hashCode => Object.hash(
        palette,
        template,
        format,
        headingFont,
        monoFont,
        background,
        foreground,
        accent,
        error,
        Object.hashAllUnordered(
          textures.entries.map((e) => Object.hash(e.key, e.value)),
        ),
        Object.hashAllUnordered(
          motion.entries.map((e) => Object.hash(e.key, e.value)),
        ),
        Object.hashAllUnordered(
          preview.entries.map((e) => Object.hash(e.key, e.value)),
        ),
        Object.hashAllUnordered(
          extra.entries.map((e) => Object.hash(e.key, e.value)),
        ),
      );
}

/// Sound mixing and SFX contract for `motion-forge.sound.json`.
@immutable
class ForgeSoundConfig {
  const ForgeSoundConfig({
    this.masterVolume = 0.85,
    this.voiceVolumeDb = 0.0,
    this.musicTrack = 'assets/audio/music.mp3',
    this.musicGainDb = -16.0,
    this.duckingDb = -10.0,
    this.fadeInSec = 0.25,
    this.fadeOutSec = 0.6,
    this.targetLufs = -14.0,
    this.truePeakDb = -1.5,
    this.sfxEnabled = true,
    this.sfxVolumeDb = -6.0,
    this.sfxToggles = defaultSfxToggles,
    this.extra = const {},
  });

  static const Map<String, bool> defaultSfxToggles = {
    'keyClick': true,
    'terminalBeep': true,
    'relayTick': true,
    'glitchBurst': false,
  };

  final double masterVolume;
  final double voiceVolumeDb;
  final String musicTrack;
  final double musicGainDb;
  final double duckingDb;
  final double fadeInSec;
  final double fadeOutSec;
  final double targetLufs;
  final double truePeakDb;
  final bool sfxEnabled;
  final double sfxVolumeDb;
  final Map<String, bool> sfxToggles;
  final Map<String, dynamic> extra;

  ForgeSoundConfig copyWith({
    double? masterVolume,
    double? voiceVolumeDb,
    String? musicTrack,
    double? musicGainDb,
    double? duckingDb,
    double? fadeInSec,
    double? fadeOutSec,
    double? targetLufs,
    double? truePeakDb,
    bool? sfxEnabled,
    double? sfxVolumeDb,
    Map<String, bool>? sfxToggles,
    Map<String, dynamic>? extra,
  }) {
    return ForgeSoundConfig(
      masterVolume: masterVolume ?? this.masterVolume,
      voiceVolumeDb: voiceVolumeDb ?? this.voiceVolumeDb,
      musicTrack: musicTrack ?? this.musicTrack,
      musicGainDb: musicGainDb ?? this.musicGainDb,
      duckingDb: duckingDb ?? this.duckingDb,
      fadeInSec: fadeInSec ?? this.fadeInSec,
      fadeOutSec: fadeOutSec ?? this.fadeOutSec,
      targetLufs: targetLufs ?? this.targetLufs,
      truePeakDb: truePeakDb ?? this.truePeakDb,
      sfxEnabled: sfxEnabled ?? this.sfxEnabled,
      sfxVolumeDb: sfxVolumeDb ?? this.sfxVolumeDb,
      sfxToggles: sfxToggles ?? this.sfxToggles,
      extra: extra ?? this.extra,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ForgeSoundConfig &&
        other.masterVolume == masterVolume &&
        other.voiceVolumeDb == voiceVolumeDb &&
        other.musicTrack == musicTrack &&
        other.musicGainDb == musicGainDb &&
        other.duckingDb == duckingDb &&
        other.fadeInSec == fadeInSec &&
        other.fadeOutSec == fadeOutSec &&
        other.targetLufs == targetLufs &&
        other.truePeakDb == truePeakDb &&
        other.sfxEnabled == sfxEnabled &&
        other.sfxVolumeDb == sfxVolumeDb &&
        mapEquals(other.sfxToggles, sfxToggles) &&
        mapEquals(other.extra, extra);
  }

  @override
  int get hashCode => Object.hash(
        masterVolume,
        voiceVolumeDb,
        musicTrack,
        musicGainDb,
        duckingDb,
        fadeInSec,
        fadeOutSec,
        targetLufs,
        truePeakDb,
        sfxEnabled,
        sfxVolumeDb,
        Object.hashAllUnordered(
          sfxToggles.entries.map((e) => Object.hash(e.key, e.value)),
        ),
        Object.hashAllUnordered(
          extra.entries.map((e) => Object.hash(e.key, e.value)),
        ),
      );
}

/// Non-destructive JSON parsers and serializers for Motion Forge configuration
/// contracts (`motion-forge.theme.json` and `motion-forge.sound.json`).
abstract final class SkillConfigParser {
  static const JsonEncoder _prettyEncoder = JsonEncoder.withIndent('  ');

  static const Set<String> _knownThemeKeys = {
    'palette',
    'template',
    'format',
    'headingFont',
    'monoFont',
    'background',
    'foreground',
    'accent',
    'error',
    'textures',
    'motion',
    'preview',
  };

  static const Set<String> _knownSoundKeys = {
    'masterVolume',
    'voiceVolumeDb',
    'musicTrack',
    'musicGainDb',
    'duckingDb',
    'fadeInSec',
    'fadeOutSec',
    'targetLufs',
    'truePeakDb',
    'sfxEnabled',
    'sfxVolumeDb',
    'sfxToggles',
  };

  /// Parses `motion-forge.theme.json` into a [ForgeThemeConfig].
  static ForgeThemeConfig parseThemeJson(String content) {
    final decoded = jsonDecode(content);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('theme JSON must be a JSON object');
    }

    final paletteRaw = _asString(decoded['palette']);
    final palette = ForgeThemeConfig.supportedPalettes.contains(paletteRaw)
        ? paletteRaw!
        : 'fosforo';
    final preset = ForgeThemeConfig.presets[palette]!;

    final templateRaw = _asString(decoded['template']);
    final template = ForgeThemeConfig.supportedTemplates.contains(templateRaw)
        ? templateRaw!
        : 'benchmark';

    final formatRaw = _asString(decoded['format']);
    final format = ForgeThemeConfig.supportedFormats.contains(formatRaw)
        ? formatRaw!
        : 'vertical';

    final textures = Map<String, bool>.from(ForgeThemeConfig.defaultTextures);
    final rawTextures = _asMap(decoded['textures']);
    if (rawTextures != null) {
      for (final entry in rawTextures.entries) {
        if (entry.value is bool) {
          textures[entry.key] = entry.value as bool;
        }
      }
    }

    final motion = Map<String, dynamic>.from(ForgeThemeConfig.defaultMotion);
    final rawMotion = _asMap(decoded['motion']);
    if (rawMotion != null) {
      motion.addAll(rawMotion);
    }

    final preview = Map<String, dynamic>.from(ForgeThemeConfig.defaultPreview);
    final rawPreview = _asMap(decoded['preview']);
    if (rawPreview != null) {
      preview.addAll(rawPreview);
    }

    final extra = <String, dynamic>{};
    for (final entry in decoded.entries) {
      if (!_knownThemeKeys.contains(entry.key)) {
        extra[entry.key] = entry.value;
      }
    }

    return ForgeThemeConfig(
      palette: palette,
      template: template,
      format: format,
      headingFont: _asString(decoded['headingFont']) ?? 'Space Grotesk',
      monoFont: _asString(decoded['monoFont']) ?? 'JetBrains Mono',
      background: _asString(decoded['background']) ?? preset.background,
      foreground: _asString(decoded['foreground']) ?? preset.foreground,
      accent: _asString(decoded['accent']) ?? preset.accent,
      error: _asString(decoded['error']) ?? preset.error,
      textures: Map<String, bool>.unmodifiable(textures),
      motion: Map<String, dynamic>.unmodifiable(motion),
      preview: Map<String, dynamic>.unmodifiable(preview),
      extra: Map<String, dynamic>.unmodifiable(extra),
    );
  }

  /// Serializes [config] to formatted `motion-forge.theme.json`, preserving
  /// any unknown root keys captured in [ForgeThemeConfig.extra].
  static String serializeThemeJson(ForgeThemeConfig config) {
    final output = <String, dynamic>{
      ...config.extra,
      'palette': config.palette,
      'template': config.template,
      'format': config.format,
      'headingFont': config.headingFont,
      'monoFont': config.monoFont,
      'background': config.background,
      'foreground': config.foreground,
      'accent': config.accent,
      'error': config.error,
      'textures': {
        ...ForgeThemeConfig.defaultTextures,
        ...config.textures,
      },
      'motion': {
        ...ForgeThemeConfig.defaultMotion,
        ...config.motion,
      },
      'preview': {
        ...ForgeThemeConfig.defaultPreview,
        ...config.preview,
      },
    };
    return '${_prettyEncoder.convert(output)}\n';
  }

  /// Returns a ready-to-use default `motion-forge.theme.json` document.
  static String defaultThemeJson() {
    return serializeThemeJson(const ForgeThemeConfig());
  }

  /// Parses `motion-forge.sound.json` into a [ForgeSoundConfig].
  static ForgeSoundConfig parseSoundJson(String content) {
    final decoded = jsonDecode(content);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('sound JSON must be a JSON object');
    }

    final sfxToggles =
        Map<String, bool>.from(ForgeSoundConfig.defaultSfxToggles);
    final rawToggles = _asMap(decoded['sfxToggles']);
    if (rawToggles != null) {
      for (final entry in rawToggles.entries) {
        if (entry.value is bool) {
          sfxToggles[entry.key] = entry.value as bool;
        }
      }
    }

    final extra = <String, dynamic>{};
    for (final entry in decoded.entries) {
      if (!_knownSoundKeys.contains(entry.key)) {
        extra[entry.key] = entry.value;
      }
    }

    return ForgeSoundConfig(
      masterVolume:
          (_asDouble(decoded['masterVolume']) ?? 0.85).clamp(0.0, 1.0),
      voiceVolumeDb: _asDouble(decoded['voiceVolumeDb']) ?? 0.0,
      musicTrack:
          _asString(decoded['musicTrack']) ?? 'assets/audio/music.mp3',
      musicGainDb: _asDouble(decoded['musicGainDb']) ?? -16.0,
      duckingDb: _asDouble(decoded['duckingDb']) ?? -10.0,
      fadeInSec: _asDouble(decoded['fadeInSec']) ?? 0.25,
      fadeOutSec: _asDouble(decoded['fadeOutSec']) ?? 0.6,
      targetLufs: _asDouble(decoded['targetLufs']) ?? -14.0,
      truePeakDb: _asDouble(decoded['truePeakDb']) ?? -1.5,
      sfxEnabled: _asBool(decoded['sfxEnabled']) ?? true,
      sfxVolumeDb: _asDouble(decoded['sfxVolumeDb']) ?? -6.0,
      sfxToggles: Map<String, bool>.unmodifiable(sfxToggles),
      extra: Map<String, dynamic>.unmodifiable(extra),
    );
  }

  /// Serializes [config] to formatted `motion-forge.sound.json`, preserving
  /// any unknown root keys captured in [ForgeSoundConfig.extra].
  static String serializeSoundJson(ForgeSoundConfig config) {
    final output = <String, dynamic>{
      ...config.extra,
      'masterVolume': _cleanJsonNumber(config.masterVolume.clamp(0.0, 1.0)),
      'voiceVolumeDb': _cleanJsonNumber(config.voiceVolumeDb),
      'musicTrack': config.musicTrack,
      'musicGainDb': _cleanJsonNumber(config.musicGainDb),
      'duckingDb': _cleanJsonNumber(config.duckingDb),
      'fadeInSec': _cleanJsonNumber(config.fadeInSec),
      'fadeOutSec': _cleanJsonNumber(config.fadeOutSec),
      'targetLufs': _cleanJsonNumber(config.targetLufs),
      'truePeakDb': _cleanJsonNumber(config.truePeakDb),
      'sfxEnabled': config.sfxEnabled,
      'sfxVolumeDb': _cleanJsonNumber(config.sfxVolumeDb),
      'sfxToggles': {
        ...ForgeSoundConfig.defaultSfxToggles,
        ...config.sfxToggles,
      },
    };
    return '${_prettyEncoder.convert(output)}\n';
  }

  /// Returns a ready-to-use default `motion-forge.sound.json` document.
  static String defaultSoundJson() {
    return serializeSoundJson(const ForgeSoundConfig());
  }

  static Map<String, dynamic>? _asMap(Object? value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return Map<String, dynamic>.from(value);
    return null;
  }

  static String? _asString(Object? value) {
    if (value is String && value.trim().isNotEmpty) return value.trim();
    return null;
  }

  static double? _asDouble(Object? value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value.trim());
    return null;
  }

  static bool? _asBool(Object? value) {
    if (value is bool) return value;
    return null;
  }

  static num _cleanJsonNumber(double value) {
    if (value == value.roundToDouble()) return value.toInt();
    return double.parse(value.toStringAsFixed(4));
  }
}
