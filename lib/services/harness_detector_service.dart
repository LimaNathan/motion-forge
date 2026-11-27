import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../models/harness_info.dart';
import '../theme/motion_forge_theme.dart';
import 'ffmpeg_installer_service.dart';
import 'output_sniffer.dart';

/// Availability of local media and TTS runtime tools required by Motion Forge.
@immutable
class EnvironmentStatus {
  const EnvironmentStatus({
    required this.hasFfmpeg,
    required this.hasEdgeTts,
    required this.hasPython,
    this.skillScriptsPath,
  });

  final bool hasFfmpeg;
  final bool hasEdgeTts;
  final bool hasPython;
  final String? skillScriptsPath;

  bool get isReady => hasFfmpeg && hasEdgeTts && hasPython;
}

class _HarnessSpec {
  const _HarnessSpec({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.command,
    required this.kind,
    required this.accentColor,
  });

  final String id;
  final String name;
  final String subtitle;
  final String command;
  final HarnessKind kind;
  final Color accentColor;
}

/// Detects installed AI CLI harnesses and local media/TTS runtime dependencies.
class HarnessDetectorService {
  static const Duration _probeTimeout = Duration(seconds: 3);

  static const List<_HarnessSpec> _specs = [
    _HarnessSpec(
      id: 'claude',
      name: 'Claude Code',
      subtitle: 'Anthropic CLI',
      command: 'claude',
      kind: HarnessKind.claude,
      accentColor: Color(0xFFD97757),
    ),
    _HarnessSpec(
      id: 'agy',
      name: 'Antigravity CLI',
      subtitle: 'AGY Agent',
      command: 'agy',
      kind: HarnessKind.agy,
      accentColor: MotionForgeColors.accent,
    ),
    _HarnessSpec(
      id: 'codex',
      name: 'OpenAI Codex',
      subtitle: 'Codex CLI',
      command: 'codex',
      kind: HarnessKind.codex,
      accentColor: Color(0xFF10B981),
    ),
    _HarnessSpec(
      id: 'gemini',
      name: 'Gemini CLI',
      subtitle: 'Google Gemini',
      command: 'gemini',
      kind: HarnessKind.gemini,
      accentColor: Color(0xFF3B82F6),
    ),
  ];

  static final RegExp _semverPattern = RegExp(
    r'v?\d+\.\d+(?:\.\d+)?(?:[-+][0-9A-Za-z.-]+)?',
  );

  /// Extracts a clean version string from raw CLI `--version` output.
  static String? parseVersionLine(String raw) {
    final clean = OutputSniffer.stripAnsi(raw).trim();
    if (clean.isEmpty) return null;

    for (final rawLine in clean.split('\n')) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;
      final match = _semverPattern.firstMatch(line);
      if (match != null) {
        return match.group(0);
      }
      return line.length > 48 ? '${line.substring(0, 45)}...' : line;
    }
    return null;
  }

  /// Probes all supported CLI harnesses and PowerShell in parallel.
  Future<List<HarnessInfo>> detectHarnesses() async {
    final cliFutures = _specs.map(_probeHarness);
    final psFuture = _probePowerShell();
    return Future.wait([...cliFutures, psFuture]);
  }

  /// Checks `ffmpeg`, `python`, and `edge_tts` availability in the local environment.
  Future<EnvironmentStatus> detectEnvironment() async {
    final results = await Future.wait<bool>([
      FfmpegInstallerService.resolveFfmpegPath().then((path) => path != null),
      _probeCommandExists('python'),
      _probeEdgeTts(),
    ]);

    return EnvironmentStatus(
      hasFfmpeg: results[0],
      hasPython: results[1],
      hasEdgeTts: results[2],
    );
  }

  Future<HarnessInfo> _probeHarness(_HarnessSpec spec) async {
    final located = await _whereExecutable(spec.command);
    if (located == null) {
      return HarnessInfo(
        id: spec.id,
        name: spec.name,
        subtitle: spec.subtitle,
        command: spec.command,
        version: null,
        isInstalled: false,
        kind: spec.kind,
        accentColor: spec.accentColor,
      );
    }

    final version = await _readCommandVersion(spec.command);
    return HarnessInfo(
      id: spec.id,
      name: spec.name,
      subtitle: spec.subtitle,
      command: spec.command,
      version: version,
      isInstalled: true,
      kind: spec.kind,
      accentColor: spec.accentColor,
    );
  }

  Future<HarnessInfo> _probePowerShell() async {
    final pwshPath = await _whereExecutable('pwsh');
    final cmd = pwshPath != null ? 'pwsh' : 'powershell.exe';
    final version = await _readCommandVersion(cmd);

    return HarnessInfo(
      id: 'powershell',
      name: 'PowerShell',
      subtitle: pwshPath != null ? 'PowerShell 7+' : 'Windows PowerShell',
      command: cmd,
      version: version,
      isInstalled: true,
      kind: HarnessKind.powershell,
      accentColor: const Color(0xFF0EA5E9),
    );
  }

  Future<String?> _whereExecutable(String command) async {
    try {
      final result = await Process.run(
        'where.exe',
        [command],
        runInShell: false,
      ).timeout(_probeTimeout);
      if (result.exitCode != 0) return null;
      final out = (result.stdout as String).trim();
      if (out.isEmpty) return null;
      return out.split(RegExp(r'\r?\n')).first.trim();
    } catch (_) {
      return null;
    }
  }

  Future<String?> _readCommandVersion(String command) async {
    try {
      final result = await Process.run(
        command,
        const ['--version'],
        runInShell: true,
      ).timeout(_probeTimeout);
      final combined = '${result.stdout}\n${result.stderr}';
      return parseVersionLine(combined);
    } catch (_) {
      return null;
    }
  }

  Future<bool> _probeCommandExists(String command) async {
    final path = await _whereExecutable(command);
    return path != null;
  }

  Future<bool> _probeEdgeTts() async {
    try {
      final result = await Process.run(
        'python',
        const ['-c', 'import edge_tts'],
        runInShell: false,
      ).timeout(_probeTimeout);
      return result.exitCode == 0;
    } catch (_) {
      return false;
    }
  }
}
