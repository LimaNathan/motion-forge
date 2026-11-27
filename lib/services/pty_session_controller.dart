import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_pty/flutter_pty.dart';
import 'package:xterm/xterm.dart';

import '../models/harness_info.dart';
import 'motion_forge_context_service.dart';
import 'output_sniffer.dart';

/// Resolved executable and arguments used to spawn a PTY session.
typedef PtyLaunchSpec = ({String executable, List<String> arguments});

/// Bridges a [Pty] pseudo-terminal process with an xterm [Terminal] and output sniffers.
class PtySessionController {
  PtySessionController({
    required this.projectPath,
    required this.harness,
    this.onMediaSaved,
    this.onExit,
  }) {
    terminal = Terminal(
      maxLines: 5000,
      platform: _resolveTerminalPlatform(),
      onOutput: writeRaw,
      onResize: (width, height, _, _) => _syncPtySize(width, height),
    );
  }

  void _syncPtySize(int cols, int rows) {
    if (_disposed || cols <= 0 || rows <= 0) return;
    _pty?.resize(rows, cols);
  }

  static TerminalTargetPlatform _resolveTerminalPlatform() {
    if (Platform.isWindows) return TerminalTargetPlatform.windows;
    if (Platform.isMacOS) return TerminalTargetPlatform.macos;
    if (Platform.isLinux) return TerminalTargetPlatform.linux;
    return TerminalTargetPlatform.unknown;
  }

  final String projectPath;
  final HarnessInfo harness;
  final void Function(String path)? onMediaSaved;
  final void Function(int exitCode)? onExit;

  late final Terminal terminal;
  Pty? _pty;
  StreamSubscription<Uint8List>? _outputSubscription;
  bool _disposed = false;
  bool _starting = false;
  bool _isRunning = false;

  String _sniffBuffer = '';
  String? _lastEmittedMedia;

  bool get isRunning => _isRunning;

  /// Resolves the shell executable and CLI arguments for [harness].
  static PtyLaunchSpec resolveLaunchSpec(
    HarnessInfo harness, {
    String? contextFilePath,
  }) {
    if (harness.kind == HarnessKind.powershell) {
      final shellExecutable =
          harness.command.trim().isNotEmpty ? harness.command.trim() : 'powershell.exe';
      return (
        executable: shellExecutable,
        arguments: const ['-NoLogo', '-NoExit'],
      );
    }

    final command = harness.command.trim();

    if (harness.kind == HarnessKind.claude &&
        contextFilePath != null &&
        contextFilePath.trim().isNotEmpty) {
      final cliCommand = command.isNotEmpty ? command : 'claude';
      final escapedCommand = cliCommand.replaceAll("'", "''");
      final escapedContextPath = contextFilePath.replaceAll("'", "''");
      return (
        executable: 'powershell.exe',
        arguments: [
          '-NoLogo',
          '-NoExit',
          '-Command',
          "& '$escapedCommand' --append-system-prompt-file '$escapedContextPath'",
        ],
      );
    }

    final commandArg = command.contains(RegExp(r'\s'))
        ? '"& { \'${command.replaceAll("'", "''")}\' }"'
        : command;

    return (
      executable: 'powershell.exe',
      arguments: ['-NoLogo', '-NoExit', '-Command', commandArg],
    );
  }

  /// Builds the PTY environment preserving Windows variables alongside terminal and Motion Forge hints.
  static Map<String, String> buildEnvironment({
    Map<String, String>? baseEnv,
    String? projectPath,
    String? contextFilePath,
    String? skillPath,
  }) {
    return <String, String>{
      ...(baseEnv ?? Platform.environment),
      'TERM': 'xterm-256color',
      'COLORTERM': 'truecolor',
      'MOTION_FORGE': '1',
      if (projectPath != null && projectPath.isNotEmpty)
        'MOTION_FORGE_PROJECT': projectPath,
      if (contextFilePath != null && contextFilePath.isNotEmpty)
        'MOTION_FORGE_CONTEXT_FILE': contextFilePath,
      if (skillPath != null && skillPath.isNotEmpty)
        'MOTION_FORGE_SKILL_PATH': skillPath,
    };
  }

  /// Prepares project context and spawns PowerShell in [projectPath] with the selected harness.
  Future<void> start() async {
    if (_disposed || _pty != null || _starting) return;

    if (!Directory(projectPath).existsSync()) {
      _isRunning = false;
      terminal.write(
        '\r\n[Motion Forge] Pasta do projeto não encontrada: $projectPath\r\n',
      );
      onExit?.call(-1);
      return;
    }

    _starting = true;
    try {
      String? contextFilePath;
      try {
        contextFilePath = await MotionForgeContextService.prepareProjectContext(
          projectPath: projectPath,
          harnessKind: harness.kind,
        );
      } catch (_) {
        contextFilePath = null;
      }

      if (_disposed || _pty != null) return;

      final launchSpec = resolveLaunchSpec(
        harness,
        contextFilePath: contextFilePath,
      );
      final rows = terminal.viewHeight > 0 ? terminal.viewHeight : 24;
      final cols = terminal.viewWidth > 0 ? terminal.viewWidth : 80;

      late final Pty pty;
      try {
        pty = Pty.start(
          launchSpec.executable,
          arguments: launchSpec.arguments,
          workingDirectory: projectPath,
          environment: buildEnvironment(
            projectPath: projectPath,
            contextFilePath: contextFilePath,
          ),
          rows: rows,
          columns: cols,
        );
      } catch (error) {
        _isRunning = false;
        terminal.write(
          '\r\n[Motion Forge] Falha ao iniciar terminal (${launchSpec.executable}): $error\r\n',
        );
        onExit?.call(-1);
        return;
      }

      _pty = pty;
      _isRunning = true;

      if (terminal.viewWidth > 0 && terminal.viewHeight > 0) {
        pty.resize(terminal.viewHeight, terminal.viewWidth);
      }

      _outputSubscription = pty.output.listen(
        _handlePtyOutput,
        onError: (Object error) {
          if (!_disposed) {
            terminal.write('\r\n[Motion Forge] Erro no stream do terminal: $error\r\n');
          }
        },
        onDone: () {
          _isRunning = false;
        },
      );

      unawaited(
        pty.exitCode.then((code) {
          _isRunning = false;
          if (!_disposed) {
            terminal.write('\r\n[Processo encerrado com código $code]\r\n');
            onExit?.call(code);
          }
        }),
      );
    } finally {
      _starting = false;
    }
  }

  void _handlePtyOutput(Uint8List bytes) {
    if (_disposed) return;
    final text = utf8.decode(bytes, allowMalformed: true);
    terminal.write(text);
    _inspectOutput(text);
  }

  void _inspectOutput(String chunk) {
    _sniffBuffer = '$_sniffBuffer$chunk';
    if (_sniffBuffer.length > 4096) {
      _sniffBuffer = _sniffBuffer.substring(_sniffBuffer.length - 4096);
    }

    final cleanBuffer = OutputSniffer.stripAnsi(_sniffBuffer);
    final lines = cleanBuffer.split('\n');
    // Keep only the trailing incomplete line for the next chunk, inspect completed lines + tail.
    final tail = lines.last;

    for (var i = 0; i < lines.length; i++) {
      final segment = lines[i];
      if (segment.trim().isEmpty) continue;

      final mediaPath = OutputSniffer.extractSavedMediaPath(segment);
      if (mediaPath != null && mediaPath != _lastEmittedMedia) {
        _lastEmittedMedia = mediaPath;
        onMediaSaved?.call(mediaPath);
      }
    }

    _sniffBuffer = tail;
  }

  /// Sends a command followed by carriage return (`\r`) to the PTY.
  void writeCommand(String cmd) {
    writeRaw('$cmd\r');
  }

  /// Writes raw UTF-8 text to the PTY stdin.
  void writeRaw(String text) {
    if (_disposed || _pty == null || !_isRunning) return;
    final data = Uint8List.fromList(utf8.encode(text));
    _pty!.write(data);
  }

  /// Resizes both the xterm [terminal] and underlying [Pty] dimensions.
  void resize(int cols, int rows) {
    if (_disposed) return;
    terminal.resize(cols, rows);
    _pty?.resize(rows, cols);
  }

  /// Terminates the PTY process and releases stream subscriptions.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _outputSubscription?.cancel();
    if (_isRunning && _pty != null) {
      try {
        _pty!.kill(ProcessSignal.sigterm);
      } catch (_) {}
    }
    _isRunning = false;
  }
}
