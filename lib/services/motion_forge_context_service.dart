import 'dart:io';

import 'package:path/path.dart' as p;

import '../models/harness_info.dart';

/// Generates and persists Motion Forge runtime instructions for CLI agent harnesses.
class MotionForgeContextService {
  static const String startMarker = '<!-- motion-forge:start -->';
  static const String endMarker = '<!-- motion-forge:end -->';

  static const Set<HarnessKind> _agentsMdHarnesses = {
    HarnessKind.agy,
    HarnessKind.codex,
    HarnessKind.gemini,
  };

  /// Builds the concise PT-BR system prompt injected into Motion Forge agent sessions.
  static String buildContextPrompt({
    required String projectPath,
  }) {
    final normalizedProject = p.normalize(projectPath);

    return '''
# Contexto do Estúdio Motion Forge

Você está operando dentro do **Motion Forge**, um estúdio desktop **100% Flutter Nativo** para criação de vídeos de motion graphics técnicos (`MOLA + MÁSCARA + GRADE`), com renderização via Canvas nativo e exportação MP4 via `PictureRecorder` + FFmpeg.
- **Projeto atual:** `$normalizedProject`

## Regras obrigatórias de operação

1. **Fluxo 100% Nativo via JSON:** O estúdio renderiza cenas diretamente no **Canvas Nativo** a partir de contratos JSON declarativos — **não crie arquivos HTML/JS/CSS nem suba servidores HTTP locais**.
2. **Contratos compartilhados:** Leia e edite `motion-forge.scene.json` (cena, modelo ou `blocks[]`), `motion-forge.theme.json` (paleta, formato, fontes, texturas e física de mola), `motion-forge.sound.json` (mixagem, loudness e SFX), `briefing.md` (roteiro e direção), `skill/SKILL.md` (catálogo oficial de efeitos, transições e câmera), `assets/audio/` (`*_timestamps.json` e locuções) e `out/` (vídeos e frames exportados).
3. **Múltiplos vídeos / campanhas:** Para múltiplas entregas (ex.: `vertical-9x16/`, `horizontal-16x9/`, `promo-01/`), organize cada entrega em uma subpasta dedicada dentro do projeto, com `motion-forge.scene.json`, `motion-forge.theme.json`, `motion-forge.sound.json`, vídeos em `<subpasta>/out/` e áudios em `<subpasta>/assets/audio/`. O Motion Forge detecta todas as entregas automaticamente.
4. **Linguagem amigável:** Ao conversar com o usuário, use linguagem natural de criador de vídeo. Oriente o usuário a acompanhar a prévia ao vivo na aba **Canvas** e os arquivos finais na aba **Resultados** do estúdio.

## Sincronização com o Estúdio (`.motion-forge/`)

- **Estado atual do Estúdio:** consulte `.motion-forge/state.json` sempre que o usuário se referir ao vídeo ou áudio que está vendo (`selectedMedia`), aos itens favoritados (`favoriteMedia`) ou às preferências de voz (`voicePreferences`).
- **Comandos opcionais para o Estúdio:** para focar uma aba ou mídia, atualizar preferências de voz ou abrir outro projeto em uma nova aba (sem trocar o diretório da sessão atual), acrescente uma linha JSON em `.motion-forge/commands.jsonl`:
  - `{"action":"focus_tab","tab":"canvas"}` (`briefing` | `canvas` | `results` — o **Canvas** já reúne preview ao vivo + inspetor de Cena, Visual, Som e Voz)
  - `{"action":"select_media","path":"out/video.mp4"}`
  - `{"action":"open_tab","path":"C:/caminho/outro-projeto","name":"Outro Projeto"}`
  - `{"action":"update_voice","locale":"pt-BR","voice":"pt-BR-AntonioNeural","rate":"+14%","pitch":"+0Hz","volume":"+0%","phonetic":true,"normalize":true,"master":false}`
- **Após gravar `motion-forge.scene.json`:** envie `{"action":"focus_tab","tab":"canvas"}` em `.motion-forge/commands.jsonl` para abrir automaticamente no Estúdio Ao Vivo.

## Schema de `motion-forge.scene.json`

Estrutura raiz: `{"template": "...", "palette": "fosforo", "format": "vertical", "duration": 13.0, "data": { ... }}` (ou `"blocks": [...]` quando `"template": "custom"`).
- **Paletas válidas:** `fosforo`, `ambar`, `papel-tecnico`, `ciano`.
- **Formatos válidos:** `vertical` (9:16), `horizontal` (16:9), `square` (1:1).
- **5 modelos nativos e chaves principais de `data`:**
  - `benchmark`: `tag`, `command`, `errorLabel`, `diffTitle`, `diffMinus` (`string[]`), `diffPlus` (`string[]`), `beforeMs`, `afterMs`, `deltaLabel`, `bars` (`[{"label","value","valueText"}]`), `cta`.
  - `commit`: `tag`, `title`, `steps` (`[{"num","command","desc"}]`), `summaryTitle`.
  - `bug-hunt`: `tag`, `headline`, `codeLines` (`string[]`), `focusLine` (`int`), `bugBadge`, `fixedLine`, `testsBadge`, `closing`.
  - `stack-compare`: `tag`, `leftName`, `rightName`, `winner` (`"left"` | `"right"`), `criteria` (`[{"label","a","b","unit"}]`), `recommendation`, `cta`.
  - `deploy`: `tag`, `versionMajor` (`int`), `versionMinor` (`int`), `changelog` (`string[]`), `deployLogs` (`string[]`), `status`, `cta`.
- **Modo livre (`"template": "custom"` com `blocks[]`):** cada bloco aceita `start` (seg), `end` (seg), `kind` (`tag` | `title` | `terminal` | `diff` | `code` | `metric` | `bars` | `cta` | `badge`), `effect` (`charStagger` | `typewriter` | `scrambleDecode` | `trackingCollapse` | `highlightSweep` | `maskReveal`), `transition` (`scan-wipe` | `block-glitch` | `iris-square` | `shutter` | `terminal-clear` | `tab-switch` | `split-slide`), `camera` (`snap-zoom` | `handheld-noise` | `pan-lock` | `focus-pull` | `split-view`), `sfx` (`key-click` | `terminal-beep` | `relay-tick` | `glitch-burst`) e `payload` (`row`, `label`, `text`, `command`, `output`, `minus`, `plus`, `lines`, `highlightLine`, `from`, `to`, `suffix`, `items`, `positive`).
''';
  }

  /// Writes `.motion-forge/context.md` and, for `agy`/`codex`/`gemini`, updates `AGENTS.md`.
  ///
  /// Returns the absolute path to `<projectPath>/.motion-forge/context.md`.
  static Future<String> prepareProjectContext({
    required String projectPath,
    required HarnessKind harnessKind,
  }) async {
    final resolvedProjectPath = p.normalize(p.absolute(projectPath));

    final contextDir = Directory(p.join(resolvedProjectPath, '.motion-forge'));
    await contextDir.create(recursive: true);

    final contextFile = File(p.join(contextDir.path, 'context.md'));
    final prompt = buildContextPrompt(
      projectPath: resolvedProjectPath,
    );
    await contextFile.writeAsString(prompt, flush: true);

    if (_agentsMdHarnesses.contains(harnessKind)) {
      await _upsertAgentsMd(
        projectPath: resolvedProjectPath,
      );
    }

    return p.normalize(p.absolute(contextFile.path));
  }

  static Future<void> _upsertAgentsMd({
    required String projectPath,
  }) async {
    final agentsFile = File(p.join(projectPath, 'AGENTS.md'));
    final section = _buildAgentsSection();

    if (!await agentsFile.exists()) {
      await agentsFile.writeAsString('$section\n', flush: true);
      return;
    }

    final existing = await agentsFile.readAsString();
    final updated = mergeAgentsSection(existing: existing, section: section);
    if (updated != existing) {
      await agentsFile.writeAsString(updated, flush: true);
    }
  }

  /// Idempotently replaces or appends the Motion Forge block in an `AGENTS.md` string.
  static String mergeAgentsSection({
    required String existing,
    required String section,
  }) {
    final startIdx = existing.indexOf(startMarker);
    final endIdx = existing.indexOf(endMarker);

    if (startIdx != -1 && endIdx != -1 && startIdx < endIdx) {
      final before = existing.substring(0, startIdx);
      final after = existing.substring(endIdx + endMarker.length);
      return '$before$section$after';
    }

    if (existing.trim().isEmpty) {
      return '$section\n';
    }

    final separator = existing.endsWith('\n\n')
        ? ''
        : existing.endsWith('\n')
            ? '\n'
            : '\n\n';
    return '$existing$separator$section\n';
  }

  static String _buildAgentsSection() {
    return '''
$startMarker
## Motion Forge Studio

Leia o contexto completo da sessão em `.motion-forge/context.md`.
- **Motor 100% Flutter Nativo:** Produza cenas editando contratos JSON (`motion-forge.scene.json`, `motion-forge.theme.json`, `motion-forge.sound.json`), sem gerar HTML/JS nem subir servidor HTTP local.
- **Schema rápido de `motion-forge.scene.json`:**
  - Modelos: `benchmark`, `commit`, `bug-hunt`, `stack-compare`, `deploy` (com `data: {...}`) ou `custom` (com `blocks[]`: `start`, `end`, `kind` em `tag|title|terminal|diff|code|metric|bars|cta|badge`, `effect`, `transition`, `camera`, `sfx`, `payload`).
  - Paletas válidas: `fosforo`, `ambar`, `papel-tecnico`, `ciano`. Formatos: `vertical`, `horizontal`, `square`.
- **Múltiplos vídeos / campanhas:** Crie uma subpasta dedicada por entrega (ex.: `vertical-9x16/`, `horizontal-16x9/`, `promo-01/`) com vídeos em `<subpasta>/out/` e áudios em `<subpasta>/assets/audio/`.
- **Configurações e roteiro:** Utilize `briefing.md`, `skill/SKILL.md`, `assets/audio/` (`*_timestamps.json`) e `out/`.
- **Integração com o estúdio:** Após gravar `motion-forge.scene.json`, envie `{"action":"focus_tab","tab":"canvas"}` em `.motion-forge/commands.jsonl` (`briefing` | `canvas` | `results`; o Canvas reúne preview ao vivo + inspetor de Cena, Visual, Som e Voz).
- **Linguagem ao usuário:** Use linguagem natural de criador de vídeo; direcione o usuário para as abas **Canvas** e **Resultados** do estúdio.
$endMarker''';
  }
}
