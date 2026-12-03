import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../models/delivery_context.dart';
import '../models/media_item.dart';

/// Point-in-time filesystem state of a Motion Forge project directory.
@immutable
class ProjectSnapshot {
  const ProjectSnapshot({
    this.deliveries = const [],
    this.mediaItems = const [],
    this.sceneConfigPath,
    this.themeConfigPath,
    this.soundConfigPath,
    this.briefingFilePath,
  });

  final List<DeliveryContext> deliveries;
  final List<MediaItem> mediaItems;
  final String? sceneConfigPath;
  final String? themeConfigPath;
  final String? soundConfigPath;
  final String? briefingFilePath;
}

class _VoiceAssets {
  const _VoiceAssets({
    this.audioPath,
    this.timestampsPath,
    this.scriptPath,
  });

  final String? audioPath;
  final String? timestampsPath;
  final String? scriptPath;
}

class _DeliveryTarget {
  const _DeliveryTarget({
    required this.id,
    required this.label,
    required this.directory,
    required this.isRoot,
    this.folderName,
  });

  final String id;
  final String label;
  final Directory directory;
  final bool isRoot;
  final String? folderName;
}

/// Watches a Motion Forge project directory and emits debounced [ProjectSnapshot]s.
class ProjectWatcherService {
  ProjectWatcherService(
    this.projectPath, {
    this.debounce = const Duration(milliseconds: 300),
  });

  final String projectPath;
  final Duration debounce;

  final StreamController<ProjectSnapshot> _controller =
      StreamController<ProjectSnapshot>.broadcast();

  StreamSubscription<FileSystemEvent>? _watchSubscription;
  Timer? _debounceTimer;
  bool _disposed = false;

  static const Set<String> _ignoredDeliveryDirs = {
    'out',
    'assets',
    'node_modules',
    'build',
    'references',
  };

  static const Set<String> _videoExtensions = {'.mp4', '.mov', '.webm'};
  static const Set<String> _audioExtensions = {'.mp3', '.wav', '.m4a'};

  /// Formats a delivery subfolder name into a user-friendly group label.
  static String formatDeliveryLabel(String folderName) {
    final trimmed = folderName.trim();
    if (trimmed.isEmpty || trimmed == '.') return 'Principal';

    final parts = trimmed
        .split(RegExp(r'[-_\s/\\]+'))
        .where((part) => part.isNotEmpty)
        .map((part) {
      if (part.length == 1) return part.toUpperCase();
      return '${part[0].toUpperCase()}${part.substring(1)}';
    }).toList();

    if (parts.isEmpty) return 'Principal';
    return parts.join(' ');
  }

  /// Infers `'16:9'`, `'9:16'`, or `'1:1'` aspect ratio for a video from
  /// `motion-forge.theme.json` (`format`) or folder/file keywords.
  static String? inferAspectRatio({
    String? folderName,
    String? fileName,
    String? themeContent,
  }) {
    if (themeContent != null && themeContent.trim().isNotEmpty) {
      final fromJson = _extractFormatFromThemeJson(themeContent);
      if (fromJson != null) return fromJson;

      final match = RegExp(
        r'''['"]?format['"]?\s*[:=]\s*['"](horizontal|vertical|square)['"]''',
        caseSensitive: false,
      ).firstMatch(themeContent);
      if (match != null) {
        final mapped = _mapFormatToAspect(match.group(1)!);
        if (mapped != null) return mapped;
      }
    }

    return _matchAspectKeywords(fileName) ?? _matchAspectKeywords(folderName);
  }

  static String? _extractFormatFromThemeJson(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final format = decoded['format'];
        if (format is String) {
          return _mapFormatToAspect(format);
        }
      }
    } catch (_) {}
    return null;
  }

  static String? _mapFormatToAspect(String rawFormat) {
    switch (rawFormat.trim().toLowerCase()) {
      case 'horizontal':
        return '16:9';
      case 'vertical':
        return '9:16';
      case 'square':
        return '1:1';
      default:
        return null;
    }
  }

  static String? _matchAspectKeywords(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    final lower = raw.toLowerCase();

    const horizontalKeywords = [
      'horizontal',
      '16x9',
      '16-9',
      '16_9',
      'landscape',
    ];
    for (final kw in horizontalKeywords) {
      if (lower.contains(kw)) return '16:9';
    }

    const verticalKeywords = [
      'vertical',
      '9x16',
      '9-16',
      '9_16',
      'reels',
      'stories',
      'shorts',
    ];
    for (final kw in verticalKeywords) {
      if (lower.contains(kw)) return '9:16';
    }

    const squareKeywords = [
      'square',
      'quadrado',
      '1x1',
      '1-1',
      '1_1',
    ];
    for (final kw in squareKeywords) {
      if (lower.contains(kw)) return '1:1';
    }

    return null;
  }

  Stream<ProjectSnapshot> get stream => _controller.stream;

  /// Performs an initial scan and starts watching [projectPath] recursively.
  Future<ProjectSnapshot> start() async {
    final initial = await scanOnce();
    if (!_disposed && !_controller.isClosed) {
      _controller.add(initial);
    }

    final dir = Directory(projectPath);
    if (!_disposed && await dir.exists()) {
      _watchSubscription = dir.watch(recursive: true).listen(
        (event) {
          if (_isIgnoredWatchEvent(event)) return;
          _scheduleScan();
        },
        onError: (_) {},
      );
    }

    return initial;
  }

  bool _isIgnoredWatchEvent(FileSystemEvent event) {
    final relative = p.relative(event.path, from: projectPath);
    final segments = p.split(relative);
    return segments.any((segment) => segment.toLowerCase() == '.motion-forge');
  }

  /// Triggers an immediate scan and emits the updated snapshot on [stream].
  Future<ProjectSnapshot> refresh() async {
    final snapshot = await scanOnce();
    if (!_disposed && !_controller.isClosed) {
      _controller.add(snapshot);
    }
    return snapshot;
  }

  void _scheduleScan() {
    if (_disposed) return;
    _debounceTimer?.cancel();
    _debounceTimer = Timer(debounce, () async {
      if (_disposed) return;
      final snapshot = await scanOnce();
      if (!_disposed && !_controller.isClosed) {
        _controller.add(snapshot);
      }
    });
  }

  /// Scans [projectPath] once and builds a [ProjectSnapshot].
  Future<ProjectSnapshot> scanOnce() async {
    final rootDir = Directory(projectPath);
    if (!await rootDir.exists()) {
      return const ProjectSnapshot();
    }

    final targets = await _discoverDeliveryTargets(rootDir);

    final mediaItems = <MediaItem>[];
    final seenMediaKeys = <String>{};
    final deliveries = <DeliveryContext>[];
    String? rootScenePath;
    String? rootThemePath;
    String? rootSoundPath;

    for (final target in targets) {
      final sceneConfigPath = await _findExistingFile(
        p.join(target.directory.path, 'motion-forge.scene.json'),
      );
      final themeConfigPath = await _findExistingFile(
        p.join(target.directory.path, 'motion-forge.theme.json'),
      );
      final soundConfigPath = await _findExistingFile(
        p.join(target.directory.path, 'motion-forge.sound.json'),
      );
      if (target.isRoot) {
        rootScenePath = sceneConfigPath;
        rootThemePath = themeConfigPath;
        rootSoundPath = soundConfigPath;
      }

      String? themeContent;
      if (themeConfigPath != null) {
        try {
          themeContent = await File(themeConfigPath).readAsString();
        } catch (_) {}
      }

      final dirMedia = await _scanMediaItemsInDirectory(
        target,
        themeContent: themeContent,
      );
      for (final item in dirMedia) {
        final dedupKey = Platform.isWindows ? item.id.toLowerCase() : item.id;
        if (seenMediaKeys.add(dedupKey)) {
          mediaItems.add(item);
        }
      }

      final voiceAssets = await _resolveVoiceAssets(target.directory);

      final hasSignal = sceneConfigPath != null ||
          themeConfigPath != null ||
          soundConfigPath != null ||
          voiceAssets.audioPath != null ||
          dirMedia.isNotEmpty;
      if (hasSignal) {
        deliveries.add(
          DeliveryContext(
            id: target.id,
            label: target.label,
            directoryPath: p.normalize(target.directory.path),
            aspectRatioLabel: inferAspectRatio(
              folderName: target.folderName,
              themeContent: themeContent,
            ),
            sceneConfigPath: sceneConfigPath,
            themeConfigPath: themeConfigPath,
            soundConfigPath: soundConfigPath,
            voiceAudioPath: voiceAssets.audioPath,
            voiceTimestampsPath: voiceAssets.timestampsPath,
            voiceScriptPath: voiceAssets.scriptPath,
          ),
        );
      }
    }

    mediaItems.sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));

    final briefingFilePath =
        await _findExistingFile(p.join(projectPath, 'briefing.md'));

    String? fallbackScenePath;
    String? fallbackThemePath;
    String? fallbackSoundPath;
    for (final delivery in deliveries) {
      fallbackScenePath ??= delivery.sceneConfigPath;
      fallbackThemePath ??= delivery.themeConfigPath;
      fallbackSoundPath ??= delivery.soundConfigPath;
    }

    return ProjectSnapshot(
      deliveries: deliveries,
      mediaItems: mediaItems,
      sceneConfigPath: rootScenePath ?? fallbackScenePath,
      themeConfigPath: rootThemePath ?? fallbackThemePath,
      soundConfigPath: rootSoundPath ?? fallbackSoundPath,
      briefingFilePath: briefingFilePath,
    );
  }

  Future<List<_DeliveryTarget>> _discoverDeliveryTargets(
    Directory rootDir,
  ) async {
    final targets = <_DeliveryTarget>[
      _DeliveryTarget(
        id: 'root',
        label: 'Principal',
        directory: rootDir,
        isRoot: true,
      ),
    ];

    final subTargets = <_DeliveryTarget>[];
    await for (final entity in rootDir.list(recursive: false, followLinks: false)) {
      if (entity is! Directory) continue;
      final name = p.basename(entity.path);
      if (_shouldIgnoreDirectory(name)) continue;

      if (name.toLowerCase() == 'videos') {
        await for (final nested
            in entity.list(recursive: false, followLinks: false)) {
          if (nested is! Directory) continue;
          final nestedName = p.basename(nested.path);
          if (_shouldIgnoreDirectory(nestedName)) continue;
          final relId =
              p.relative(nested.path, from: projectPath).replaceAll('\\', '/');
          subTargets.add(
            _DeliveryTarget(
              id: relId,
              label: formatDeliveryLabel(nestedName),
              directory: nested,
              isRoot: false,
              folderName: nestedName,
            ),
          );
        }
        continue;
      }

      subTargets.add(
        _DeliveryTarget(
          id: name,
          label: formatDeliveryLabel(name),
          directory: entity,
          isRoot: false,
          folderName: name,
        ),
      );
    }

    subTargets.sort(
      (a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()),
    );
    targets.addAll(subTargets);
    return targets;
  }

  bool _shouldIgnoreDirectory(String name) {
    if (name.startsWith('.')) return true;
    return _ignoredDeliveryDirs.contains(name.toLowerCase());
  }

  Future<List<MediaItem>> _scanMediaItemsInDirectory(
    _DeliveryTarget target, {
    String? themeContent,
  }) async {
    final items = <MediaItem>[];
    final targetDirs = [
      Directory(p.join(target.directory.path, 'out')),
      Directory(p.join(target.directory.path, 'assets', 'audio')),
    ];

    for (final dir in targetDirs) {
      if (!await dir.exists()) continue;
      await for (final entity in dir.list(recursive: true, followLinks: false)) {
        if (entity is! File) continue;
        final ext = p.extension(entity.path).toLowerCase();
        final MediaKind? kind;
        if (_videoExtensions.contains(ext)) {
          kind = MediaKind.video;
        } else if (_audioExtensions.contains(ext)) {
          kind = MediaKind.audio;
        } else {
          kind = null;
        }
        if (kind == null) continue;

        final stat = await entity.stat();
        final stem = p.basenameWithoutExtension(entity.path);
        final candidateTs = File(
          p.join(p.dirname(entity.path), '${stem}_timestamps.json'),
        );
        final tsPath = await candidateTs.exists() ? candidateTs.path : null;
        final relPath = p.relative(entity.path, from: projectPath);
        final fileName = p.basename(entity.path);

        items.add(
          MediaItem(
            id: p.normalize(entity.path),
            path: entity.path,
            name: fileName,
            label: relPath.replaceAll('\\', '/'),
            kind: kind,
            modifiedAt: stat.modified,
            sizeBytes: stat.size,
            timestampsJsonPath: tsPath,
            deliveryGroup: target.label,
            deliveryPath: target.directory.path,
            aspectRatioLabel: kind == MediaKind.video
                ? inferAspectRatio(
                    folderName: target.folderName,
                    fileName: fileName,
                    themeContent: themeContent,
                  )
                : null,
          ),
        );
      }
    }

    return items;
  }

  Future<_VoiceAssets> _resolveVoiceAssets(Directory deliveryDir) async {
    final audioDir = Directory(p.join(deliveryDir.path, 'assets', 'audio'));
    final scriptPath =
        await _findExistingFile(p.join(audioDir.path, 'roteiro.txt')) ??
            await _findExistingFile(p.join(deliveryDir.path, 'roteiro.txt'));

    if (!await audioDir.exists()) {
      return _VoiceAssets(scriptPath: scriptPath);
    }

    final timestampCandidates = <(File file, DateTime modified)>[];
    final audioFiles = <(File file, DateTime modified)>[];

    await for (final entity
        in audioDir.list(recursive: true, followLinks: false)) {
      if (entity is! File) continue;
      final lowerName = p.basename(entity.path).toLowerCase();
      final ext = p.extension(lowerName);
      if (lowerName.endsWith('_timestamps.json')) {
        final stat = await entity.stat();
        timestampCandidates.add((entity, stat.modified));
      } else if (_audioExtensions.contains(ext)) {
        final stat = await entity.stat();
        audioFiles.add((entity, stat.modified));
      }
    }

    timestampCandidates.sort((a, b) {
      final aIsVo =
          p.basename(a.$1.path).toLowerCase() == 'vo_timestamps.json';
      final bIsVo =
          p.basename(b.$1.path).toLowerCase() == 'vo_timestamps.json';
      if (aIsVo != bIsVo) return aIsVo ? -1 : 1;
      final timeCmp = b.$2.compareTo(a.$2);
      return timeCmp != 0 ? timeCmp : a.$1.path.compareTo(b.$1.path);
    });

    for (final candidate in timestampCandidates) {
      final tsPath = candidate.$1.path;
      final tsName = p.basename(tsPath);
      final stem = tsName.substring(
        0,
        tsName.length - '_timestamps.json'.length,
      );
      final matchedAudio = await _findMatchingAudioForStem(
        p.dirname(tsPath),
        stem,
      );
      if (matchedAudio != null) {
        return _VoiceAssets(
          audioPath: matchedAudio,
          timestampsPath: tsPath,
          scriptPath: scriptPath,
        );
      }
    }

    // No timestamp pair found: fall back to `vo.mp3` / `vo.wav` / `vo*.{mp3,wav,m4a}`.
    audioFiles.sort((a, b) {
      final aName = p.basenameWithoutExtension(a.$1.path).toLowerCase();
      final bName = p.basenameWithoutExtension(b.$1.path).toLowerCase();
      final aExactVo = aName == 'vo';
      final bExactVo = bName == 'vo';
      if (aExactVo != bExactVo) return aExactVo ? -1 : 1;
      final aStartsVo = aName.startsWith('vo');
      final bStartsVo = bName.startsWith('vo');
      if (aStartsVo != bStartsVo) return aStartsVo ? -1 : 1;
      final aExtRank = _audioExtensionRank(p.extension(a.$1.path).toLowerCase());
      final bExtRank = _audioExtensionRank(p.extension(b.$1.path).toLowerCase());
      if (aExtRank != bExtRank) return aExtRank.compareTo(bExtRank);
      return b.$2.compareTo(a.$2);
    });

    for (final entry in audioFiles) {
      final stem = p.basenameWithoutExtension(entry.$1.path).toLowerCase();
      if (stem.startsWith('vo')) {
        final matchingTs = await _findExistingFile(
          p.join(
            p.dirname(entry.$1.path),
            '${p.basenameWithoutExtension(entry.$1.path)}_timestamps.json',
          ),
        );
        return _VoiceAssets(
          audioPath: entry.$1.path,
          timestampsPath: matchingTs,
          scriptPath: scriptPath,
        );
      }
    }

    return _VoiceAssets(
      timestampsPath: timestampCandidates.isNotEmpty
          ? timestampCandidates.first.$1.path
          : null,
      scriptPath: scriptPath,
    );
  }

  Future<String?> _findMatchingAudioForStem(String dirPath, String stem) async {
    for (final ext in const ['.mp3', '.wav', '.m4a']) {
      final candidate = File(p.join(dirPath, '$stem$ext'));
      if (await candidate.exists()) {
        return candidate.path;
      }
    }
    return null;
  }

  int _audioExtensionRank(String ext) {
    switch (ext) {
      case '.mp3':
        return 0;
      case '.wav':
        return 1;
      case '.m4a':
        return 2;
      default:
        return 3;
    }
  }

  Future<String?> _findExistingFile(String path) async {
    final file = File(path);
    return await file.exists() ? file.path : null;
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _debounceTimer?.cancel();
    _watchSubscription?.cancel();
    _controller.close();
  }
}
