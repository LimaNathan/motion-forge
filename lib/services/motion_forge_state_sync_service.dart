import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../models/media_item.dart';
import '../models/project_session.dart';
import '../models/voice_preferences.dart';

/// Typed commands sent from an external CLI agent to the Motion Forge Studio via
/// `.motion-forge/commands.jsonl`.
@immutable
sealed class MotionForgeCommand {
  const MotionForgeCommand();
}

/// Switches the active right-hand Studio tab.
final class FocusTabCommand extends MotionForgeCommand {
  const FocusTabCommand(this.tab);

  final StudioTab tab;
}

/// Selects a media file in the Results tab by relative or absolute path.
final class SelectMediaCommand extends MotionForgeCommand {
  const SelectMediaCommand(this.path);

  final String path;
}

/// Opens another project directory in a new tab using the current session's harness.
final class OpenTabCommand extends MotionForgeCommand {
  const OpenTabCommand({required this.path, this.name});

  final String path;
  final String? name;
}

/// Updates one or more Edge-TTS voiceover preferences in the Adjustments tab.
final class UpdateVoiceCommand extends MotionForgeCommand {
  const UpdateVoiceCommand({
    this.locale,
    this.voice,
    this.rate,
    this.pitch,
    this.volume,
    this.phonetic,
    this.normalize,
    this.master,
  });

  final String? locale;
  final String? voice;
  final String? rate;
  final String? pitch;
  final String? volume;
  final bool? phonetic;
  final bool? normalize;
  final bool? master;

  VoicePreferences applyTo(VoicePreferences current) {
    return current.copyWith(
      locale: locale,
      voice: voice,
      rate: rate,
      pitch: pitch,
      volume: volume,
      phonetic: phonetic,
      normalize: normalize,
      master: master,
    );
  }
}

/// Watches `<projectPath>/.motion-forge/commands.jsonl` for newly appended commands.
class MotionForgeCommandWatcher {
  MotionForgeCommandWatcher({
    required this.projectPath,
    required this.onCommand,
    this.debounce = const Duration(milliseconds: 100),
  });

  final String projectPath;
  final void Function(MotionForgeCommand command) onCommand;
  final Duration debounce;

  StreamSubscription<FileSystemEvent>? _watchSubscription;
  Timer? _debounceTimer;
  int _lastProcessedLine = 0;
  bool _disposed = false;
  bool _reading = false;
  bool _readQueued = false;

  String get _dotDirPath => p.join(projectPath, '.motion-forge');
  String get _commandsFilePath => p.join(_dotDirPath, 'commands.jsonl');

  /// Starts watching `.motion-forge/` for changes to `commands.jsonl`.
  Future<void> start() async {
    if (_disposed) return;

    final dotDir = Directory(_dotDirPath);
    if (!await dotDir.exists()) {
      await dotDir.create(recursive: true);
    }

    final commandsFile = File(_commandsFilePath);
    if (await commandsFile.exists()) {
      try {
        final existingLines = await _readLines(commandsFile);
        _lastProcessedLine = existingLines.length;
      } catch (_) {
        _lastProcessedLine = 0;
      }
    }

    if (_disposed) return;

    _watchSubscription = dotDir.watch(recursive: false).listen(
      (event) {
        if (!_isCommandsFileEvent(event)) return;
        _scheduleRead();
      },
      onError: (_) {},
    );
  }

  /// Immediately reads any unprocessed lines in `commands.jsonl`.
  Future<void> processPending() async {
    await _processFile();
  }

  bool _isCommandsFileEvent(FileSystemEvent event) {
    final name = p.basename(event.path).toLowerCase();
    if (name == 'commands.jsonl') return true;
    if (event is FileSystemMoveEvent && event.destination != null) {
      return p.basename(event.destination!).toLowerCase() == 'commands.jsonl';
    }
    return false;
  }

  void _scheduleRead() {
    if (_disposed) return;
    _debounceTimer?.cancel();
    _debounceTimer = Timer(debounce, () {
      if (!_disposed) {
        unawaited(_processFile());
      }
    });
  }

  Future<void> _processFile() async {
    if (_disposed) return;
    if (_reading) {
      _readQueued = true;
      return;
    }

    _reading = true;
    try {
      do {
        _readQueued = false;
        final file = File(_commandsFilePath);
        if (!await file.exists()) {
          _lastProcessedLine = 0;
          continue;
        }

        final lines = await _readLines(file);
        if (lines.length < _lastProcessedLine) {
          _lastProcessedLine = 0;
        }

        for (var i = _lastProcessedLine; i < lines.length; i++) {
          if (_disposed) break;
          final cmd = MotionForgeStateSyncService.parseCommandLine(lines[i]);
          if (cmd != null) {
            onCommand(cmd);
          }
        }
        _lastProcessedLine = lines.length;
      } while (_readQueued && !_disposed);
    } catch (_) {
      // Never crash watcher loop on transient file read/lock errors.
    } finally {
      _reading = false;
    }
  }

  Future<List<String>> _readLines(File file) async {
    final raw = await file.readAsString();
    if (raw.isEmpty) return const [];
    final normalized = raw.replaceAll('\r\n', '\n');
    final lines = normalized.split('\n');
    // Drop trailing empty element caused by final newline so line count tracks
    // complete appended lines accurately.
    if (lines.isNotEmpty && lines.last.isEmpty) {
      lines.removeLast();
    }
    return lines;
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _debounceTimer?.cancel();
    await _watchSubscription?.cancel();
    _watchSubscription = null;
  }
}

/// Bridges Motion Forge Studio state (`state.json`) and agent commands (`commands.jsonl`).
class MotionForgeStateSyncService {
  static const JsonEncoder _prettyEncoder = JsonEncoder.withIndent('  ');

  /// Exports [session] state to `<projectPath>/.motion-forge/state.json`.
  Future<File> writeState(ProjectSession session) async {
    final dotDir = Directory(p.join(session.projectPath, '.motion-forge'));
    if (!await dotDir.exists()) {
      await dotDir.create(recursive: true);
    }

    final selected = session.selectedMedia;
    final favorites = session.mediaItems
        .where((item) => session.favoriteMediaIds.contains(item.id))
        .map(_mediaToJson)
        .toList();

    final payload = <String, dynamic>{
      'updatedAt': DateTime.now().toUtc().toIso8601String(),
      'projectName': session.name,
      'projectPath': session.projectPath,
      'activeStudioTab': session.activeTab.name,
      'selectedMedia': selected != null ? _mediaToJson(selected) : null,
      'favoriteMedia': favorites,
      'deliveries': session.deliveryGroups,
      'voicePreferences': session.voicePreferences.toJson(),
    };

    final stateFile = File(p.join(dotDir.path, 'state.json'));
    await stateFile.writeAsString(
      '${_prettyEncoder.convert(payload)}\n',
      flush: true,
    );
    return stateFile;
  }

  /// Starts watching `<projectPath>/.motion-forge/commands.jsonl` and invokes
  /// [onCommand] for each valid JSON line appended to the file.
  Future<MotionForgeCommandWatcher> watchCommands({
    required String projectPath,
    required void Function(MotionForgeCommand command) onCommand,
    Duration debounce = const Duration(milliseconds: 100),
  }) async {
    final watcher = MotionForgeCommandWatcher(
      projectPath: projectPath,
      onCommand: onCommand,
      debounce: debounce,
    );
    await watcher.start();
    return watcher;
  }

  /// Parses a single JSONL line into a [MotionForgeCommand], returning `null`
  /// for blank lines, malformed JSON, or unsupported actions/fields.
  static MotionForgeCommand? parseCommandLine(String line) {
    final trimmed = line.trim();
    if (trimmed.isEmpty) return null;

    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is! Map<String, dynamic>) return null;

      final action = decoded['action'];
      if (action is! String) return null;

      switch (action.trim()) {
        case 'focus_tab':
          final rawTab = decoded['tab'];
          if (rawTab is! String) return null;
          final tab = _parseStudioTab(rawTab.trim());
          return tab != null ? FocusTabCommand(tab) : null;

        case 'select_media':
          final rawPath = decoded['path'];
          if (rawPath is! String || rawPath.trim().isEmpty) return null;
          return SelectMediaCommand(rawPath.trim());

        case 'open_tab':
          final rawPath = decoded['path'];
          if (rawPath is! String || rawPath.trim().isEmpty) return null;
          final rawName = decoded['name'];
          final name = (rawName is String && rawName.trim().isNotEmpty)
              ? rawName.trim()
              : null;
          return OpenTabCommand(path: rawPath.trim(), name: name);

        case 'update_voice':
          return UpdateVoiceCommand(
            locale: _optionalNonEmptyString(decoded['locale']),
            voice: _optionalNonEmptyString(decoded['voice']),
            rate: _optionalNonEmptyString(decoded['rate']),
            pitch: _optionalNonEmptyString(decoded['pitch']),
            volume: _optionalNonEmptyString(decoded['volume']),
            phonetic: _optionalBool(decoded['phonetic']),
            normalize: _optionalBool(decoded['normalize']),
            master: _optionalBool(decoded['master']),
          );

        default:
          return null;
      }
    } catch (_) {
      return null;
    }
  }

  static Map<String, dynamic> _mediaToJson(MediaItem item) {
    return <String, dynamic>{
      'path': p.normalize(item.path),
      'name': item.name,
      'kind': item.kind.name,
      'deliveryGroup': item.deliveryGroup,
      'aspectRatio': item.aspectRatioLabel,
    };
  }

  static StudioTab? _parseStudioTab(String raw) {
    final normalized = raw.trim().toLowerCase();
    if (normalized == 'webview' || normalized == 'adjustments') {
      return StudioTab.canvas;
    }
    for (final tab in StudioTab.values) {
      if (tab.name == normalized) return tab;
    }
    return null;
  }

  static String? _optionalNonEmptyString(Object? value) {
    if (value is String && value.trim().isNotEmpty) {
      return value.trim();
    }
    return null;
  }

  static bool? _optionalBool(Object? value) {
    return value is bool ? value : null;
  }
}
