import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:path/path.dart' as p;

import '../../models/project_session.dart';
import '../../providers/sessions_provider.dart';
import '../../theme/motion_forge_theme.dart';

/// Studio Briefing tab: edits `<projectPath>/briefing.md` and sends it to the active CLI agent.
class BriefingTab extends ConsumerStatefulWidget {
  const BriefingTab({super.key, required this.session});

  final ProjectSession session;

  @override
  ConsumerState<BriefingTab> createState() => _BriefingTabState();
}

class _BriefingTabState extends ConsumerState<BriefingTab> {
  static const String _briefingTemplate = '''# Briefing Motion Forge

- **Modelo:** `benchmark`
- **Formato:** 1080×1920 (`vertical` 9:16) · 24 fps · ~22 s
- **Paleta:** `Fósforo` (`#0A0F0A` fundo · `#D8F5D0` texto · `#39FF88` destaque · `#FF4D4D` erro)
- **Fontes:** `Space Grotesk` (títulos) + `JetBrains Mono` (código, métricas e HUD)
- **Linguagem:** `MOLA + MÁSCARA + GRADE`
- **Áudio:** Locução PT-BR (`pt-BR-AntonioNeural`, +14%) + trilha + SFX técnicos (`keyClick`, `terminalBeep`, `relayTick`)

---

## CENA 1 · 0.0–4.5s · Hook (Terminal & Diff)

- **Fundo:** `#0A0F0A` com grade pontilhada (`dotGrid`) e pulso sutil (`gridPulse`)
- **Efeito:** `typewriter` + `diff-line-in`
- **Texto principal (`Space Grotesk`):** "Seu build demorava"
- **Métrica (`JetBrains Mono`):** `42.8s -> 3.1s` (destaque `#39FF88`)
- **SFX:** `keyClick` na digitação + `terminalBeep` na confirmação

---

## CENA 2 · 4.5–12.0s · Comparativo de Benchmark

- **Fundo:** `#0A0F0A` com ruído de filme (`filmNoise`) e máscara `scan-wipe`
- **Efeito:** `odometer` nos números + `bar-race` comparando baseline (`#FF4D4D`) vs otimizado (`#39FF88`)
- **Física:** mola firme (`springStiffness: 260`, `springDamping: 24`, `snapZoom: true`)
- **SFX:** `relayTick` sincronizado com os degraus do gráfico

---

## CENA 3 · 12.0–22.0s · Prova & CTA

- **Fundo:** grade técnica limpa com badge `FORGE DRAFT`
- **Efeito:** `diff-line-in` no comando final + `scan-wipe` de fechamento
- **CTA (`JetBrains Mono`):** `> salve para o próximo refactor_`
- **SFX:** `terminalBeep` no encerramento + fade suave na trilha
''';

  final TextEditingController _editorController = TextEditingController();
  bool _isDirty = false;
  bool _isSaving = false;
  String? _loadedProjectPath;

  String get _briefingPath =>
      p.join(widget.session.projectPath, 'briefing.md');

  @override
  void initState() {
    super.initState();
    unawaited(_loadBriefing());
  }

  @override
  void didUpdateWidget(covariant BriefingTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.session.projectPath != oldWidget.session.projectPath ||
        (!_isDirty &&
            widget.session.briefingFilePath !=
                oldWidget.session.briefingFilePath)) {
      unawaited(_loadBriefing());
    }
  }

  @override
  void dispose() {
    _editorController.dispose();
    super.dispose();
  }

  Future<void> _loadBriefing() async {
    _loadedProjectPath = widget.session.projectPath;
    final file = File(_briefingPath);
    if (!await file.exists()) {
      if (mounted && !_isDirty) {
        setState(() {
          _editorController.text = '';
          _isDirty = false;
        });
      }
      return;
    }

    try {
      final content = await file.readAsString();
      if (!mounted || _loadedProjectPath != widget.session.projectPath) return;
      setState(() {
        _editorController.text = content;
        _isDirty = false;
      });
    } catch (_) {}
  }

  Future<bool> _saveBriefing() async {
    setState(() => _isSaving = true);
    try {
      final file = File(_briefingPath);
      await file.writeAsString(_editorController.text);
      await ref.read(sessionsProvider.notifier).refreshProject(widget.session.id);
      if (!mounted) return false;
      setState(() {
        _isDirty = false;
        _isSaving = false;
      });
      _showSnack('briefing.md salvo com sucesso.');
      return true;
    } catch (e) {
      if (!mounted) return false;
      setState(() => _isSaving = false);
      _showSnack('Erro ao salvar briefing.md: $e');
      return false;
    }
  }

  Future<void> _sendToAgent() async {
    final saved = await _saveBriefing();
    if (!saved || !mounted) return;

    final pty = ref
        .read(sessionsProvider.notifier)
        .getPtyController(widget.session.id);
    if (pty == null || !pty.isRunning) {
      _showSnack('Terminal PTY não está ativo nesta sessão.');
      return;
    }

    pty.writeCommand(
      'Leia o arquivo briefing.md na pasta do projeto e crie ou atualize os arquivos motion-forge.scene.json e motion-forge.theme.json na entrega ativa seguindo as especificações e cenas descritas.',
    );
    ref
        .read(sessionsProvider.notifier)
        .setStudioTab(widget.session.id, StudioTab.canvas);
    _showSnack('Briefing enviado para o agente — abrindo Canvas.');
  }

  void _insertTemplate() {
    setState(() {
      _editorController.text = _briefingTemplate;
      _isDirty = true;
    });
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.description_outlined,
                size: 16,
                color: MotionForgeColors.accent,
              ),
              const SizedBox(width: 8),
              const Text(
                'briefing.md',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: MotionForgeColors.textPrimary,
                ),
              ),
              if (_isDirty) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: MotionForgeColors.warning.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'não salvo',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: MotionForgeColors.warning,
                    ),
                  ),
                ),
              ],
              const Spacer(),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: MotionForgeColors.textPrimary,
                  side: const BorderSide(color: MotionForgeColors.borderStrong),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                ),
                onPressed: _insertTemplate,
                icon: const Icon(Icons.auto_awesome_outlined, size: 15),
                label: const Text(
                  'Inserir Modelo de Briefing',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: MotionForgeColors.bgSurface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: MotionForgeColors.border),
              ),
              child: TextField(
                controller: _editorController,
                maxLines: null,
                expands: true,
                textAlignVertical: TextAlignVertical.top,
                onChanged: (_) {
                  if (!_isDirty) {
                    setState(() => _isDirty = true);
                  }
                },
                style: GoogleFonts.jetBrainsMono(
                  fontSize: 12.5,
                  height: 1.55,
                  color: MotionForgeColors.textPrimary,
                ),
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  contentPadding: EdgeInsets.all(14),
                  hintText:
                      'Escreva o roteiro e direção do vídeo em Markdown ou clique em "Inserir Modelo de Briefing"...',
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: MotionForgeColors.textPrimary,
                  side: const BorderSide(color: MotionForgeColors.borderStrong),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                ),
                onPressed: _isSaving ? null : _saveBriefing,
                icon: const Icon(Icons.save_outlined, size: 17),
                label: Text(_isSaving ? 'Salvando...' : 'Salvar'),
              ),
              const SizedBox(width: 10),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: MotionForgeColors.accent,
                  foregroundColor: MotionForgeColors.textPrimary,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 12,
                  ),
                ),
                onPressed: _isSaving ? null : _sendToAgent,
                icon: const Icon(Icons.send_rounded, size: 17),
                label: const Text(
                  'Enviar para o Agente',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
