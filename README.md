# Motion Forge

Estúdio desktop **100% Flutter Nativo** para Windows com motor próprio de motion graphics técnicos (`MOLA + MÁSCARA + GRADE`) renderizado diretamente em Flutter Canvas / `PictureRecorder` e exportado para MP4 via FFmpeg.

## Visão Geral

- **App Desktop Flutter (Windows):** workspace com terminal PTY integrado (`xterm` + `flutter_pty`) para agentes CLI, 3 abas principais (**Briefing**, **Canvas** [Estúdio Ao Vivo + Inspetor Cena/Visual/Som/Voz] sincronizado via JSON e **Resultados**), TTS integrado, player de mídia (`media_kit`) e gerenciamento de múltiplas entregas por formato.
- **Motor Nativo (`lib/engine/`):** runtime determinístico em Dart, física de mola analítica, grade modular com *safe zones*, 5 texturas técnicas, efeitos de texto/dados/código, 7 transições, controles de câmera, sintetizador procedural de SFX (PCM 16-bit WAV) e exportador nativo `PictureRecorder` → FFmpeg.
- **Skill Multi-Harness (`skill/SKILL.md`):** fluxo declarativo em 4 fases compatível com **Claude Code**, **Antigravity**, **OpenAI Codex** e **Gemini CLI**, operando via JSON sem HTML, sem servidor HTTP local e sem navegador.

## Paletas Oficiais

| ID | Nome | Fundo (`background`) | Texto (`foreground`) | Destaque (`accent`) | Erro (`error`) |
|---|---|---|---|---|---|
| `fosforo` | Fósforo | `#0A0F0A` | `#D8F5D0` | `#39FF88` | `#FF4D4D` |
| `ambar` | Âmbar | `#120D06` | `#F5E6CC` | `#FFB020` | `#FF4D4D` |
| `papel-tecnico` | Papel Técnico | `#F3F1EA` | `#141414` | `#FF5B1F` | `#D92D20` |
| `ciano` | Ciano | `#06121A` | `#E6F6FF` | `#22D3EE` | `#FF4D4D` |

Tipografia oficial: `Space Grotesk` / `Sora` para títulos e `JetBrains Mono` para código, tags e métricas.

## Os 5 Modelos Verticais (`1080×1920`, `12–14 s`)

| Modelo | Duração | Paleta Base | Descrição |
|---|---|---|---|
| `benchmark` | `13s` | `fosforo` | Antes × depois de performance com terminal, diff, odômetro, barra comparativa e badge de ganho. |
| `commit` | `14s` | `papel-tecnico` | Dica em 3 passos numerados com `maskReveal`, `highlightSweep`, `tab-switch` e resumo final. |
| `bug-hunt` | `12s` | `ambar` | Caça e correção de bug em 1 linha com `scrambleDecode`, `syntaxFade`, `errorSquiggle`, `block-glitch` e suíte de testes. |
| `stack-compare` | `13s` | `ciano` | Comparação X vs Y em tela dividida (`split-slide`), 4 critérios em `barRace` e veredito com `pan-lock`. |
| `deploy` | `12s` | `fosforo` | Release e changelog com odômetro de versão, `iris-square`, logs com barra de progresso e selo `DEPLOYED`. |

Além dos 5 modelos prontos, o motor suporta `template: "custom"` com `blocks[]` declarativos em `motion-forge.scene.json`.

## Contratos de Configuração

O estúdio Flutter, o Canvas Stage nativo e os agentes CLI compartilham os contratos na raiz do workspace (ou subpasta da entrega):

- `motion-forge.scene.json`: `template` (`benchmark` | `commit` | `bug-hunt` | `stack-compare` | `deploy` | `custom`), `duration`, `data` (customização dos campos do modelo) ou `blocks[]` (composição livre por blocos, efeitos, transições, câmera e SFX).
- `motion-forge.theme.json`: `palette`, `template`, `format` (`vertical` | `horizontal` | `square`), `headingFont`, `monoFont`, `background`, `foreground`, `accent`, `error`, `textures` (`dotGrid`, `scanlines`, `filmNoise`, `crtVignette`, `gridPulse`), `motion` (`springStiffness`, `springDamping`, `snapZoom`, `handheldNoise`) e `preview` (`720×1280 @ 24fps`, selo `FORGE DRAFT`).
- `motion-forge.sound.json`: `masterVolume`, `voiceVolumeDb`, `musicTrack`, `musicGainDb`, `duckingDb`, `fadeInSec`, `fadeOutSec`, `targetLufs` (`-14`), `truePeakDb` (`-1.5`), `sfxEnabled`, `sfxVolumeDb` e `sfxToggles` (`keyClick`, `terminalBeep`, `relayTick`, `glitchBurst`).
- `briefing.md`: roteiro, narração e diretrizes da entrega.

## Estrutura do Projeto

```text
motion-forge/
├── lib/
│   ├── engine/          # Motor nativo em Dart (paletas, física, grade, efeitos, SFX, Canvas Stage, PictureRecorder → FFmpeg)
│   ├── models/          # Modelos de sessão, mídia, voz e entregas
│   ├── providers/       # Estado Riverpod das sessões e sincronização
│   ├── services/        # Parsers JSON, TTS, watcher de projeto e ponte .motion-forge/
│   ├── theme/           # Tema visual do estúdio desktop
│   └── widgets/         # Workspace, terminal PTY e abas Briefing, Canvas (Estúdio Ao Vivo + Inspetor Cena/Visual/Som/Voz) e Resultados
├── test/                # Testes unitários e de widget Dart/Flutter
├── skill/
│   ├── SKILL.md         # Skill oficial multi-harness (Claude Code, Antigravity, Codex, Gemini CLI)
│   └── scripts/         # Utilitários opcionais (transcrição, corte de pausas, contorno tonal, fontes, conferência MP4)
└── pubspec.yaml
```

## Comandos Principais

### 1. App Desktop Flutter (Windows)

```powershell
flutter pub get
flutter run -d windows
```

### 2. Preview & Exportação Nativa MP4

- **Preview ao vivo:** use a aba **Canvas** do estúdio (modo `Draft 720×1280 @ 24fps` com selo `FORGE DRAFT`).
- **Exportação final (`1080×1920 @ 30fps`):** acione a exportação nativa via `PictureRecorder` → FFmpeg diretamente no estúdio para gravar em `out/`.
- **Conferência opcional de MP4:**

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File skill\scripts\conferir.ps1 -Arquivo "out\render.mp4" -Final
```

### 3. Testes e Análise Estática

```powershell
flutter analyze
flutter test
```

## Releases (GitHub Actions)

Para publicar uma nova versão do pacote portátil Windows, crie e envie uma tag SemVer com prefixo `v`:

```powershell
git tag v0.1.0
git push origin v0.1.0
```

- **Pré-releases:** tags com sufixo após hífen (ex.: `v0.1.0-beta.1`) são publicadas automaticamente marcadas como *prerelease*.
- **Artefatos gerados:** o workflow `.github/workflows/release.yml` executa análise, testes, `flutter build windows --release` e publica na GitHub Release os arquivos `motion-forge-<tag>-windows-x64.zip` e `SHA256SUMS.txt` (além de suportar disparo manual via `workflow_dispatch`).

## Licença

Distribuído sob a licença MIT. Veja [LICENSE](LICENSE) para mais detalhes.
