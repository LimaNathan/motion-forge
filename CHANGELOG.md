# Changelog

Todas as mudanças notáveis deste projeto serão documentadas neste arquivo.

O formato é baseado em [Keep a Changelog](https://keepachangelog.com/pt-BR/1.1.0/),
e este projeto adere ao [Versionamento Semântico](https://semver.org/lang/pt-BR/).

## [v0.2.0] - 2026-12-03

### Adicionado
- **Motor 3D/2.5D Nativo (`lib/engine/forge_3d.dart`)**: novas primitivas de renderização diretamente no Canvas Flutter sem dependências web:
  - `paintTiltedPlane3D` para planos inclinados em perspectiva `Matrix4` com sombra projetada e recorte arredondado.
  - `paintCubeTurn3D` para rotação contínua de cubo 3D em Y (`0` → `π/2`) com *backface culling*.
  - `drawHalftoneSphere3D` para esferas dot-matrix rotativas em 3D.
  - `drawIsometricBox` e `drawIsometricExplodedStack` para caixas e pilhas isométricas explodidas em camadas.
  - `drawHelix3DField` e `drawHalftoneWaveMatrix` para campos de hélice 3D e matrizes de onda halftone.
- **Primitivas Visuais e Gráficos (`lib/engine/forge_effects_visuals.dart`)**:
  - Iluminação atmosférica e superfícies: `drawSunlitGoboBackdrop` e `drawFrostedGlassCard`.
  - Visualização de dados e telemetria: `drawLineChartWithTooltip`, `drawDotMatrixBarChart`, `drawDonutChart`, `drawBubbleCluster`, `drawEcgWaveform` e `drawSpectrumBars`.
  - Guias, UI e interatividade: `drawConstructionGuides`, `drawAnimatedCursor`, `drawRadialCircuitFlood`, `drawProgressiveReadingText` e `drawDeviceFrame`.
- **7 Novos Modelos Nativos (total de 12 templates no estúdio)**:
  - `brand-anchor` (10s, padrão `monocromo`): abertura e cenas rítmicas com ícone/monograma central ancorado.
  - `bento-hub` (13s, padrão `fogo-editorial`): bento grid editorial com iluminação gobo, KPIs, tooltip flutuante e feed.
  - `app-flow` (12s, padrão `estudio-claro`): demonstração interativa em *device frame* mobile com saldo, ação, slider e confirmação.
  - `saas-tour` (15s, padrão `estudio-claro`): tour 2.5D/3D em dashboard SaaS com KPIs, gráficos e streaming Copilot AI.
  - `kinetic-cube` (9s, padrão `acido`): tipografia brutalista duotone com cubo 3D rotativo.
  - `iso-edge` (14s, padrão `fosforo`): pilha isométrica explodida em 3D com manifesto e terminal edge.
  - `halftone-reel` (14s, padrão `monocromo`): narrativa 1-bit dot-matrix com esfera halftone 3D e inversão de polaridade.
- **4 Novas Paletas Oficiais (total de 8 paletas em `ForgePalettes`)**:
  - `acido` (Ácido Brutal), `fogo-editorial` (Fogo Editorial), `estudio-claro` (Estúdio Claro) e `monocromo` (Monocromo 1-Bit).
- **5 Novos Tipos de Bloco Customizado (`ForgeSceneBlock` / `custom_scene_renderer.dart`)**:
  - `line-chart`, `donut`, `halftone-sphere`, `iso-stack` e `glass-card`.
- **Galeria e Inspetor de Cena**: suporte completo aos novos templates, paletas e blocos no `TemplateGalleryView` e no `SceneInspectorPanel`.

### Alterado
- **Prompt de Sistema e Skill (`MotionForgeContextService` e `skill/SKILL.md`)**: documentação atualizada para o fluxo 2D + 3D/2.5D nativo, inclusão da **Matriz de Direção de Arte** para seleção de templates e referência completa dos 12 modelos, 8 paletas e 14 tipos de bloco.
- **Isolamento de Referências Locais**: diretório `/references/` adicionado ao `.gitignore` e ignorado pelo `ProjectWatcherService`.

### Verificado
- Suíte completa de testes (`flutter test`) com **85/85** testes passando, incluindo novos testes em `test/forge_engine_test.dart`.

## [v0.1.1] - 2026-11-27

### Corrigido
- **CI e Release (`.github/workflows/ci.yml` e `.github/workflows/release.yml`)**: fixada a versão do Flutter em `3.44.2` no `subosito/flutter-action@v2`.
- **Análise Estática**: adicionado `--no-fatal-infos` ao comando `flutter analyze` nos pipelines de CI e Release.

## [v0.1.0] - 2026-11-27

### Adicionado
- **Lançamento Inicial 100% Flutter Desktop Nativo**: estúdio desktop para criação e exportação de vídeos de motion graphics técnicos (`MOLA + MÁSCARA + GRADE`) com renderização determinística via Canvas nativo (`PictureRecorder`) e exportação MP4 via FFmpeg.
- **Motor Nativo e Contratos Declarativos**:
  - 5 modelos iniciais (`benchmark`, `commit`, `bug-hunt`, `stack-compare`, `deploy`) e modo livre (`custom` com `blocks[]`).
  - 4 paletas base (`fosforo`, `ambar`, `papel-tecnico`, `ciano`), 7 transições, 5 movimentos de câmera, sintetizador de SFX mecânicos (`key-click`, `terminal-beep`, `relay-tick`, `glitch-burst`) e integração de locução/TTS.
- **Skill Multi-Harness (`skill/SKILL.md`)** e scripts auxiliares para integração com agentes de CLI.
- **Automação de CI/CD**: workflows iniciais de validação (`ci.yml`, com suporte às branches `master` e `main`) e empacotamento portátil Windows x64 com checksums SHA-256 (`release.yml`).
