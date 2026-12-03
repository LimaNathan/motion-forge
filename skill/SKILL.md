---
name: motion-forge
description: Skill oficial do Motion Forge 100% Flutter Nativo para criar, configurar, pré-visualizar e exportar vídeos de motion graphics técnicos (MOLA + MÁSCARA + GRADE) via contratos JSON declarativos e integração direta com o estúdio desktop. Multi-harness (Claude Code, Antigravity, OpenAI Codex e Gemini CLI).
---

# Motion Forge — Skill Oficial (Flutter Nativo)

Guia de produção para agentes de CLI operarem o **Motion Forge** em arquitetura **100% Flutter Desktop Nativo (Dart + Canvas)** — sem escrever HTML, CSS ou JavaScript, sem Remotion, sem subir servidores locais e sem depender de navegador.

O motor nativo combina animação 2D (`MOLA + MÁSCARA + GRADE`) com **perspectiva 3D/2.5D (`Matrix4`), cubos 3D giratórios, esferas halftone rotativas, pilhas isométricas explodidas, iluminação gobo solar, HUDs em glassmorphism e gráficos de dados interativos**.

Compatível com **Claude Code**, **Antigravity**, **OpenAI Codex** e **Gemini CLI**.

---

## 1. Identidade Visual (`MOLA + MÁSCARA + GRADE` + 3D/2.5D Nativo)

- **Pilares:**
  - **MOLA:** elementos, contadores e barras assentam com física analítica determinística (`springStiffness`, `springDamping`).
  - **MÁSCARA:** chamadas e blocos de texto entram recortados por máscara retangular direcional (`maskReveal`).
  - **GRADE:** layout modular responsivo com margens de segurança (*safe zones*) para Reels/Shorts (`9:16`), horizontal (`16:9`) e quadrado (`1:1`).
  - **3D/2.5D NATIVO:** planos inclinados em `Matrix4`, rotações de cubo 3D, esferas 1-bit em perspectiva, pilhas isométricas explodidas, iluminação gobo solar e cartões glassmorphism renderizados diretamente no Canvas Flutter.
- **Tipografia oficial:**
  - Títulos e chamadas: `Space Grotesk` ou `Sora` (`headingFont`).
  - Código, tags, métricas e terminais: `JetBrains Mono` (`monoFont`).
  - Caso precise baixar/instalar fontes localmente no workspace, use `skill/scripts/instalar-fontes.ps1`.
- **8 Paletas oficiais:**

| ID | Nome | Fundo (`background`) | Texto (`foreground`) | Destaque (`accent`) | Erro (`error`) |
|---|---|---|---|---|---|
| `fosforo` | Fósforo | `#0A0F0A` | `#D8F5D0` | `#39FF88` | `#FF4D4D` |
| `ambar` | Âmbar | `#120D06` | `#F5E6CC` | `#FFB020` | `#FF4D4D` |
| `papel-tecnico` | Papel Técnico | `#F3F1EA` | `#141414` | `#FF5B1F` | `#D92D20` |
| `ciano` | Ciano | `#06121A` | `#E6F6FF` | `#22D3EE` | `#FF4D4D` |
| `acido` | Ácido Brutal | `#5DFF7A` | `#061409` | `#061409` | `#D92D20` |
| `fogo-editorial` | Fogo Editorial | `#2D0501` | `#FFF6F0` | `#F46B2A` | `#FF4D4D` |
| `estudio-claro` | Estúdio Claro | `#D8DBE2` | `#111217` | `#6C63FF` | `#E53935` |
| `monocromo` | Monocromo 1-Bit | `#050507` | `#FFFFFF` | `#00FF90` | `#FF4D4D` |

- **5 Texturas de tema:** `dotGrid`, `scanlines`, `filmNoise`, `crtVignette`, `gridPulse` (além de iluminação gobo solar e cartões glassmorphism disponíveis nativamente no motor 3D/visual).
- **4 SFX mecânicos sintetizados:** `key-click`, `terminal-beep`, `relay-tick`, `glitch-burst`.
- **Regras de composição:**
  - Texto dentro da grade, alinhado à esquerda (exceto métricas gigantes de impacto e composições centradas de marca/3D).
  - Um efeito forte por vez em cada bloco narrativo.
  - Cada troca de bloco dispara um SFX curto mecânico (`relay-tick`, `terminal-beep`, `key-click` ou `glitch-burst`).
  - Câmera controlada (`snap-zoom` ou órbita 2.5D/3D pontual por bloco).

---

## 2. Catálogo de Efeitos, 3D/2.5D, Transições e Câmera

Use os nomes exatos abaixo nos arquivos `motion-forge.scene.json`:

- **Texto:** `maskReveal`, `charStagger`, `typewriter`, `scrambleDecode`, `trackingCollapse`, `strikeThrough`, `highlightSweep`, `caretBlink`.
- **Dados & Métricas:** `odometer`, `barRace`, `deltaBadge`, `sparklineDraw`, gráficos de linha com tooltip, rosca (`donut`), barras dot-matrix e cluster de bolhas.
- **Código & Terminal:** `lineNumberGutter`, `diffLineIn`, `syntaxFade`, `cursorJump`, `foldCollapse`, `errorSquiggle`.
- **3D/2.5D & Visuais Avançados (Canvas Nativo):** planos 2.5D com `Matrix4`, rotação de cubo 3D, esfera halftone rotativa, pilha isométrica explodida (`iso-stack`), iluminação gobo solar, HUDs/cartões glassmorphism (`glass-card`), moldura de dispositivo (`deviceFrame`) e cursor animado.
- **Transições (7):** `scan-wipe`, `block-glitch`, `iris-square`, `shutter`, `terminal-clear`, `tab-switch`, `split-slide`.
- **Câmera (5):** `snap-zoom`, `handheld-noise`, `split-view`, `focus-pull`, `pan-lock`.

---

## 3. Matriz de Direção de Arte & Os 12 Modelos Nativos

### Matriz de Direção de Arte (Quando escolher cada template)

| Objetivo / Estilo do Vídeo | Template Recomendado | Paleta Padrão |
|---|---|---|
| Marca, lançamento ou institucional rápido (ícone central fixo + cenas rítmicas) | `brand-anchor` | `monocromo` |
| Mock / demo de App Mobile (fluxo de telas, digitação, confirmação) | `app-flow` | `estudio-claro` |
| Mock / demo de SaaS, Dashboard Web ou Copilot AI (câmera 2.5D/3D + gráficos) | `saas-tour` | `estudio-claro` |
| Showcase Fintech, Bento Grid, Design System ou suíte modular | `bento-hub` | `fogo-editorial` |
| Impacto tipográfico, capa, stinger ou identidade brutalista 3D (duotone + cubo 3D — **adapte à marca, nunca copie temas literais de referência**) | `kinetic-cube` | `acido` |
| DevTool, infraestrutura, edge computing ou hardware em camadas 3D isométricas | `iso-edge` | `fosforo` |
| Narrativa conceitual/tech 1-bit dot-matrix rítmica com inversão de polaridade | `halftone-reel` | `monocromo` |
| Benchmark de performance e otimização antes/depois | `benchmark` | `fosforo` |
| Feature nova, PR ou sequência de passos/commits | `commit` | `papel-tecnico` |
| Investigação de erro, debugging e correção em código | `bug-hunt` | `ambar` |
| Comparação técnica entre duas stacks, bancos ou ferramentas | `stack-compare` | `ciano` |
| Release, changelog, logs de pipeline e publicação | `deploy` | `fosforo` |

### Os 12 Modelos Nativos e Chaves de `data`

| Modelo | Duração | Paleta Base | Chaves de `data` & Narrativa |
|---|---|---|---|
| `benchmark` | `13s` | `fosforo` | `tag`, `command`, `errorLabel`, `diffTitle`, `diffMinus` (`string[]`), `diffPlus` (`string[]`), `beforeMs`, `afterMs`, `deltaLabel`, `bars` (`[{"label","value","valueText"}]`), `cta`. Terminal + erro p99 → diff → odometer + barRace → CTA. |
| `commit` | `14s` | `papel-tecnico` | `tag`, `title`, `steps` (`[{"num","command","desc"}]`), `summaryTitle`. Hook com `maskReveal`/`highlightSweep` → `shutter` → 3 passos numerados → resumo. |
| `bug-hunt` | `12s` | `ambar` | `tag`, `headline`, `codeLines` (`string[]`), `focusLine` (`int`), `bugBadge`, `fixedLine`, `testsBadge`, `closing`. `ERROR` com `scrambleDecode` → código com `focus-pull` + `errorSquiggle` → `block-glitch` → fix + badges. |
| `stack-compare` | `13s` | `ciano` | `tag`, `leftName`, `rightName`, `winner` (`"left"` \| `"right"`), `criteria` (`[{"label","a","b","unit"}]`), `recommendation`, `cta`. `split-slide` → A vs B → 4 critérios → `pan-lock` no vencedor. |
| `deploy` | `12s` | `fosforo` | `tag`, `versionMajor` (`int`), `versionMinor` (`int`), `changelog` (`string[]`), `deployLogs` (`string[]`), `status`, `cta`. Versão (`odometer`) → changelog → logs + barra 0→100% → status final. |
| `brand-anchor` | `10s` | `monocromo` | `brand`, `monogram`, `tagline`, `url`, `headline`, `steps`, `verbs`, `cta`. Ícone/monograma central ancorado com cenas rítmicas de marca e lançamento. |
| `bento-hub` | `13s` | `fogo-editorial` | `brand`, `headline`, `kpiValue`, `kpiDelta`, `tooltipValue`, `tooltipBadge`, `tooltipSub`, `feedItems` (`[{"title","sub","value"}]`), `cta`. Bento grid editorial com iluminação gobo, KPIs, tooltip flutuante e feed. |
| `app-flow` | `12s` | `estudio-claro` | `appName`, `balanceLabel`, `balanceValue`, `actionTitle`, `amountValue`, `sliderLabel`, `successTitle`, `successSub`. Fluxo interativo em device frame mobile: saldo, ação, digitação/slider e confirmação. |
| `saas-tour` | `15s` | `estudio-claro` | `productName`, `greeting`, `kpi1Label`, `kpi1Value`, `kpi2Label`, `kpi2Value`, `chartTitle`, `chatPrompt`, `chatReply`, `cta`. Tour 2.5D/3D em dashboard SaaS com KPIs, gráficos (linha/rosca/bolhas) e streaming Copilot AI. |
| `kinetic-cube` | `9s` | `acido` | `wordmark`, `monogram`, `subtitle`, `editorialCopy`, `chips`, `cta`. Tipografia brutalista duotone + cubo 3D rotativo (`paintCubeTurn3D`) — adapte sempre à marca do projeto. |
| `iso-edge` | `14s` | `fosforo` | `headline`, `highlightWord`, `manifesto`, `layers`, `command`, `output`, `closing`, `cta`. Pilha 3D isométrica explodida (`drawIsometricExplodedStack`) + manifesto + terminal edge. |
| `halftone-reel` | `14s` | `monocromo` | `openingLabel`, `chapter1`, `chapter2`, `chapter3`, `browserUrl`, `closingLabel`, `cta`. Narrativa 1-bit dot-matrix com esfera halftone 3D, capítulos rítmicos e inversão de polaridade. |

---

## 4. Contratos Declarativos do Workspace (Sem HTML/JS)

O agente cria e edita vídeos manipulando **4 arquivos** na raiz do projeto (ou na subpasta da entrega, ex.: `vertical-9x16/`):

### 4.1. `motion-forge.scene.json` (Cena & Roteiro Visual)

Você pode operar em dois modos:

#### Modo A — Customizando um dos 12 modelos oficiais (`template` + `data`)

```json
{
  "template": "benchmark",
  "duration": 13.0,
  "data": {
    "tag": "01 / PERFORMANCE",
    "diffTag": "02 / DIFF",
    "resultTag": "03 / RESULTADO",
    "terminalTitle": "bench // orders-api",
    "command": "$ npx bench --endpoint /orders",
    "errorLabel": "p99 840ms",
    "errorDetail": "ERR_SLA_EXCEEDED: threshold 200ms",
    "diffTitle": "src/orders/repository.ts",
    "diffLines": [
      { "type": "ctx", "text": "async function listOrders(userId) {" },
      { "type": "del", "text": "const all = await db.query(\"SELECT * FROM orders\");" },
      { "type": "add", "text": "return db.query(\"SELECT id, total FROM orders WHERE user_id = $1\", [userId]);" },
      { "type": "ctx", "text": "}" }
    ],
    "beforeMs": 840,
    "afterMs": 38,
    "beforeLabel": "Antes (full scan)",
    "afterLabel": "Depois (index + projection)",
    "deltaLabel": "-95%",
    "cta": "> salve para o próximo refactor_"
  }
}
```

#### Modo B — Cena livre declarativa (`template: "custom"` + `blocks[]`)

Quando nenhum dos 12 modelos atender ao roteiro, defina `"template": "custom"` e componha blocos temporais em `blocks[]` seguindo o schema oficial `ForgeSceneBlock`:

- **Campos de cada bloco em `blocks[]`:**
  - `start` (`double`, seg) e `end` (`double`, seg) — janela temporal do bloco.
  - `kind` (`string`) — tipo do bloco: `tag`, `title`, `terminal`, `diff`, `code`, `metric`, `bars`, `cta`, `badge`, `line-chart`, `donut`, `halftone-sphere`, `iso-stack`, `glass-card`.
  - `effect` (`string?`) — efeito textual/entrada (ex.: `maskReveal`, `charStagger`, `typewriter`, `scrambleDecode`, `trackingCollapse`, `highlightSweep`).
  - `transition` (`string?`) — transição aplicada ao bloco (`scan-wipe`, `block-glitch`, `iris-square`, `shutter`, `terminal-clear`, `tab-switch`, `split-slide`).
  - `camera` (`string?`) — movimento de câmera (`snap-zoom`, `handheld-noise`, `pan-lock`, `focus-pull`, `split-view`).
  - `sfx` (`string?`) — SFX disparado no início do bloco (`key-click`, `terminal-beep`, `relay-tick`, `glitch-burst`).
  - `payload` (`object`) — posicionamento na grade (`row`, `col`, `colSpan`, `yFrac`) e dados do `kind` (`label`, `text`, `title`, `command`, `output`, `minus`, `plus`, `lines`, `highlightLine`, `from`, `to`, `suffix`, `items`, `positive`, além de parâmetros específicos de gráficos, `halftone-sphere`, `iso-stack` e `glass-card`).

```json
{
  "template": "custom",
  "palette": "fosforo",
  "format": "vertical",
  "duration": 10.0,
  "blocks": [
    {
      "start": 0.0,
      "end": 3.5,
      "kind": "tag",
      "sfx": "terminal-beep",
      "payload": {
        "row": 1.0,
        "label": "01 / DIAGNÓSTICO"
      }
    },
    {
      "start": 0.2,
      "end": 3.5,
      "kind": "title",
      "effect": "maskReveal",
      "camera": "snap-zoom",
      "transition": "scan-wipe",
      "payload": {
        "row": 2.0,
        "text": "Seu build caiu pela metade."
      }
    },
    {
      "start": 3.5,
      "end": 10.0,
      "kind": "metric",
      "sfx": "relay-tick",
      "payload": {
        "row": 3.0,
        "label": "TEMPO DE BUILD",
        "from": 180,
        "to": 42,
        "suffix": "s"
      }
    },
    {
      "start": 5.0,
      "end": 10.0,
      "kind": "badge",
      "sfx": "key-click",
      "payload": {
        "row": 5.5,
        "label": "-76% BUILD",
        "positive": true
      }
    },
    {
      "start": 6.8,
      "end": 10.0,
      "kind": "cta",
      "effect": "typewriter",
      "payload": {
        "row": 8.5,
        "text": "> cache incremental ativado_"
      }
    }
  ]
}
```

### 4.2. `motion-forge.theme.json` (Identidade Visual & Física)

```json
{
  "palette": "fosforo",
  "template": "benchmark",
  "format": "vertical",
  "headingFont": "Space Grotesk",
  "monoFont": "JetBrains Mono",
  "background": "#0A0F0A",
  "foreground": "#D8F5D0",
  "accent": "#39FF88",
  "error": "#FF4D4D",
  "textures": {
    "dotGrid": true,
    "scanlines": false,
    "filmNoise": true,
    "crtVignette": false,
    "gridPulse": true
  },
  "motion": {
    "springStiffness": 260,
    "springDamping": 24,
    "snapZoom": true,
    "handheldNoise": false
  },
  "preview": {
    "width": 720,
    "height": 1280,
    "fps": 24,
    "badge": "FORGE DRAFT"
  }
}
```

### 4.3. `motion-forge.sound.json` (Mixagem, Loudness & SFX)

```json
{
  "masterVolume": 0.85,
  "voiceVolumeDb": 0,
  "musicTrack": "assets/audio/music.mp3",
  "musicGainDb": -16,
  "duckingDb": -10,
  "fadeInSec": 0.25,
  "fadeOutSec": 0.6,
  "targetLufs": -14,
  "truePeakDb": -1.5,
  "sfxEnabled": true,
  "sfxVolumeDb": -6,
  "sfxToggles": {
    "keyClick": true,
    "terminalBeep": true,
    "relayTick": true,
    "glitchBurst": false
  }
}
```

### 4.4. `briefing.md` (Roteiro e Direção)

Armazena objetivo do vídeo, público-alvo, texto da locução, marcações de tempo e notas de revisão. O estúdio exibe e sincroniza esse arquivo diretamente na aba `Briefing`.

---

## 5. Fluxo de Produção em 4 Fases

### Fase 1 — Briefing & Config
1. Leia `.motion-forge/context.md` e `briefing.md` (ou crie `briefing.md` alinhando tema, público, duração e formato: `vertical`, `horizontal` ou `square`).
2. Crie ou atualize `motion-forge.theme.json` e `motion-forge.sound.json` conforme a paleta, texturas e mixagem (`-14 LUFS`, trilha com ducking abaixo da voz).

### Fase 2 — Composição da Cena & Áudio
1. Crie ou edite `motion-forge.scene.json` escolhendo um dos 12 modelos (`benchmark`, `commit`, `bug-hunt`, `stack-compare`, `deploy`, `brand-anchor`, `bento-hub`, `app-flow`, `saas-tour`, `kinetic-cube`, `iso-edge`, `halftone-reel`) com `data` customizado, ou `template: "custom"` com `blocks[]` declarativos.
2. Para locução:
   - Use o gerador de TTS integrado do estúdio Flutter (preferências controláveis via `update_voice` em `.motion-forge/commands.jsonl`), ou processe arquivos de voz em `assets/audio/` com os utilitários opcionais:
     - Extrair timestamps por palavra (`faster-whisper`):
       ```powershell
       python skill\scripts\transcrever_palavras.py --audio assets\audio\vo.mp3 --language pt
       ```
     - Encurtar pausas longas preservando os timestamps:
       ```powershell
       python skill\scripts\cortar_pausas.py --audio assets\audio\vo.wav --timestamps assets\audio\vo_timestamps.json --max-silence-ms 350 --keep-silence-ms 160
       ```
     - Medir contorno tonal no fim de cada frase (opcional):
       ```powershell
       python skill\scripts\medir_tom.py --audio assets\audio\vo.wav --timestamps assets\audio\vo_timestamps.json
       ```

### Fase 3 — Preview ao Vivo no Canvas Nativo
1. Direcione o usuário para o **Canvas Nativo** do app Flutter acrescentando uma linha em `.motion-forge/commands.jsonl`:
   ```json
   {"action":"focus_tab","tab":"canvas"}
   ```
2. Inspecione em modo **Draft** (`720×1280 @ 24fps`, selo `FORGE DRAFT`) diretamente na aba `Canvas`:
   - Confira o 1º quadro, o último quadro e as *safe zones* verticais.
   - Ajuste tempos, textos e física diretamente em `motion-forge.scene.json` e `motion-forge.theme.json` — o Canvas recarrega automaticamente.

### Fase 4 — Exportação Nativa MP4 & Conferência
1. Dispare a exportação final (`1080×1920 @ 30fps`) diretamente pelo app Flutter; o render nativo grava o MP4 final em `out/`.
2. Opcionalmente, valide streams, decodificação, folha de quadros (`.conferencia.jpg`) e níveis de áudio com:
   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File skill\scripts\conferir.ps1 -Arquivo "out\render.mp4" -Final
   ```
3. Selecione o vídeo pronto na biblioteca do estúdio via `.motion-forge/commands.jsonl`:
   ```json
   {"action":"select_media","path":"out/render.mp4"}
   ```

---

## 6. Protocolo de Integração com o App Desktop (`.motion-forge/`)

- **Estado atual (`.motion-forge/state.json`):** somente leitura pelo agente; informa `selectedMedia`, `favoriteMedia`, `deliveries` e `voicePreferences`.
- **Comandos para o estúdio (`.motion-forge/commands.jsonl`):** anexe uma linha JSON por comando:
  - `{"action":"focus_tab","tab":"canvas"}` (`briefing` | `canvas` | `results` — o **Canvas** reúne o Estúdio Ao Vivo e o inspetor de Cena, Visual, Som e Voz)
  - `{"action":"select_media","path":"out/render.mp4"}`
  - `{"action":"open_tab","path":"C:/caminho/projeto","name":"Nome"}`
  - `{"action":"update_voice","locale":"pt-BR","voice":"pt-BR-AntonioNeural","rate":"+14%","pitch":"+0Hz","volume":"+0%","phonetic":true,"normalize":true,"master":false}`
- **Diretórios padrão:**
  - Vídeos finais e rascunhos em `out/`
  - Locuções, músicas e `*_timestamps.json` em `assets/audio/`
  - Múltiplas entregas/formatos no mesmo projeto em subpastas dedicadas (`vertical-9x16/out/`, `horizontal-16x9/out/`).
- **Comunicação com o usuário:** use linguagem natural de produção de vídeo; oriente o usuário a conferir o resultado direto na aba `Canvas` ou `Resultados` do estúdio.
