import 'package:flutter/foundation.dart';

/// Resolved files, scene configuration, and voiceover assets for a single
/// delivery folder (root `'Principal'` or a delivery subfolder such as `'16x9'`).
@immutable
class DeliveryContext {
  const DeliveryContext({
    required this.id,
    required this.label,
    required this.directoryPath,
    this.aspectRatioLabel,
    this.sceneConfigPath,
    this.themeConfigPath,
    this.soundConfigPath,
    this.voiceAudioPath,
    this.voiceTimestampsPath,
    this.voiceScriptPath,
  });

  final String id;
  final String label;
  final String directoryPath;
  final String? aspectRatioLabel;
  final String? sceneConfigPath;
  final String? themeConfigPath;
  final String? soundConfigPath;
  final String? voiceAudioPath;
  final String? voiceTimestampsPath;
  final String? voiceScriptPath;

  DeliveryContext copyWith({
    String? id,
    String? label,
    String? directoryPath,
    String? aspectRatioLabel,
    bool clearAspectRatioLabel = false,
    String? sceneConfigPath,
    bool clearSceneConfigPath = false,
    String? themeConfigPath,
    bool clearThemeConfigPath = false,
    String? soundConfigPath,
    bool clearSoundConfigPath = false,
    String? voiceAudioPath,
    bool clearVoiceAudioPath = false,
    String? voiceTimestampsPath,
    bool clearVoiceTimestampsPath = false,
    String? voiceScriptPath,
    bool clearVoiceScriptPath = false,
  }) {
    return DeliveryContext(
      id: id ?? this.id,
      label: label ?? this.label,
      directoryPath: directoryPath ?? this.directoryPath,
      aspectRatioLabel: clearAspectRatioLabel
          ? null
          : (aspectRatioLabel ?? this.aspectRatioLabel),
      sceneConfigPath: clearSceneConfigPath
          ? null
          : (sceneConfigPath ?? this.sceneConfigPath),
      themeConfigPath: clearThemeConfigPath
          ? null
          : (themeConfigPath ?? this.themeConfigPath),
      soundConfigPath: clearSoundConfigPath
          ? null
          : (soundConfigPath ?? this.soundConfigPath),
      voiceAudioPath:
          clearVoiceAudioPath ? null : (voiceAudioPath ?? this.voiceAudioPath),
      voiceTimestampsPath: clearVoiceTimestampsPath
          ? null
          : (voiceTimestampsPath ?? this.voiceTimestampsPath),
      voiceScriptPath: clearVoiceScriptPath
          ? null
          : (voiceScriptPath ?? this.voiceScriptPath),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is DeliveryContext &&
        other.id == id &&
        other.label == label &&
        other.directoryPath == directoryPath &&
        other.aspectRatioLabel == aspectRatioLabel &&
        other.sceneConfigPath == sceneConfigPath &&
        other.themeConfigPath == themeConfigPath &&
        other.soundConfigPath == soundConfigPath &&
        other.voiceAudioPath == voiceAudioPath &&
        other.voiceTimestampsPath == voiceTimestampsPath &&
        other.voiceScriptPath == voiceScriptPath;
  }

  @override
  int get hashCode => Object.hash(
        id,
        label,
        directoryPath,
        aspectRatioLabel,
        sceneConfigPath,
        themeConfigPath,
        soundConfigPath,
        voiceAudioPath,
        voiceTimestampsPath,
        voiceScriptPath,
      );
}
