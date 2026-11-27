---
name: motion-forge
description: Skill oficial do Motion Forge 100% Flutter Nativo para criar, configurar, pré-visualizar e exportar vídeos de motion graphics técnicos (MOLA + MÁSCARA + GRADE) via contratos JSON declarativos e integração direta com o estúdio desktop. Multi-harness (Claude Code, Antigravity, OpenAI Codex e Gemini CLI).
---

# Motion Forge — Skill Oficial (Flutter Nativo)

Guia de produção para agentes de CLI operarem o **Motion Forge** em arquitetura **100% Flutter Desktop Nativo** — sem escrever HTML, CSS ou JavaScript, sem subir servidores locais e sem depender de navegador.

Compatível com **Claude Code**, **Antigravity**, **OpenAI Codex** e **Gemini CLI**.

---

## 1. Identidade Visual (`MOLA + MÁSCARA + GRADE`)

- **Pilares:**
  - **MOLA:** elementos, contadores e barras assentam com física analítica determinística (`springStiffness`, `springDamping`).
  - **MÁSCARA:** chamadas e blocos de texto entram recortados por máscara retangular direcional (`maskReveal`).
  - **GRADE:** layout modular responsivo com margens de segurança (*safe zones*) para Reels/Shorts, horizontal e quadrado.
- **Tipografia oficial:**
  - Títulos e chamadas: `Space Grotesk` ou `Sora` (`headingFont`).
  - Código, tags, métricas e terminais: `JetBrains Mono` (`monoFont`).
  - Caso precise baixar/instalar fontes localmente no workspace, use `skill/scripts/instalar-fontes.ps1`.
- **4 Paletas oficiais:**

| ID | Nome | Fundo (`background`) | Texto (`foreground`) | Destaque (`accent`) | Erro (`error`) |
|---|---|---|---|---|---|
| `fosforo` | Fósforo | `#0A0F0A` | `#D8F5D0` | `#39FF88` | `#FF4D4D` |
| `ambar` | Âmbar | `#120D06` | `#F5E6CC` | `#FFB020` | `#FF4D4D` |
| `papel-tecnico` | Papel Técnico | `#F3F1EA` | `#141414` | `#FF5B1F` | `#D92D20` |
| `ciano` | Ciano | `#06121A` | `#E6F6FF` | `#22D3EE` | `#FF4D4D` |

- **5 Texturas técnicas:** `dotGrid`, `scanlines`, `filmNoise`, `crtVignette`, `gridPulse` (sem glow difuso nem vidro fosco).
- **4 SFX mecânicos sintetizados:** `key-click`, `terminal-beep`, `relay-tick`, `glitch-burst`.
- **Regras de composição:**
  - Texto dentro da grade, alinhado à esquerda (exceto métricas gigantes de impacto).
  - Um efeito forte por vez em cada bloco narrativo.
  - Cada troca de bloco dispara um SFX curto mecânico (`relay-tick`, `terminal-beep`, `key-click` ou `glitch-burst`).
  - Câmera quase fixa, usando no máximo um `snap-zoom` por bloco.

---

## 2. Catálogo de Efeitos, Transições e Câmera

Use os nomes exatos abaixo nos arquivos `motion-forge.scene.json`:

- **Texto:** `maskReveal`, `charStagger`, `typewriter`, `scrambleDecode`, `trackingCollapse`, `strikeThrough`, `highlightSweep`, `caretBlink`.
- **Dados & Métricas:** `odometer`, `barRace`, `deltaBadge`, `sparklineDraw`.
- **Código & Terminal:** `lineNumberGutter`, `diffLineIn`, `syntaxFade`, `cursorJump`, `foldCollapse`, `errorSquiggle`.
- **Transições (7):** `scan-wipe`, `block-glitch`, `iris-square`, `shutter`, `terminal-clear`, `tab-switch`, `split-slide`.
- **Câmera (5):** `snap-zoom`, `handheld-noise`, `split-view`, `focus-pull`, `pan-lock`.

---

## 3. Os 5 Modelos Verticais (`1080×1920`, `12–14 s`)

| Modelo | Duração | Paleta Base | Narrativa & Efeitos |
|---|---|---|---|
| `benchmark` | `13s` | `fosforo` | Tag `[ 01 / PERFORMANCE ]` + comando com `typewriter` e `errorSquiggle` → `terminal-clear` → `diffLineIn` com `strikeThrough` e `lineNumberGutter` → `scan-wipe` → `odometer`, `barRace`, `deltaBadge` → CTA terminal. |
| `commit` | `14s` | `papel-tecnico` | Hook à esquerda (`maskReveal`, `highlightSweep`) → `shutter` → 3 passos numerados (`trackingCollapse`, `typewriter`, `maskReveal`) alternados com `tab-switch` → resumo empilhado com `snap-zoom`. |
| `bug-hunt` | `12s` | `ambar` | `ERROR` com `scrambleDecode` + `scanlines` → código em `syntaxFade` + `snap-zoom` + `focus-pull` + `errorSquiggle` → `block-glitch` → correção com `cursorJump` + `typewriter` → checklist + `deltaBadge` → fechamento. |
| `stack-compare` | `13s` | `ciano` | `split-slide` → X vs Y (`charStagger`) → 4 critérios (`barRace`, `odometer`, `highlightSweep`) → foco no vencedor (`pan-lock`, `focus-pull`) → veredito (`maskReveal`) → CTA. |
| `deploy` | `12s` | `fosforo` | Versão (`odometer`, `gridPulse`) → `iris-square` → changelog (`diffLineIn`) → `scan-wipe` → logs (`syntaxFade`) + barra 0→100% (`barRace`, `focus-pull`) → status final (`trackingCollapse`) → CTA. |

---

## 4. Contratos Declarativos do Workspace (Sem HTML/JS)

O agente cria e edita vídeos manipulando **4 arquivos** na raiz do projeto (ou na subpasta da entrega, ex.: `vertical-9x16/`):

### 4.1. `motion-forge.scene.json` (Cena & Roteiro Visual)

Você pode operar em dois modos:

#### Modo A — Customizando um dos 5 modelos oficiais (`template` + `data`)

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

Quando nenhum dos 5 modelos atender ao roteiro, defina `template: "custom"` e componha blocos sequenciais usando os efeitos, transições, câmeras e SFX do catálogo:

```json
{
  "template": "custom",
  "duration": 10.0,
  "blocks": [
    {
      "id": "hook",
      "start": 0.0,
      "end": 3.5,
      "tag": "01 / DIAGNÓSTICO",
      "camera": { "type": "snap-zoom", "startTime": 0.4, "fromScale": 1.0, "toScale": 1.06 },
      "transitionOut": { "type": "scan-wipe", "duration": 0.3, "axis": "x" },
      "sfx": [
        { "time": 0.05, "type": "terminal-beep", "gain": 0.3 },
        { "time": 3.2, "type": "relay-tick", "gain": 0.45 }
      ],
      "elements": [
        {
          "effect": "maskReveal",
          "text": "Seu build caiu pela metade.",
          "y": 0.24,
          "fontSize": 68,
          "start": 0.15,
          "end": 1.1
        },
        {
          "effect": "sparklineDraw",
          "values": [12, 18, 22, 49, 64, 91],
          "y": 0.48,
          "start": 1.0,
          "end": 2.6
        }
      ]
    },
    {
      "id": "metric",
      "start": 3.5,
      "end": 10.0,
      "tag": "02 / RESULTADO",
      "sfx": [
        { "time": 3.7, "type": "key-click", "gain": 0.28 }
      ],
      "elements": [
        {
          "effect": "odometer",
          "from": 180,
          "to": 42,
          "suffix": "s",
          "y": 0.28,
          "fontSize": 140,
          "start": 3.6,
          "end": 5.4
        },
        {
          "effect": "deltaBadge",
          "text": "-76% BUILD",
          "variant": "positive",
          "crosshairs": true,
          "y": 0.48,
          "start": 5.1,
          "end": 6.2
        },
        {
          "effect": "typewriter",
          "text": "> cache incremental ativado_",
          "y": 0.82,
          "start": 7.0,
          "end": 9.2
        }
      ]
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
1. Crie ou edite `motion-forge.scene.json` escolhendo um dos 5 modelos (`benchmark`, `commit`, `bug-hunt`, `stack-compare`, `deploy`) com `data` customizado, ou `template: "custom"` com `blocks[]` declarativos.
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
