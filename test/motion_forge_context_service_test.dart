import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:motion_forge/models/harness_info.dart';
import 'package:motion_forge/services/motion_forge_context_service.dart';
import 'package:path/path.dart' as p;

void main() {
  group('MotionForgeContextService', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('motion_forge_ctx_');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('buildContextPrompt documents 100% Flutter Native JSON workflow in PT-BR', () {
      final prompt = MotionForgeContextService.buildContextPrompt(
        projectPath: r'C:\Projetos\meu-video',
      );

      expect(prompt, contains('Motion Forge'));
      expect(prompt, contains('100% Flutter Nativo'));
      expect(prompt, contains('<subpasta>/out/'));
      expect(prompt, contains('<subpasta>/assets/audio/'));
      expect(prompt, contains('motion-forge.scene.json'));
      expect(prompt, contains('motion-forge.theme.json'));
      expect(prompt, contains('motion-forge.sound.json'));
      expect(prompt, contains('briefing.md'));
      expect(prompt, contains('skill/SKILL.md'));
      expect(prompt, contains('out/'));
      expect(prompt, contains('assets/audio/'));
      expect(prompt, contains('.motion-forge/state.json'));
      expect(prompt, contains('.motion-forge/commands.jsonl'));
      expect(prompt, contains('{"action":"focus_tab","tab":"canvas"}'));
      expect(prompt, contains('`briefing` | `canvas` | `results`'));
      expect(prompt, isNot(contains('adjustments')));

      // Compact scene schema & palettes
      expect(prompt, contains('benchmark'));
      expect(prompt, contains('commit'));
      expect(prompt, contains('bug-hunt'));
      expect(prompt, contains('stack-compare'));
      expect(prompt, contains('deploy'));
      expect(prompt, contains('"template": "custom"'));
      expect(prompt, contains('blocks[]'));
      for (final kind in [
        'tag',
        'title',
        'terminal',
        'diff',
        'code',
        'metric',
        'bars',
        'cta',
        'badge',
      ]) {
        expect(prompt, contains(kind));
      }
      for (final palette in ['fosforo', 'ambar', 'papel-tecnico', 'ciano']) {
        expect(prompt, contains(palette));
      }
      expect(prompt, contains('diffMinus'));
      expect(prompt, contains('steps'));
      expect(prompt, contains('codeLines'));
      expect(prompt, contains('criteria'));
      expect(prompt, contains('deployLogs'));

      expect(prompt, isNot(contains('.porta')));
      expect(prompt, isNot(contains('localhost')));
      expect(prompt, isNot(contains('.html')));
      expect(prompt, isNot(contains('http://')));
      expect(prompt.toLowerCase(), isNot(contains('webview')));
    });

    test('prepareProjectContext creates .motion-forge/context.md and skips AGENTS.md for claude', () async {
      final contextPath = await MotionForgeContextService.prepareProjectContext(
        projectPath: tempDir.path,
        harnessKind: HarnessKind.claude,
      );

      expect(contextPath, p.normalize(p.join(tempDir.path, '.motion-forge', 'context.md')));
      expect(await File(contextPath).exists(), isTrue);
      expect(await File(p.join(tempDir.path, 'AGENTS.md')).exists(), isFalse);
    });

    test('prepareProjectContext idempotently updates AGENTS.md for agy/codex/gemini without losing user content', () async {
      final agentsFile = File(p.join(tempDir.path, 'AGENTS.md'));
      await agentsFile.writeAsString('# Meu Projeto\n\nRegras customizadas.\n');

      for (final kind in [
        HarnessKind.agy,
        HarnessKind.codex,
        HarnessKind.gemini,
      ]) {
        await MotionForgeContextService.prepareProjectContext(
          projectPath: tempDir.path,
          harnessKind: kind,
        );
      }

      final content = await agentsFile.readAsString();
      expect(content, contains('# Meu Projeto'));
      expect(content, contains('Regras customizadas.'));
      expect(
        MotionForgeContextService.startMarker.allMatches(content).length,
        1,
      );
      expect(
        MotionForgeContextService.endMarker.allMatches(content).length,
        1,
      );
      expect(content, contains('.motion-forge/context.md'));
      expect(content, contains('motion-forge.scene.json'));
      expect(content, contains('skill/SKILL.md'));
      expect(content, contains('`briefing` | `canvas` | `results`'));
      expect(content, contains('benchmark'));
      expect(content, contains('bug-hunt'));
      expect(content, contains('stack-compare'));
      expect(content, contains('fosforo'));
      expect(content, contains('papel-tecnico'));
      expect(content, contains('blocks[]'));
      expect(content, isNot(contains('adjustments')));
      expect(content, isNot(contains('.porta')));
      expect(content, isNot(contains('localhost')));
      expect(content, isNot(contains('.html')));
      expect(content, isNot(contains('http://')));
    });
  });
}
