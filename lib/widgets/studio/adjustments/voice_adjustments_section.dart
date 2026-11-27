import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../../models/delivery_context.dart';
import '../../../models/media_item.dart';
import '../../../models/project_session.dart';
import '../../../models/voice_preferences.dart';
import '../../../providers/sessions_provider.dart';
import '../../../services/ffmpeg_installer_service.dart';
import '../../../services/harness_detector_service.dart';
import '../../../services/tts_service.dart';
import '../../../theme/motion_forge_theme.dart';
import 'adjustment_widgets.dart';

/// Shared [TtsService] provider (overridable in tests).
final ttsServiceProvider = Provider<TtsService>((ref) => TtsService());

/// Shared [FfmpegInstallerService] provider (overridable in tests).
final ffmpegInstallerServiceProvider = Provider<FfmpegInstallerService>(
  (ref) => const FfmpegInstallerService(),
);

class _ActiveVoiceInfo {
  const _ActiveVoiceInfo({
    this.voice,
    this.rate,
    this.pitch,
    this.volume,
    this.phoneticEnabled,
    this.masteredLufs,
    this.originalText,
    this.duration,
    this.wordCount,
  });

  final String? voice;
  final String? rate;
  final String? pitch;
  final String? volume;
  final bool? phoneticEnabled;
  final double? masteredLufs;
  final String? originalText;
  final double? duration;
  final int? wordCount;
}

/// Voice & Edge-TTS section inside the Studio Adjustments tab.
class VoiceAdjustmentsSection extends ConsumerStatefulWidget {
  const VoiceAdjustmentsSection({
    super.key,
    required this.session,
    this.delivery,
  });

  final ProjectSession session;
  final DeliveryContext? delivery;

  @override
  ConsumerState<VoiceAdjustmentsSection> createState() =>
      _VoiceAdjustmentsSectionState();
}

class _VoiceAdjustmentsSectionState
    extends ConsumerState<VoiceAdjustmentsSection> {
  static const List<String> _locales = ['pt-BR', 'en-US', 'es-ES', 'Todos'];

  TtsService get _ttsService => ref.read(ttsServiceProvider);

  List<VoiceOption> _voices = TtsService.fallbackVoices;
  bool _loadingVoices = false;
  String _selectedLocale = 'pt-BR';
  String _selectedVoice = 'pt-BR-AntonioNeural';
  double _ratePercent = 14;
  double _pitchHz = 0;
  double _volumePercent = 0;
  bool _phoneticPtBr = true;
  bool _normalizeParagraphs = true;
  bool _masterLufs = false;
  final TextEditingController _scriptController = TextEditingController();
  final TextEditingController _outputNameController = TextEditingController(
    text: 'vo.mp3',
  );
  bool _generatingTts = false;
  String? _ttsError;
  bool _installingFfmpeg = false;
  String _ffmpegInstallStage = '';
  double? _ffmpegInstallProgress;
  _ActiveVoiceInfo? _activeVoiceInfo;
  int _metadataLoadToken = 0;

  @override
  void initState() {
    super.initState();
    _applyVoicePreferences(widget.session.voicePreferences);
    _syncOutputNameFromDelivery(widget.delivery);
    unawaited(_loadVoices());
    unawaited(_loadDeliveryVoiceMetadata());
  }

  @override
  void didUpdateWidget(covariant VoiceAdjustmentsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    final sessionChanged = widget.session.id != oldWidget.session.id;
    final prefsChanged =
        widget.session.voicePreferences != oldWidget.session.voicePreferences;
    final deliveryChanged =
        widget.delivery?.id != oldWidget.delivery?.id ||
        widget.delivery?.voiceTimestampsPath !=
            oldWidget.delivery?.voiceTimestampsPath ||
        widget.delivery?.voiceAudioPath != oldWidget.delivery?.voiceAudioPath ||
        widget.delivery?.voiceScriptPath != oldWidget.delivery?.voiceScriptPath;

    if (sessionChanged || prefsChanged) {
      setState(() {
        _applyVoicePreferences(widget.session.voicePreferences);
      });
    }
    if (sessionChanged || deliveryChanged) {
      _syncOutputNameFromDelivery(widget.delivery);
      unawaited(_loadDeliveryVoiceMetadata());
    }
  }

  @override
  void dispose() {
    _scriptController.dispose();
    _outputNameController.dispose();
    super.dispose();
  }

  void _syncOutputNameFromDelivery(DeliveryContext? delivery) {
    final audioPath = delivery?.voiceAudioPath;
    _outputNameController.text =
        audioPath != null ? p.basename(audioPath) : 'vo.mp3';
  }

  static String? _deriveLocaleFromVoice(String? voice) {
    if (voice == null || voice.trim().isEmpty) return null;
    final parts = voice.trim().split('-');
    if (parts.length < 2) return null;
    return '${parts[0]}-${parts[1]}';
  }

  Future<void> _loadDeliveryVoiceMetadata() async {
    final token = ++_metadataLoadToken;
    final delivery = widget.delivery;

    if (delivery == null) {
      if (!mounted) return;
      setState(() {
        _activeVoiceInfo = null;
        _scriptController.text = '';
        _outputNameController.text = 'vo.mp3';
      });
      return;
    }

    _ActiveVoiceInfo? parsedInfo;
    final tsPath = delivery.voiceTimestampsPath;
    if (tsPath != null) {
      try {
        final tsFile = File(tsPath);
        if (await tsFile.exists()) {
          final decoded = jsonDecode(await tsFile.readAsString());
          if (decoded is Map<String, dynamic>) {
            parsedInfo = _ActiveVoiceInfo(
              voice: decoded['voice'] as String?,
              rate: decoded['rate'] as String?,
              pitch: decoded['pitch'] as String?,
              volume: decoded['volume'] as String?,
              phoneticEnabled: decoded['phonetic_enabled'] as bool?,
              masteredLufs: (decoded['mastered_lufs'] as num?)?.toDouble(),
              originalText: decoded['original_text'] as String?,
              duration: (decoded['duration'] as num?)?.toDouble(),
              wordCount: (decoded['word_count'] as num?)?.toInt(),
            );
          }
        }
      } catch (_) {}
    }

    var scriptText = parsedInfo?.originalText?.trim() ?? '';
    if (scriptText.isEmpty && delivery.voiceScriptPath != null) {
      try {
        final scriptFile = File(delivery.voiceScriptPath!);
        if (await scriptFile.exists()) {
          scriptText = (await scriptFile.readAsString()).trim();
        }
      } catch (_) {}
    }

    if (!mounted || token != _metadataLoadToken) return;

    setState(() {
      _activeVoiceInfo = parsedInfo;
      _scriptController.text = scriptText;
      _outputNameController.text = delivery.voiceAudioPath != null
          ? p.basename(delivery.voiceAudioPath!)
          : 'vo.mp3';

      if (parsedInfo != null) {
        final voice = parsedInfo.voice;
        if (voice != null && voice.isNotEmpty) {
          final derivedLocale = _deriveLocaleFromVoice(voice);
          _selectedLocale =
              derivedLocale != null && _locales.contains(derivedLocale)
                  ? derivedLocale
                  : 'Todos';
          _selectedVoice = voice;
        }
        if (parsedInfo.rate != null) {
          _ratePercent = _parseSignedValue(
            parsedInfo.rate!,
            fallback: 14,
            min: -50,
            max: 50,
          );
        }
        if (parsedInfo.pitch != null) {
          _pitchHz = _parseSignedValue(
            parsedInfo.pitch!,
            fallback: 0,
            min: -20,
            max: 20,
          );
        }
        if (parsedInfo.volume != null) {
          _volumePercent = _parseSignedValue(
            parsedInfo.volume!,
            fallback: 0,
            min: -50,
            max: 50,
          );
        }
        if (parsedInfo.phoneticEnabled != null) {
          _phoneticPtBr = parsedInfo.phoneticEnabled!;
        }
        _masterLufs = parsedInfo.masteredLufs != null;
      }
    });
  }

  void _applyVoicePreferences(VoicePreferences prefs) {
    _selectedLocale = _locales.contains(prefs.locale) ? prefs.locale : 'Todos';
    _selectedVoice = prefs.voice;
    _ratePercent = _parseSignedValue(prefs.rate, fallback: 14, min: -50, max: 50);
    _pitchHz = _parseSignedValue(prefs.pitch, fallback: 0, min: -20, max: 20);
    _volumePercent = _parseSignedValue(
      prefs.volume,
      fallback: 0,
      min: -50,
      max: 50,
    );
    _phoneticPtBr = prefs.phonetic;
    _normalizeParagraphs = prefs.normalize;
    _masterLufs = prefs.master;
  }

  void _pushVoicePreferences() {
    final next = VoicePreferences(
      locale: _selectedLocale,
      voice: _selectedVoice,
      rate: _formatSigned(_ratePercent.round(), '%'),
      pitch: _formatSigned(_pitchHz.round(), 'Hz'),
      volume: _formatSigned(_volumePercent.round(), '%'),
      phonetic: _phoneticPtBr,
      normalize: _normalizeParagraphs,
      master: _masterLufs,
    );
    ref
        .read(sessionsProvider.notifier)
        .updateVoicePreferences(widget.session.id, next);
  }

  Future<void> _loadVoices() async {
    setState(() => _loadingVoices = true);
    final loaded = await _ttsService.listVoices();
    if (!mounted) return;
    setState(() {
      _voices = loaded;
      _loadingVoices = false;
      _ensureValidSelectedVoice();
    });
  }

  List<VoiceOption> get _filteredVoices {
    final base = _selectedLocale == 'Todos'
        ? _voices
        : _voices
            .where(
              (v) => v.locale.toLowerCase() == _selectedLocale.toLowerCase(),
            )
            .toList();
    final list = base.isEmpty ? List<VoiceOption>.from(_voices) : List<VoiceOption>.from(base);
    if (_selectedVoice.isNotEmpty &&
        !list.any((v) => v.shortName == _selectedVoice) &&
        (_selectedLocale == 'Todos' ||
            _deriveLocaleFromVoice(_selectedVoice)?.toLowerCase() ==
                _selectedLocale.toLowerCase())) {
      final locale = _deriveLocaleFromVoice(_selectedVoice) ?? _selectedLocale;
      list.insert(
        0,
        VoiceOption(
          shortName: _selectedVoice,
          locale: locale,
          gender: 'Voice',
          friendlyName: _selectedVoice,
        ),
      );
    }
    return list;
  }

  void _ensureValidSelectedVoice() {
    final candidates = _filteredVoices;
    if (candidates.isEmpty) return;
    final exists = candidates.any((v) => v.shortName == _selectedVoice);
    if (!exists) {
      final antonio = candidates.where(
        (v) => v.shortName == 'pt-BR-AntonioNeural',
      );
      _selectedVoice = antonio.isNotEmpty
          ? antonio.first.shortName
          : candidates.first.shortName;
    }
  }

  static String _normalizePath(String rawPath) {
    return p.normalize(rawPath).replaceAll('\\', '/').toLowerCase();
  }

  Future<void> _listenActiveVoice() async {
    final targetPath = widget.delivery?.voiceAudioPath;
    if (targetPath == null) return;

    final notifier = ref.read(sessionsProvider.notifier);
    final normalizedTarget = _normalizePath(targetPath);

    MediaItem? findMatch(ProjectSession session) {
      for (final item in session.mediaItems) {
        if (_normalizePath(item.path) == normalizedTarget) {
          return item;
        }
      }
      return null;
    }

    var matched = findMatch(widget.session);
    if (matched == null) {
      await notifier.refreshProject(widget.session.id);
      if (!mounted) return;
      final sessions = ref.read(sessionsProvider).sessions;
      for (final s in sessions) {
        if (s.id == widget.session.id) {
          matched = findMatch(s);
          break;
        }
      }
    }

    if (matched != null) {
      notifier.selectMedia(widget.session.id, matched.id);
      notifier.setStudioTab(widget.session.id, StudioTab.results);
    } else if (mounted) {
      showAdjustmentSnack(
        context,
        'Áudio da locução não encontrado em Resultados.',
      );
    }
  }

  Future<void> _installFfmpeg() async {
    if (_installingFfmpeg) return;
    setState(() {
      _installingFfmpeg = true;
      _ffmpegInstallStage = 'Instalando FFmpeg...';
      _ffmpegInstallProgress = null;
    });

    final result = await ref.read(ffmpegInstallerServiceProvider).install(
      onProgress: (progress) {
        if (!mounted) return;
        setState(() {
          _ffmpegInstallStage = progress.stage;
          _ffmpegInstallProgress = progress.progress;
        });
      },
    );

    if (!mounted) return;
    if (result.installed) {
      await ref.read(environmentStatusProvider.notifier).refresh();
      if (!mounted) return;
      setState(() {
        _installingFfmpeg = false;
        _ffmpegInstallStage = '';
        _ffmpegInstallProgress = null;
      });
      showAdjustmentSnack(
        context,
        'FFmpeg instalado! Masterização (-14 LUFS) habilitada.',
      );
    } else {
      setState(() {
        _installingFfmpeg = false;
        _ffmpegInstallStage = '';
        _ffmpegInstallProgress = null;
      });
      showAdjustmentSnack(context, result.message);
    }
  }

  Future<void> _generateVoiceover(EnvironmentStatus? env) async {
    final text = _scriptController.text.trim();
    if (text.isEmpty) {
      setState(() => _ttsError = 'Digite o roteiro da locução antes de gerar.');
      return;
    }

    if (env == null || !env.hasPython || !env.hasEdgeTts) {
      setState(
        () => _ttsError =
            'Ambiente de voz indisponível (verifique Python e edge_tts).',
      );
      return;
    }

    var fileName = _outputNameController.text.trim();
    if (fileName.isEmpty) fileName = 'vo.mp3';
    if (!fileName.toLowerCase().endsWith('.mp3') &&
        !fileName.toLowerCase().endsWith('.wav')) {
      fileName = '$fileName.mp3';
    }

    final baseDir = widget.delivery?.directoryPath ?? widget.session.projectPath;
    final audioDir = Directory(p.join(baseDir, 'assets', 'audio'));
    if (!await audioDir.exists()) {
      await audioDir.create(recursive: true);
    }

    final outputPath = p.join(audioDir.path, fileName);
    final rateStr = _formatSigned(_ratePercent.round(), '%');
    final pitchStr = _formatSigned(_pitchHz.round(), 'Hz');
    final volumeStr = _formatSigned(_volumePercent.round(), '%');
    final canMaster = env.hasFfmpeg && _masterLufs;

    setState(() {
      _generatingTts = true;
      _ttsError = null;
    });

    final result = await _ttsService.generateVoiceover(
      text: text,
      outputPath: outputPath,
      voice: _selectedVoice,
      rate: rateStr,
      pitch: pitchStr,
      volume: volumeStr,
      noPhonetic: !_phoneticPtBr,
      noNormalize: !_normalizeParagraphs,
      master: canMaster,
    );

    if (!mounted) return;

    if (!result.success) {
      setState(() {
        _generatingTts = false;
        _ttsError = result.stderr.trim().isNotEmpty
            ? result.stderr.trim()
            : 'Não foi possível gerar a locução.';
      });
      return;
    }

    final scriptPath = widget.delivery?.voiceScriptPath;
    if (scriptPath != null) {
      try {
        await File(scriptPath).writeAsString('$text\n');
      } catch (_) {}
    }

    final notifier = ref.read(sessionsProvider.notifier);
    await notifier.refreshProject(widget.session.id);

    if (!mounted) return;
    setState(() => _generatingTts = false);
    unawaited(_loadDeliveryVoiceMetadata());

    final normalizedTarget = _normalizePath(outputPath);
    final sessions = ref.read(sessionsProvider).sessions;
    ProjectSession? updatedSession;
    for (final s in sessions) {
      if (s.id == widget.session.id) {
        updatedSession = s;
        break;
      }
    }

    if (updatedSession != null) {
      final matched = updatedSession.mediaItems.where(
        (m) => _normalizePath(m.path) == normalizedTarget,
      );
      if (matched.isNotEmpty) {
        notifier.selectMedia(widget.session.id, matched.first.id);
      }
    }

    notifier.setStudioTab(widget.session.id, StudioTab.results);
    showAdjustmentSnack(context, 'Locução gerada: $fileName');
  }

  @override
  Widget build(BuildContext context) {
    final envAsync = ref.watch(environmentStatusProvider);
    final env = envAsync.value;
    final hasFfmpeg = env?.hasFfmpeg ?? false;
    final hasVoiceRuntime =
        (env?.hasPython ?? false) && (env?.hasEdgeTts ?? false);
    final filteredVoices = _filteredVoices;
    final hasExistingVoice = widget.delivery?.voiceAudioPath != null;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildActiveVoiceCard(),
          const SizedBox(height: 12),
          _buildEnvironmentBanner(envAsync),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                flex: 2,
                child: AdjustmentLabeledField(
                  label: 'Idioma',
                  child: AdjustmentDarkDropdown<String>(
                    value: _locales.contains(_selectedLocale)
                        ? _selectedLocale
                        : 'Todos',
                    items: _locales
                        .map(
                          (loc) => DropdownMenuItem(
                            value: loc,
                            child: Text(loc),
                          ),
                        )
                        .toList(),
                    onChanged: (next) {
                      if (next == null) return;
                      setState(() {
                        _selectedLocale = next;
                        _ensureValidSelectedVoice();
                      });
                      _pushVoicePreferences();
                    },
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 4,
                child: AdjustmentLabeledField(
                  label: _loadingVoices ? 'Voz (carregando...)' : 'Voz',
                  child: AdjustmentDarkDropdown<String>(
                    value: filteredVoices.any((v) => v.shortName == _selectedVoice)
                        ? _selectedVoice
                        : filteredVoices.first.shortName,
                    items: filteredVoices
                        .map(
                          (voice) => DropdownMenuItem(
                            value: voice.shortName,
                            child: Text(
                              '${voice.friendlyName} · ${voice.gender}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (next) {
                      if (next == null) return;
                      setState(() => _selectedVoice = next);
                      _pushVoicePreferences();
                    },
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          AdjustmentSliderRow(
            label: 'Velocidade',
            valueText: _formatSigned(_ratePercent.round(), '%'),
            value: _ratePercent,
            min: -50,
            max: 50,
            divisions: 100,
            onChanged: (v) {
              setState(() => _ratePercent = v);
              _pushVoicePreferences();
            },
          ),
          AdjustmentSliderRow(
            label: 'Tom (Pitch)',
            valueText: _formatSigned(_pitchHz.round(), 'Hz'),
            value: _pitchHz,
            min: -20,
            max: 20,
            divisions: 40,
            onChanged: (v) {
              setState(() => _pitchHz = v);
              _pushVoicePreferences();
            },
          ),
          AdjustmentSliderRow(
            label: 'Volume',
            valueText: _formatSigned(_volumePercent.round(), '%'),
            value: _volumePercent,
            min: -50,
            max: 50,
            divisions: 100,
            onChanged: (v) {
              setState(() => _volumePercent = v);
              _pushVoicePreferences();
            },
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: MotionForgeColors.bgSurface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: MotionForgeColors.border),
            ),
            child: Column(
              children: [
                AdjustmentSwitchRow(
                  label: 'Adaptação fonética PT-BR',
                  subtitle: 'Pronúncia natural para termos em inglês no roteiro',
                  value: _phoneticPtBr,
                  onChanged: (v) {
                    setState(() => _phoneticPtBr = v);
                    _pushVoicePreferences();
                  },
                ),
                const Divider(),
                AdjustmentSwitchRow(
                  label: 'Normalizar pausas/quebras',
                  subtitle: 'Evita pausas artificiais em quebras de linha',
                  value: _normalizeParagraphs,
                  onChanged: (v) {
                    setState(() => _normalizeParagraphs = v);
                    _pushVoicePreferences();
                  },
                ),
                const Divider(),
                AdjustmentSwitchRow(
                  label: 'Masterizar áudio (-14 LUFS)',
                  subtitle: hasFfmpeg
                      ? 'Padroniza o volume da voz (-14 LUFS) automaticamente'
                      : 'Requer processador de áudio (FFmpeg) instalado para habilitar',
                  trailingBadge: hasFfmpeg
                      ? null
                      : const AdjustmentStatusBadge(
                          label: 'Requer FFmpeg',
                          color: MotionForgeColors.warning,
                        ),
                  value: hasFfmpeg ? _masterLufs : false,
                  onChanged: hasFfmpeg
                      ? (v) {
                          setState(() => _masterLufs = v);
                          _pushVoicePreferences();
                        }
                      : null,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          AdjustmentLabeledField(
            label: 'Nome do arquivo de áudio',
            child: TextField(
              controller: _outputNameController,
              style: const TextStyle(fontSize: 13),
              decoration: const InputDecoration(hintText: 'locucao.mp3'),
            ),
          ),
          const SizedBox(height: 12),
          AdjustmentLabeledField(
            label: 'Roteiro da locução',
            child: TextField(
              controller: _scriptController,
              maxLines: 6,
              minLines: 4,
              style: const TextStyle(fontSize: 13, height: 1.45),
              decoration: const InputDecoration(
                hintText: 'Cole ou escreva o texto da narração aqui...',
              ),
            ),
          ),
          if (_ttsError != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: MotionForgeColors.danger.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: MotionForgeColors.danger.withValues(alpha: 0.4),
                ),
              ),
              child: Text(
                _ttsError!,
                style: const TextStyle(
                  fontSize: 12,
                  color: MotionForgeColors.danger,
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: MotionForgeColors.accent,
              foregroundColor: MotionForgeColors.textPrimary,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onPressed: _generatingTts || !hasVoiceRuntime
                ? null
                : () => _generateVoiceover(env),
            icon: _generatingTts
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: MotionForgeColors.textPrimary,
                    ),
                  )
                : const Icon(Icons.record_voice_over_outlined, size: 18),
            label: Text(
              _generatingTts
                  ? 'Gerando Locução...'
                  : (hasExistingVoice
                      ? 'Atualizar Locução deste Vídeo'
                      : 'Gerar Locução'),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveVoiceCard() {
    final audioPath = widget.delivery?.voiceAudioPath;
    final info = _activeVoiceInfo;
    final hasActiveVoice = audioPath != null || info != null;

    if (!hasActiveVoice) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: MotionForgeColors.bgSurface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: MotionForgeColors.border),
        ),
        child: const Row(
          children: [
            Icon(
              Icons.mic_off_outlined,
              size: 14,
              color: MotionForgeColors.textMuted,
            ),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Nenhuma locução vinculada a esta entrega — crie uma abaixo',
                style: TextStyle(
                  fontSize: 11.5,
                  color: MotionForgeColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final fileName = audioPath != null
        ? p.basename(audioPath)
        : _outputNameController.text.trim();
    final voiceName = info?.voice;
    final rate = info?.rate;
    final duration = info?.duration;
    final lufs = info?.masteredLufs;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: MotionForgeColors.bgSurface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: MotionForgeColors.success.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const AdjustmentStatusBadge(
                      label: 'Locução ativa deste vídeo',
                      color: MotionForgeColors.success,
                    ),
                    if (fileName.isNotEmpty)
                      Text(
                        fileName,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: MotionForgeColors.textPrimary,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 10,
                  runSpacing: 4,
                  children: [
                    if (voiceName != null && voiceName.isNotEmpty)
                      _VoiceMetaChip(
                        icon: Icons.record_voice_over_outlined,
                        label: voiceName,
                      ),
                    if (rate != null && rate.isNotEmpty)
                      _VoiceMetaChip(
                        icon: Icons.speed,
                        label: rate,
                      ),
                    if (duration != null)
                      _VoiceMetaChip(
                        icon: Icons.timer_outlined,
                        label: '${duration.toStringAsFixed(1)}s',
                      ),
                    if (lufs != null)
                      _VoiceMetaChip(
                        icon: Icons.graphic_eq,
                        label: '${lufs.toStringAsFixed(1)} LUFS',
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (audioPath != null) ...[
            const SizedBox(width: 10),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: MotionForgeColors.textPrimary,
                side: const BorderSide(color: MotionForgeColors.borderStrong),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
              ),
              onPressed: _listenActiveVoice,
              icon: const Icon(
                Icons.play_arrow_rounded,
                size: 16,
                color: MotionForgeColors.success,
              ),
              label: const Text(
                'Ouvir',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEnvironmentBanner(AsyncValue<EnvironmentStatus> envAsync) {
    return envAsync.when(
      loading: () => Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: MotionForgeColors.bgSurface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: MotionForgeColors.border),
        ),
        child: const Row(
          children: [
            SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 10),
            Text(
              'Verificando ferramentas de áudio...',
              style: TextStyle(fontSize: 12),
            ),
          ],
        ),
      ),
      error: (err, _) => Text(
        'Erro ao verificar ambiente: $err',
        style: const TextStyle(fontSize: 12, color: MotionForgeColors.danger),
      ),
      data: (env) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: MotionForgeColors.bgSurface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: MotionForgeColors.border),
        ),
        child: Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            AdjustmentStatusBadge(
              label: env.hasPython && env.hasEdgeTts
                  ? 'Voz (Python/TTS) pronta'
                  : !env.hasPython
                      ? 'Voz (Python ausente)'
                      : 'Voz (TTS ausente)',
              color: env.hasPython && env.hasEdgeTts
                  ? MotionForgeColors.success
                  : MotionForgeColors.danger,
            ),
            AdjustmentStatusBadge(
              label: env.hasFfmpeg
                  ? 'Masterização (FFmpeg) pronta'
                  : 'Masterização (FFmpeg ausente)',
              color: env.hasFfmpeg
                  ? MotionForgeColors.success
                  : MotionForgeColors.warning,
            ),
            if (!env.hasFfmpeg)
              if (_installingFfmpeg)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 12,
                      height: 12,
                      child: CircularProgressIndicator(
                        value: _ffmpegInstallProgress,
                        strokeWidth: 2,
                        color: MotionForgeColors.warning,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _ffmpegInstallStage.isNotEmpty
                          ? _ffmpegInstallStage
                          : 'Instalando FFmpeg...',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: MotionForgeColors.textSecondary,
                      ),
                    ),
                  ],
                )
              else
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: MotionForgeColors.warning,
                    side: BorderSide(
                      color: MotionForgeColors.warning.withValues(alpha: 0.55),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    minimumSize: const Size(0, 26),
                    textStyle: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onPressed: _installFfmpeg,
                  icon: const Icon(Icons.download_rounded, size: 13),
                  label: const Text('Instalar FFmpeg'),
                ),
          ],
        ),
      ),
    );
  }

  static String _formatSigned(int value, String suffix) {
    final sign = value >= 0 ? '+' : '';
    return '$sign$value$suffix';
  }

  static double _parseSignedValue(
    String raw, {
    required double fallback,
    required double min,
    required double max,
  }) {
    final cleaned = raw
        .trim()
        .replaceAll(RegExp(r'(hz|%)', caseSensitive: false), '')
        .trim();
    final parsed = double.tryParse(cleaned);
    if (parsed == null) return fallback;
    return parsed.clamp(min, max).toDouble();
  }
}

class _VoiceMetaChip extends StatelessWidget {
  const _VoiceMetaChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: MotionForgeColors.textSecondary),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11.5,
              color: MotionForgeColors.textSecondary,
            ),
          ),
        ),
      ],
    );
  }
}
