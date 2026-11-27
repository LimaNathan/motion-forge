import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../../models/delivery_context.dart';
import '../../../models/project_session.dart';
import '../../../providers/sessions_provider.dart';
import '../../../services/skill_config_parser.dart';
import '../../../theme/motion_forge_theme.dart';
import 'adjustment_widgets.dart';

/// Sound & Mixing (`motion-forge.sound.json`) section inside the Studio Adjustments tab.
class SoundAdjustmentsSection extends ConsumerStatefulWidget {
  const SoundAdjustmentsSection({
    super.key,
    required this.session,
    this.delivery,
  });

  final ProjectSession session;
  final DeliveryContext? delivery;

  @override
  ConsumerState<SoundAdjustmentsSection> createState() =>
      _SoundAdjustmentsSectionState();
}

class _SoundAdjustmentsSectionState
    extends ConsumerState<SoundAdjustmentsSection> {
  static const List<(String, String)> _sfxToggleLabels = [
    ('keyClick', 'Clique de tecla (keyClick)'),
    ('terminalBeep', 'Bipe de terminal (terminalBeep)'),
    ('relayTick', 'Pulso de relé (relayTick)'),
    ('glitchBurst', 'Pulso glitch (glitchBurst)'),
  ];

  String? _loadedSoundPath;
  ForgeSoundConfig? _soundConfig;
  bool _savingSound = false;
  bool _creatingSound = false;
  String? _soundMixFeedback;

  final TextEditingController _musicTrackController = TextEditingController();

  String? get _resolvedSoundPath =>
      widget.delivery?.soundConfigPath ?? widget.session.soundConfigPath;

  @override
  void initState() {
    super.initState();
    unawaited(_loadSoundIfNeeded(_resolvedSoundPath));
  }

  @override
  void didUpdateWidget(covariant SoundAdjustmentsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldPath =
        oldWidget.delivery?.soundConfigPath ?? oldWidget.session.soundConfigPath;
    final nextPath = _resolvedSoundPath;
    if (nextPath != oldPath) {
      unawaited(_loadSoundIfNeeded(nextPath));
    }
  }

  @override
  void dispose() {
    _musicTrackController.dispose();
    super.dispose();
  }

  Future<void> _loadSoundIfNeeded(String? path) async {
    if (path == null) {
      if (mounted) {
        setState(() {
          _loadedSoundPath = null;
          _soundConfig = null;
        });
      }
      return;
    }
    if (path == _loadedSoundPath && _soundConfig != null) return;

    try {
      final content = await File(path).readAsString();
      final parsed = SkillConfigParser.parseSoundJson(content);
      if (!mounted) return;
      setState(() {
        _loadedSoundPath = path;
        _soundConfig = parsed;
        _musicTrackController.text = parsed.musicTrack;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadedSoundPath = path;
        _soundConfig = null;
      });
    }
  }

  Future<void> _createDefaultSound() async {
    if (_creatingSound) return;
    final targetDir =
        widget.delivery?.directoryPath ?? widget.session.projectPath;
    final soundPath = p.join(targetDir, 'motion-forge.sound.json');

    setState(() => _creatingSound = true);
    try {
      final file = File(soundPath);
      await file.parent.create(recursive: true);
      await file.writeAsString(SkillConfigParser.defaultSoundJson());
      await ref.read(sessionsProvider.notifier).refreshProject(widget.session.id);
      await _loadSoundIfNeeded(soundPath);
      if (!mounted) return;
      setState(() => _creatingSound = false);
      showAdjustmentSnack(context, 'Configuração de som criada com sucesso.');
    } catch (e) {
      if (!mounted) return;
      setState(() => _creatingSound = false);
      showAdjustmentSnack(context, 'Erro ao criar configuração de som: $e');
    }
  }

  Future<void> _saveSound() async {
    final path = _resolvedSoundPath ?? _loadedSoundPath;
    final current = _soundConfig;
    if (path == null || current == null) return;

    final track = _musicTrackController.text.trim();
    final updated = current.copyWith(
      musicTrack: track.isEmpty ? current.musicTrack : track,
    );

    setState(() => _savingSound = true);
    try {
      final file = File(path);
      final nextContent = SkillConfigParser.serializeSoundJson(updated);
      await file.writeAsString(nextContent);
      await ref.read(sessionsProvider.notifier).refreshProject(widget.session.id);
      if (!mounted) return;
      setState(() {
        _soundConfig = updated;
        _savingSound = false;
      });
      showAdjustmentSnack(context, 'Mixagem salva com sucesso.');
    } catch (e) {
      if (!mounted) return;
      setState(() => _savingSound = false);
      showAdjustmentSnack(context, 'Erro ao salvar mixagem: $e');
    }
  }

  void _applySoundMix() {
    final pty = ref
        .read(sessionsProvider.notifier)
        .getPtyController(widget.session.id);
    if (pty == null || !pty.isRunning) {
      setState(() {
        _soundMixFeedback =
            'O terminal do assistente não está ativo nesta sessão. Salve a mixagem e peça ao assistente para aplicá-la quando iniciar a sessão.';
      });
      showAdjustmentSnack(
        context,
        'Terminal do assistente indisponível no momento.',
      );
      return;
    }

    pty.writeCommand(
      'Aplique a mixagem de áudio atualizada conforme motion-forge.sound.json da entrega atual.',
    );
    setState(() {
      _soundMixFeedback =
          'Instrução enviada ao assistente para aplicar a mixagem de áudio.';
    });
    showAdjustmentSnack(
      context,
      'Solicitação de mixagem enviada ao assistente.',
    );
  }

  void _openCanvasTab() {
    ref
        .read(sessionsProvider.notifier)
        .setStudioTab(widget.session.id, StudioTab.canvas);
  }

  void _updateSfxToggle(ForgeSoundConfig config, String key, bool value) {
    final nextToggles = Map<String, bool>.from(config.sfxToggles);
    nextToggles[key] = value;
    setState(() {
      _soundConfig = config.copyWith(
        sfxToggles: Map<String, bool>.unmodifiable(nextToggles),
      );
    });
  }

  static String _formatDb(double value, {String unit = 'dB'}) {
    final sign = value > 0 ? '+' : '';
    return '$sign${value.toStringAsFixed(1)} $unit';
  }

  @override
  Widget build(BuildContext context) {
    final soundPath = _resolvedSoundPath;
    final sound = _soundConfig;

    if ((soundPath == null && _loadedSoundPath == null) || sound == null) {
      return MissingConfigState(
        icon: Icons.graphic_eq,
        title: soundPath == null
            ? 'Mixagem de som ainda não configurada'
            : 'Não foi possível ler a mixagem de som',
        subtitle: soundPath == null
            ? 'Crie o arquivo motion-forge.sound.json agora ou aguarde o assistente preparar a trilha e os SFX técnicos.'
            : 'Verifique se o arquivo motion-forge.sound.json está válido e recarregue para continuar.',
        primaryLabel: soundPath == null
            ? (_creatingSound ? 'Criando...' : 'Criar Configuração de Som')
            : null,
        primaryIcon: Icons.add_circle_outline,
        onPrimaryAction:
            soundPath == null && !_creatingSound ? _createDefaultSound : null,
        onReload: () =>
            ref.read(sessionsProvider.notifier).refreshProject(widget.session.id),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: MotionForgeColors.textPrimary,
              side: const BorderSide(color: MotionForgeColors.accent),
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
            onPressed: _openCanvasTab,
            icon: const Icon(
              Icons.movie_creation_outlined,
              size: 18,
              color: MotionForgeColors.accent,
            ),
            label: const Text('Abrir no Canvas'),
          ),
          const SizedBox(height: 16),
          const Text(
            'Master & Voz',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: MotionForgeColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          AdjustmentSliderRow(
            label: 'Volume Master',
            valueText: '${(sound.masterVolume * 100).round()}%',
            value: sound.masterVolume.clamp(0.0, 1.0),
            min: 0.0,
            max: 1.0,
            divisions: 20,
            onChanged: (v) => setState(
              () => _soundConfig = sound.copyWith(masterVolume: v),
            ),
          ),
          AdjustmentSliderRow(
            label: 'Volume da Locução',
            valueText: _formatDb(sound.voiceVolumeDb),
            value: sound.voiceVolumeDb.clamp(-12.0, 12.0),
            min: -12.0,
            max: 12.0,
            divisions: 48,
            onChanged: (v) => setState(
              () => _soundConfig = sound.copyWith(voiceVolumeDb: v),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Trilha & Ducking',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: MotionForgeColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          AdjustmentLabeledField(
            label: 'Arquivo da Trilha',
            child: TextField(
              controller: _musicTrackController,
              style: const TextStyle(fontSize: 12.5),
              decoration: const InputDecoration(
                hintText: 'assets/audio/music.mp3',
              ),
            ),
          ),
          const SizedBox(height: 10),
          AdjustmentSliderRow(
            label: 'Ganho da Música',
            valueText: _formatDb(sound.musicGainDb),
            value: sound.musicGainDb.clamp(-30.0, 0.0),
            min: -30.0,
            max: 0.0,
            divisions: 60,
            onChanged: (v) => setState(
              () => _soundConfig = sound.copyWith(musicGainDb: v),
            ),
          ),
          AdjustmentSliderRow(
            label: 'Ducking na fala',
            valueText: _formatDb(sound.duckingDb),
            value: sound.duckingDb.clamp(-24.0, 0.0),
            min: -24.0,
            max: 0.0,
            divisions: 48,
            onChanged: (v) => setState(
              () => _soundConfig = sound.copyWith(duckingDb: v),
            ),
          ),
          AdjustmentSliderRow(
            label: 'Fade In',
            valueText: '${sound.fadeInSec.toStringAsFixed(2)} s',
            value: sound.fadeInSec.clamp(0.0, 3.0),
            min: 0.0,
            max: 3.0,
            divisions: 30,
            onChanged: (v) => setState(
              () => _soundConfig = sound.copyWith(fadeInSec: v),
            ),
          ),
          AdjustmentSliderRow(
            label: 'Fade Out',
            valueText: '${sound.fadeOutSec.toStringAsFixed(2)} s',
            value: sound.fadeOutSec.clamp(0.0, 3.0),
            min: 0.0,
            max: 3.0,
            divisions: 30,
            onChanged: (v) => setState(
              () => _soundConfig = sound.copyWith(fadeOutSec: v),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Loudness',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: MotionForgeColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          AdjustmentSliderRow(
            label: 'Alvo Integrado (LUFS)',
            valueText: '${sound.targetLufs.toStringAsFixed(1)} LUFS',
            value: sound.targetLufs.clamp(-24.0, -6.0),
            min: -24.0,
            max: -6.0,
            divisions: 36,
            onChanged: (v) => setState(
              () => _soundConfig = sound.copyWith(targetLufs: v),
            ),
          ),
          AdjustmentSliderRow(
            label: 'True Peak Máximo',
            valueText: _formatDb(sound.truePeakDb, unit: 'dBTP'),
            value: sound.truePeakDb.clamp(-6.0, 0.0),
            min: -6.0,
            max: 0.0,
            divisions: 24,
            onChanged: (v) => setState(
              () => _soundConfig = sound.copyWith(truePeakDb: v),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'SFX Técnicos',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: MotionForgeColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: MotionForgeColors.bgSurface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: MotionForgeColors.border),
            ),
            child: Column(
              children: [
                AdjustmentSwitchRow(
                  label: 'Ativar SFX técnicos',
                  value: sound.sfxEnabled,
                  onChanged: (v) => setState(
                    () => _soundConfig = sound.copyWith(sfxEnabled: v),
                  ),
                ),
                for (final toggle in _sfxToggleLabels) ...[
                  const Divider(),
                  AdjustmentSwitchRow(
                    label: toggle.$2,
                    value: sound.sfxToggles[toggle.$1] ?? false,
                    onChanged: sound.sfxEnabled
                        ? (v) => _updateSfxToggle(sound, toggle.$1, v)
                        : null,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          AdjustmentSliderRow(
            label: 'Volume dos SFX',
            valueText: _formatDb(sound.sfxVolumeDb),
            value: sound.sfxVolumeDb.clamp(-24.0, 6.0),
            min: -24.0,
            max: 6.0,
            divisions: 60,
            onChanged: (v) => setState(
              () => _soundConfig = sound.copyWith(sfxVolumeDb: v),
            ),
          ),
          if (_soundMixFeedback != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: MotionForgeColors.bgSurface,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: MotionForgeColors.border),
              ),
              child: Text(
                _soundMixFeedback!,
                style: const TextStyle(
                  fontSize: 12,
                  color: MotionForgeColors.textSecondary,
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: MotionForgeColors.accent,
                    foregroundColor: MotionForgeColors.textPrimary,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                  ),
                  onPressed: _savingSound ? null : _saveSound,
                  icon: const Icon(Icons.save_outlined, size: 17),
                  label: Text(_savingSound ? 'Salvando...' : 'Salvar Mixagem'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: MotionForgeColors.textPrimary,
                    side: const BorderSide(
                      color: MotionForgeColors.borderStrong,
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                  ),
                  onPressed: _applySoundMix,
                  icon: const Icon(Icons.play_circle_outline, size: 17),
                  label: const Text('Aplicar Mixagem de Áudio'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
