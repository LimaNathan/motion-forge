import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motion_forge/models/harness_info.dart';
import 'package:motion_forge/services/pty_session_controller.dart';

void main() {
  HarnessInfo makeHarness({
    required HarnessKind kind,
    required String command,
  }) {
    return HarnessInfo(
      id: kind.name,
      name: kind.name,
      subtitle: kind.name,
      command: command,
      version: '1.0.0',
      isInstalled: true,
      kind: kind,
      accentColor: Colors.blue,
    );
  }

  group('PtySessionController.resolveLaunchSpec', () {
    test('launches PowerShell directly with -NoLogo -NoExit', () {
      final spec = PtySessionController.resolveLaunchSpec(
        makeHarness(kind: HarnessKind.powershell, command: 'powershell.exe'),
      );
      expect(spec.executable, 'powershell.exe');
      expect(spec.arguments, const ['-NoLogo', '-NoExit']);
    });

    test('uses pwsh directly when selected as powershell harness', () {
      final spec = PtySessionController.resolveLaunchSpec(
        makeHarness(kind: HarnessKind.powershell, command: 'pwsh'),
      );
      expect(spec.executable, 'pwsh');
      expect(spec.arguments, const ['-NoLogo', '-NoExit']);
    });

    test('launches CLI harnesses via powershell.exe -NoLogo -NoExit -Command', () {
      for (final kind in [
        HarnessKind.claude,
        HarnessKind.agy,
        HarnessKind.codex,
        HarnessKind.gemini,
      ]) {
        final spec = PtySessionController.resolveLaunchSpec(
          makeHarness(kind: kind, command: kind.name),
        );
        expect(spec.executable, 'powershell.exe');
        expect(spec.arguments, ['-NoLogo', '-NoExit', '-Command', kind.name]);
      }
    });

    test('passes --append-system-prompt-file for claude when contextFilePath is provided', () {
      final spec = PtySessionController.resolveLaunchSpec(
        makeHarness(kind: HarnessKind.claude, command: 'claude'),
        contextFilePath: r"C:\Users\nathan\Proj's\.motion-forge\context.md",
      );
      expect(spec.executable, 'powershell.exe');
      expect(spec.arguments, [
        '-NoLogo',
        '-NoExit',
        '-Command',
        r"& 'claude' --append-system-prompt-file 'C:\Users\nathan\Proj''s\.motion-forge\context.md'",
      ]);
    });

    test('keeps clean launch for agy, codex, gemini, and powershell even with contextFilePath', () {
      for (final kind in [
        HarnessKind.agy,
        HarnessKind.codex,
        HarnessKind.gemini,
      ]) {
        final spec = PtySessionController.resolveLaunchSpec(
          makeHarness(kind: kind, command: kind.name),
          contextFilePath: r'C:\proj\.motion-forge\context.md',
        );
        expect(spec.executable, 'powershell.exe');
        expect(spec.arguments, ['-NoLogo', '-NoExit', '-Command', kind.name]);
      }

      final psSpec = PtySessionController.resolveLaunchSpec(
        makeHarness(kind: HarnessKind.powershell, command: 'powershell.exe'),
        contextFilePath: r'C:\proj\.motion-forge\context.md',
      );
      expect(psSpec.executable, 'powershell.exe');
      expect(psSpec.arguments, const ['-NoLogo', '-NoExit']);
    });
  });

  group('PtySessionController.buildEnvironment', () {
    test('preserves base Windows environment variables and sets TERM/COLORTERM and MOTION_FORGE', () {
      final env = PtySessionController.buildEnvironment(
        baseEnv: {
          'SystemRoot': r'C:\Windows',
          'USERPROFILE': r'C:\Users\nathan.lima',
          'Path': r'C:\Windows\System32',
        },
        projectPath: r'C:\proj',
        contextFilePath: r'C:\proj\.motion-forge\context.md',
      );

      expect(env['SystemRoot'], r'C:\Windows');
      expect(env['USERPROFILE'], r'C:\Users\nathan.lima');
      expect(env['Path'], r'C:\Windows\System32');
      expect(env['TERM'], 'xterm-256color');
      expect(env['COLORTERM'], 'truecolor');
      expect(env['MOTION_FORGE'], '1');
      expect(env['MOTION_FORGE_PROJECT'], r'C:\proj');
      expect(env['MOTION_FORGE_CONTEXT_FILE'], r'C:\proj\.motion-forge\context.md');
      expect(env.containsKey('MOTION_FORGE_SKILL_PATH'), isFalse);

      final envWithSkill = PtySessionController.buildEnvironment(
        baseEnv: const {},
        skillPath: r'C:\custom\skill',
      );
      expect(envWithSkill['MOTION_FORGE_SKILL_PATH'], r'C:\custom\skill');
    });
  });

  group('PtySessionController.start', () {
    test('writes visible error and triggers onExit when projectPath does not exist', () {
      final missingPath =
          '${Directory.systemTemp.path}${Platform.pathSeparator}motion_forge_missing_${DateTime.now().microsecondsSinceEpoch}';
      int? exitCode;
      final controller = PtySessionController(
        projectPath: missingPath,
        harness: makeHarness(kind: HarnessKind.agy, command: 'agy'),
        onExit: (code) => exitCode = code,
      );

      controller.start();

      expect(controller.isRunning, isFalse);
      expect(exitCode, -1);
      final bufferText = List.generate(
        controller.terminal.buffer.lines.length,
        (i) => controller.terminal.buffer.lines[i].getText(),
      ).join('\n');
      expect(bufferText, contains('Pasta do projeto não encontrada'));

      controller.dispose();
    });
  });
}
