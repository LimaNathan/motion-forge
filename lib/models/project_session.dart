import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import 'delivery_context.dart';
import 'harness_info.dart';
import 'media_item.dart';
import 'voice_preferences.dart';

/// Right-hand studio panel tabs for a project session.
enum StudioTab { briefing, canvas, results }

/// Immutable state for an open Motion Forge project session.
@immutable
class ProjectSession {
  const ProjectSession({
    required this.id,
    required this.name,
    required this.projectPath,
    required this.harness,
    this.activeTab = StudioTab.canvas,
    this.hasUnreadSceneUpdate = false,
    this.mediaItems = const [],
    this.selectedMediaId,
    this._sceneConfigPath,
    this._themeConfigPath,
    this._soundConfigPath,
    this.briefingFilePath,
    this.deliveries = const [],
    this.favoriteMediaIds = const {},
    this.commandHistory = const [],
    this.voicePreferences = const VoicePreferences(),
  });

  final String id;
  final String name;
  final String projectPath;
  final HarnessInfo harness;
  final StudioTab activeTab;
  final bool hasUnreadSceneUpdate;
  final List<MediaItem> mediaItems;
  final String? selectedMediaId;
  final String? _sceneConfigPath;
  final String? _themeConfigPath;
  final String? _soundConfigPath;
  final String? briefingFilePath;
  final List<DeliveryContext> deliveries;
  final Set<String> favoriteMediaIds;
  final List<String> commandHistory;
  final VoicePreferences voicePreferences;

  /// Active delivery context based on the currently selected media or available project signals.
  DeliveryContext? get activeDelivery {
    if (deliveries.isEmpty) return null;
    final selected = selectedMedia;
    if (selected != null && selected.deliveryPath.isNotEmpty) {
      final targetPath = _normalizePath(selected.deliveryPath);
      for (final delivery in deliveries) {
        if (_normalizePath(delivery.directoryPath) == targetPath) {
          return delivery;
        }
      }
    }
    if (selected != null) {
      for (final delivery in deliveries) {
        if (delivery.label == selected.deliveryGroup) {
          return delivery;
        }
      }
    }
    for (final delivery in deliveries) {
      if (delivery.sceneConfigPath != null ||
          delivery.themeConfigPath != null ||
          delivery.voiceAudioPath != null ||
          delivery.soundConfigPath != null) {
        return delivery;
      }
    }
    return deliveries.first;
  }

  /// Active `motion-forge.scene.json` path for the active delivery or session fallback.
  String? get sceneConfigPath =>
      activeDelivery?.sceneConfigPath ?? _sceneConfigPath;

  /// Active `motion-forge.theme.json` path for the active delivery or session fallback.
  String? get themeConfigPath =>
      activeDelivery?.themeConfigPath ?? _themeConfigPath;

  /// Active `motion-forge.sound.json` path for the active delivery or session fallback.
  String? get soundConfigPath =>
      activeDelivery?.soundConfigPath ?? _soundConfigPath;

  /// Ordered, deduplicated list of delivery groups present in [mediaItems],
  /// placing `'Principal'` first if present.
  List<String> get deliveryGroups {
    if (mediaItems.isEmpty) return const [];
    final groups = <String>{};
    for (final item in mediaItems) {
      groups.add(item.deliveryGroup);
    }
    final hasPrincipal = groups.remove('Principal');
    final sorted = groups.toList()
      ..sort((a, b) {
        final cmp = a.toLowerCase().compareTo(b.toLowerCase());
        return cmp != 0 ? cmp : a.compareTo(b);
      });
    return hasPrincipal ? ['Principal', ...sorted] : sorted;
  }

  /// Currently selected media item, falling back to the newest item if unset.
  MediaItem? get selectedMedia {
    if (mediaItems.isEmpty) return null;
    if (selectedMediaId != null) {
      for (final item in mediaItems) {
        if (item.id == selectedMediaId) return item;
      }
    }
    return mediaItems.first;
  }

  ProjectSession copyWith({
    String? id,
    String? name,
    String? projectPath,
    HarnessInfo? harness,
    StudioTab? activeTab,
    bool? hasUnreadSceneUpdate,
    List<MediaItem>? mediaItems,
    String? selectedMediaId,
    bool clearSelectedMediaId = false,
    String? sceneConfigPath,
    bool clearSceneConfigPath = false,
    String? themeConfigPath,
    bool clearThemeConfigPath = false,
    String? soundConfigPath,
    bool clearSoundConfigPath = false,
    String? briefingFilePath,
    bool clearBriefingFilePath = false,
    List<DeliveryContext>? deliveries,
    Set<String>? favoriteMediaIds,
    List<String>? commandHistory,
    VoicePreferences? voicePreferences,
  }) {
    return ProjectSession(
      id: id ?? this.id,
      name: name ?? this.name,
      projectPath: projectPath ?? this.projectPath,
      harness: harness ?? this.harness,
      activeTab: activeTab ?? this.activeTab,
      hasUnreadSceneUpdate: hasUnreadSceneUpdate ?? this.hasUnreadSceneUpdate,
      mediaItems: mediaItems ?? this.mediaItems,
      selectedMediaId: clearSelectedMediaId
          ? null
          : (selectedMediaId ?? this.selectedMediaId),
      sceneConfigPath: clearSceneConfigPath
          ? null
          : (sceneConfigPath ?? _sceneConfigPath),
      themeConfigPath: clearThemeConfigPath
          ? null
          : (themeConfigPath ?? _themeConfigPath),
      soundConfigPath: clearSoundConfigPath
          ? null
          : (soundConfigPath ?? _soundConfigPath),
      briefingFilePath: clearBriefingFilePath
          ? null
          : (briefingFilePath ?? this.briefingFilePath),
      deliveries: deliveries ?? this.deliveries,
      favoriteMediaIds: favoriteMediaIds ?? this.favoriteMediaIds,
      commandHistory: commandHistory ?? this.commandHistory,
      voicePreferences: voicePreferences ?? this.voicePreferences,
    );
  }

  static String _normalizePath(String rawPath) {
    final normalized = p.normalize(rawPath).replaceAll('\\', '/').toLowerCase();
    if (normalized.length > 1 && normalized.endsWith('/')) {
      return normalized.substring(0, normalized.length - 1);
    }
    return normalized;
  }
}
