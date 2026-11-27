import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../models/harness_info.dart';
import '../models/project_session.dart';
import '../models/voice_preferences.dart';

/// Lightweight persisted metadata for a Motion Forge project session.
@immutable
class PersistedSessionRecord {
  static const int maxCommandHistory = 50;

  const PersistedSessionRecord({
    required this.id,
    required this.name,
    required this.projectPath,
    required this.harnessKind,
    this.activeTab = StudioTab.canvas,
    this.favoriteMediaIds = const [],
    this.voicePreferences = const VoicePreferences(),
    this.commandHistory = const [],
    required this.lastOpenedAt,
  });

  final String id;
  final String name;
  final String projectPath;
  final HarnessKind harnessKind;
  final StudioTab activeTab;
  final List<String> favoriteMediaIds;
  final VoicePreferences voicePreferences;
  final List<String> commandHistory;
  final DateTime lastOpenedAt;

  /// Creates a persistence record from a live [ProjectSession].
  factory PersistedSessionRecord.fromSession(
    ProjectSession session, {
    DateTime? lastOpenedAt,
  }) {
    return PersistedSessionRecord(
      id: session.id,
      name: session.name,
      projectPath: p.normalize(session.projectPath),
      harnessKind: session.harness.kind,
      activeTab: session.activeTab,
      favoriteMediaIds: List<String>.unmodifiable(session.favoriteMediaIds),
      voicePreferences: session.voicePreferences,
      commandHistory: clampCommandHistory(session.commandHistory),
      lastOpenedAt: (lastOpenedAt ?? DateTime.now()).toUtc(),
    );
  }

  /// Keeps at most the last [maxCommandHistory] commands in chronological order.
  static List<String> clampCommandHistory(List<String> history) {
    if (history.length <= maxCommandHistory) {
      return List<String>.unmodifiable(history);
    }
    return List<String>.unmodifiable(
      history.sublist(history.length - maxCommandHistory),
    );
  }

  PersistedSessionRecord copyWith({
    String? id,
    String? name,
    String? projectPath,
    HarnessKind? harnessKind,
    StudioTab? activeTab,
    List<String>? favoriteMediaIds,
    VoicePreferences? voicePreferences,
    List<String>? commandHistory,
    DateTime? lastOpenedAt,
  }) {
    return PersistedSessionRecord(
      id: id ?? this.id,
      name: name ?? this.name,
      projectPath: projectPath ?? this.projectPath,
      harnessKind: harnessKind ?? this.harnessKind,
      activeTab: activeTab ?? this.activeTab,
      favoriteMediaIds: favoriteMediaIds ?? this.favoriteMediaIds,
      voicePreferences: voicePreferences ?? this.voicePreferences,
      commandHistory: commandHistory ?? this.commandHistory,
      lastOpenedAt: lastOpenedAt ?? this.lastOpenedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'projectPath': p.normalize(projectPath),
      'harnessKind': harnessKind.name,
      'activeTab': activeTab.name,
      'favoriteMediaIds': List<String>.from(favoriteMediaIds),
      'voicePreferences': voicePreferences.toJson(),
      'commandHistory': clampCommandHistory(commandHistory),
      'lastOpenedAt': lastOpenedAt.toUtc().toIso8601String(),
    };
  }

  /// Safely parses a JSON object into a [PersistedSessionRecord], returning `null`
  /// if required fields are missing or malformed.
  static PersistedSessionRecord? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final json = Map<String, dynamic>.from(raw);

    final id = _readNonEmptyString(json['id']);
    final name = _readNonEmptyString(json['name']);
    final rawPath = _readNonEmptyString(json['projectPath']);
    if (id == null || name == null || rawPath == null) return null;

    final harnessKind = _parseEnum(
      HarnessKind.values,
      json['harnessKind'],
      HarnessKind.powershell,
    );
    final activeTab = _parseStudioTab(json['activeTab']);

    final favoriteMediaIds = _readStringList(json['favoriteMediaIds']);
    final rawHistory = _readStringList(json['commandHistory']);
    final rawVoice = json['voicePreferences'];
    final voicePreferences = rawVoice is Map
        ? VoicePreferences.fromJson(Map<String, dynamic>.from(rawVoice))
        : const VoicePreferences();

    final rawDate = json['lastOpenedAt'];
    final parsedDate =
        rawDate is String ? DateTime.tryParse(rawDate)?.toUtc() : null;

    return PersistedSessionRecord(
      id: id,
      name: name,
      projectPath: p.normalize(rawPath),
      harnessKind: harnessKind,
      activeTab: activeTab,
      favoriteMediaIds: List<String>.unmodifiable(favoriteMediaIds),
      voicePreferences: voicePreferences,
      commandHistory: clampCommandHistory(rawHistory),
      lastOpenedAt: parsedDate ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    );
  }

  static String? _readNonEmptyString(Object? value) {
    if (value is String && value.trim().isNotEmpty) {
      return value.trim();
    }
    return null;
  }

  static List<String> _readStringList(Object? value) {
    if (value is! List) return const [];
    final result = <String>[];
    for (final item in value) {
      if (item is String && item.isNotEmpty) {
        result.add(item);
      }
    }
    return result;
  }

  static StudioTab _parseStudioTab(Object? raw) {
    if (raw is String) {
      final normalized = raw.trim().toLowerCase();
      if (normalized == 'webview' || normalized == 'adjustments') {
        return StudioTab.canvas;
      }
    }
    return _parseEnum(StudioTab.values, raw, StudioTab.canvas);
  }

  static T _parseEnum<T extends Enum>(
    List<T> values,
    Object? raw,
    T fallback,
  ) {
    if (raw is! String) return fallback;
    final normalized = raw.trim();
    for (final value in values) {
      if (value.name == normalized) return value;
    }
    return fallback;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is PersistedSessionRecord &&
        other.id == id &&
        other.name == name &&
        other.projectPath == projectPath &&
        other.harnessKind == harnessKind &&
        other.activeTab == activeTab &&
        listEquals(other.favoriteMediaIds, favoriteMediaIds) &&
        other.voicePreferences == voicePreferences &&
        listEquals(other.commandHistory, commandHistory) &&
        other.lastOpenedAt.toUtc() == lastOpenedAt.toUtc();
  }

  @override
  int get hashCode => Object.hash(
        id,
        name,
        projectPath,
        harnessKind,
        activeTab,
        Object.hashAll(favoriteMediaIds),
        voicePreferences,
        Object.hashAll(commandHistory),
        lastOpenedAt.toUtc(),
      );
}

/// Persisted workspace snapshot containing open tabs and recently opened projects.
@immutable
class PersistedWorkspace {
  static const int maxRecentProjects = 8;

  const PersistedWorkspace({
    this.sessions = const [],
    this.activeSessionId,
    this.showingNewTab = true,
    this.recentProjects = const [],
  });

  final List<PersistedSessionRecord> sessions;
  final String? activeSessionId;
  final bool showingNewTab;
  final List<PersistedSessionRecord> recentProjects;

  /// Canonical comparison key for project paths (case-insensitive on Windows).
  static String normalizePathKey(String path) {
    final normalized = p.normalize(path);
    return Platform.isWindows ? normalized.toLowerCase() : normalized;
  }

  /// Deduplicates [records] by normalized `projectPath` and caps at [maxRecentProjects].
  static List<PersistedSessionRecord> dedupeRecentProjects(
    List<PersistedSessionRecord> records,
  ) {
    final seen = <String>{};
    final result = <PersistedSessionRecord>[];
    for (final record in records) {
      final key = normalizePathKey(record.projectPath);
      if (!seen.add(key)) continue;
      result.add(record.copyWith(projectPath: p.normalize(record.projectPath)));
      if (result.length >= maxRecentProjects) break;
    }
    return List<PersistedSessionRecord>.unmodifiable(result);
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'version': 1,
      'sessions': sessions.map((s) => s.toJson()).toList(),
      'activeSessionId': activeSessionId,
      'showingNewTab': showingNewTab,
      'recentProjects':
          dedupeRecentProjects(recentProjects).map((r) => r.toJson()).toList(),
    };
  }

  /// Safely parses a JSON object into a [PersistedWorkspace].
  static PersistedWorkspace? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final json = Map<String, dynamic>.from(raw);

    final sessions = _parseRecordList(json['sessions']);
    final recentProjects = dedupeRecentProjects(
      _parseRecordList(json['recentProjects']),
    );
    final rawActiveId = json['activeSessionId'];
    final activeSessionId =
        rawActiveId is String && rawActiveId.trim().isNotEmpty
            ? rawActiveId.trim()
            : null;
    final rawShowingNewTab = json['showingNewTab'];
    final showingNewTab =
        rawShowingNewTab is bool ? rawShowingNewTab : sessions.isEmpty;

    return PersistedWorkspace(
      sessions: List<PersistedSessionRecord>.unmodifiable(sessions),
      activeSessionId: activeSessionId,
      showingNewTab: showingNewTab,
      recentProjects: recentProjects,
    );
  }

  static List<PersistedSessionRecord> _parseRecordList(Object? raw) {
    if (raw is! List) return const [];
    final records = <PersistedSessionRecord>[];
    for (final item in raw) {
      final parsed = PersistedSessionRecord.fromJson(item);
      if (parsed != null) {
        records.add(parsed);
      }
    }
    return records;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is PersistedWorkspace &&
        listEquals(other.sessions, sessions) &&
        other.activeSessionId == activeSessionId &&
        other.showingNewTab == showingNewTab &&
        listEquals(other.recentProjects, recentProjects);
  }

  @override
  int get hashCode => Object.hash(
        Object.hashAll(sessions),
        activeSessionId,
        showingNewTab,
        Object.hashAll(recentProjects),
      );
}

/// Safely loads and atomically saves [PersistedWorkspace] state to disk.
class SessionPersistenceService {
  SessionPersistenceService({this.filePathOverride});

  static const JsonEncoder _prettyEncoder = JsonEncoder.withIndent('  ');

  final String? filePathOverride;
  Future<void> _writeChain = Future<void>.value();

  /// Resolves the default `%APPDATA%\MotionForge\sessions.json` path on Windows.
  static String defaultFilePath() {
    final appData = Platform.environment['APPDATA'];
    final userProfile = Platform.environment['USERPROFILE'];
    final baseDir = (appData != null && appData.isNotEmpty)
        ? appData
        : ((userProfile != null && userProfile.isNotEmpty)
            ? userProfile
            : '.');
    return p.join(baseDir, 'MotionForge', 'sessions.json');
  }

  String get filePath => filePathOverride ?? defaultFilePath();

  /// Loads and parses [PersistedWorkspace] from disk.
  /// Returns `null` if the file does not exist or contains invalid/corrupted JSON.
  Future<PersistedWorkspace?> load() async {
    try {
      final file = File(filePath);
      if (!await file.exists()) return null;
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) return null;
      final decoded = jsonDecode(raw);
      return PersistedWorkspace.fromJson(decoded);
    } catch (_) {
      return null;
    }
  }

  /// Atomically writes [workspace] as 2-space indented JSON via a `.tmp` file.
  Future<void> save(PersistedWorkspace workspace) {
    final nextWrite = _writeChain.catchError((_) {}).then(
      (_) => _writeAtomic(workspace),
    );
    _writeChain = nextWrite.catchError((_) {});
    return nextWrite;
  }

  Future<void> _writeAtomic(PersistedWorkspace workspace) async {
    final targetFile = File(filePath);
    final parentDir = targetFile.parent;
    if (!await parentDir.exists()) {
      await parentDir.create(recursive: true);
    }

    final tmpFile = File('${targetFile.path}.tmp');
    final encoded = '${_prettyEncoder.convert(workspace.toJson())}\n';

    try {
      await tmpFile.writeAsString(encoded, flush: true);
      await tmpFile.rename(targetFile.path);
    } catch (error) {
      if (await tmpFile.exists()) {
        try {
          if (await targetFile.exists()) {
            await targetFile.delete();
          }
          await tmpFile.rename(targetFile.path);
          return;
        } catch (_) {
          try {
            await tmpFile.delete();
          } catch (_) {}
        }
      }
      Error.throwWithStackTrace(error, StackTrace.current);
    }
  }
}
