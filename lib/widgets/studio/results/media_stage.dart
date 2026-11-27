import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../../../models/media_item.dart';
import '../../../theme/motion_forge_theme.dart';
import 'results_library_view.dart';

/// Parsed voiceover metadata loaded from an adjacent timestamps JSON file.
class AudioMetadata {
  const AudioMetadata({
    this.voice,
    this.rate,
    this.durationSeconds,
    this.masteredLufs,
    this.wordCount,
  });

  final String? voice;
  final String? rate;
  final double? durationSeconds;
  final double? masteredLufs;
  final int? wordCount;
}

/// Empty state displayed when a project has no generated video or audio yet.
class EmptyResultsView extends StatelessWidget {
  const EmptyResultsView({
    super.key,
    required this.onGoToCanvas,
    required this.onReload,
  });

  final VoidCallback onGoToCanvas;
  final VoidCallback onReload;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Container(
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: MotionForgeColors.bgSurface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: MotionForgeColors.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.asset(
                  'assets/images/studio_empty.jpg',
                  width: 210,
                  height: 148,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Nenhum vídeo ou áudio ainda',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: MotionForgeColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Assim que o assistente gerar seus vídeos, variações ou locuções, tudo aparecerá organizado aqui automaticamente.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: MotionForgeColors.textSecondary,
                ),
              ),
              const SizedBox(height: 20),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.center,
                children: [
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: MotionForgeColors.accent,
                      foregroundColor: MotionForgeColors.textPrimary,
                    ),
                    onPressed: onGoToCanvas,
                    icon: const Icon(Icons.movie_creation_outlined, size: 17),
                    label: const Text('Abrir Estúdio Canvas'),
                  ),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: MotionForgeColors.textPrimary,
                      side: const BorderSide(
                        color: MotionForgeColors.borderStrong,
                      ),
                    ),
                    onPressed: onReload,
                    icon: const Icon(Icons.refresh, size: 17),
                    label: const Text('Recarregar'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Main preview stage for playing video or audio artifacts with custom controls.
class MediaStage extends StatelessWidget {
  const MediaStage({
    super.key,
    required this.item,
    required this.player,
    required this.videoController,
    required this.waveAnimation,
    required this.audioMetadata,
    required this.isPlaying,
    required this.position,
    required this.duration,
    required this.volume,
    required this.showDeliveryBadge,
    required this.isFavorite,
    required this.onToggleMute,
    required this.onToggleFavorite,
  });

  final MediaItem item;
  final Player player;
  final VideoController videoController;
  final Animation<double> waveAnimation;
  final AudioMetadata? audioMetadata;
  final bool isPlaying;
  final Duration position;
  final Duration duration;
  final double volume;
  final bool showDeliveryBadge;
  final bool isFavorite;
  final Future<void> Function() onToggleMute;
  final VoidCallback onToggleFavorite;

  Future<void> _openFullscreen(BuildContext context) async {
    await showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.9),
      builder: (dialogContext) {
        return _FullscreenVideoDialog(
          item: item,
          player: player,
          videoController: videoController,
          initialPlaying: isPlaying,
          initialPosition: position,
          initialDuration: duration,
          initialVolume: volume,
          onToggleMute: onToggleMute,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final formatLabel = item.kind == MediaKind.audio
        ? 'ÁUDIO'
        : item.aspectRatioLabel;

    return Container(
      decoration: BoxDecoration(
        color: MotionForgeColors.bgSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: MotionForgeColors.border),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(11),
        child: Stack(
          children: [
            Positioned.fill(
              child: item.kind == MediaKind.video
                  ? ColoredBox(
                      color: Colors.black,
                      child: Video(
                        controller: videoController,
                        controls: NoVideoControls,
                        fill: Colors.black,
                      ),
                    )
                  : _AudioStageView(
                      item: item,
                      audioMetadata: audioMetadata,
                      waveAnimation: waveAnimation,
                      isPlaying: isPlaying,
                    ),
            ),
            Positioned(
              top: 10,
              left: 12,
              right: 12,
              child: Row(
                children: [
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: MotionForgeColors.bgBase.withValues(alpha: 0.78),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: MotionForgeColors.border),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            item.kind == MediaKind.video
                                ? Icons.videocam_outlined
                                : Icons.graphic_eq,
                            size: 13,
                            color: MotionForgeColors.accent,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              item.label,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: MotionForgeColors.textPrimary,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (showDeliveryBadge) ...[
                    const SizedBox(width: 6),
                    _StageTagBadge(
                      icon: Icons.layers_outlined,
                      label: item.deliveryGroup,
                    ),
                  ],
                  if (formatLabel != null) ...[
                    const SizedBox(width: 6),
                    _StageTagBadge(
                      label: formatLabel,
                      highlight: item.kind == MediaKind.video,
                    ),
                  ],
                  const SizedBox(width: 8),
                  Material(
                    color: MotionForgeColors.bgBase.withValues(alpha: 0.78),
                    borderRadius: BorderRadius.circular(6),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(6),
                      onTap: onToggleFavorite,
                      child: Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: MotionForgeColors.border),
                        ),
                        child: Icon(
                          isFavorite
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          size: 15,
                          color: isFavorite
                              ? const Color(0xFFFBBF24)
                              : MotionForgeColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: _MediaControlsOverlay(
                player: player,
                isPlaying: isPlaying,
                position: position,
                duration: duration,
                volume: volume,
                onToggleMute: onToggleMute,
                showFullscreenButton: item.kind == MediaKind.video,
                onFullscreen: () => _openFullscreen(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AudioStageView extends StatelessWidget {
  const _AudioStageView({
    required this.item,
    required this.audioMetadata,
    required this.waveAnimation,
    required this.isPlaying,
  });

  final MediaItem item;
  final AudioMetadata? audioMetadata;
  final Animation<double> waveAnimation;
  final bool isPlaying;

  @override
  Widget build(BuildContext context) {
    final meta = audioMetadata;

    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          'assets/images/audio_stage.jpg',
          fit: BoxFit.cover,
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                MotionForgeColors.bgBase.withValues(alpha: 0.65),
                MotionForgeColors.bgBase.withValues(alpha: 0.52),
                MotionForgeColors.bgBase.withValues(alpha: 0.84),
              ],
            ),
          ),
        ),
        Center(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 36, 24, 68),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _AnimatedAudioBars(
                  animation: waveAnimation,
                  isPlaying: isPlaying,
                ),
                const SizedBox(height: 16),
                Text(
                  item.name,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: MotionForgeColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  alignment: WrapAlignment.center,
                  children: [
                    if (meta?.voice != null)
                      _MetaChip(icon: Icons.record_voice_over, label: meta!.voice!),
                    if (meta?.rate != null)
                      _MetaChip(
                        icon: Icons.speed,
                        label: 'Velocidade ${meta!.rate!}',
                      ),
                    if (meta?.durationSeconds != null)
                      _MetaChip(
                        icon: Icons.timer_outlined,
                        label: '${meta!.durationSeconds!.toStringAsFixed(1)}s',
                      ),
                    if (meta?.masteredLufs != null)
                      _MetaChip(
                        icon: Icons.graphic_eq,
                        label: '${meta!.masteredLufs!.toStringAsFixed(0)} LUFS',
                      ),
                    if (meta?.wordCount != null)
                      _MetaChip(
                        icon: Icons.notes,
                        label: '${meta!.wordCount} palavras',
                      ),
                    if (meta == null)
                      _MetaChip(
                        icon: Icons.sd_storage_outlined,
                        label: formatMediaBytes(item.sizeBytes),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _FullscreenVideoDialog extends StatelessWidget {
  const _FullscreenVideoDialog({
    required this.item,
    required this.player,
    required this.videoController,
    required this.initialPlaying,
    required this.initialPosition,
    required this.initialDuration,
    required this.initialVolume,
    required this.onToggleMute,
  });

  final MediaItem item;
  final Player player;
  final VideoController videoController;
  final bool initialPlaying;
  final Duration initialPosition;
  final Duration initialDuration;
  final double initialVolume;
  final Future<void> Function() onToggleMute;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: MotionForgeColors.bgBase,
      insetPadding: const EdgeInsets.all(24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: MotionForgeColors.borderStrong),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Column(
          children: [
            Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              color: MotionForgeColors.bgSurface,
              child: Row(
                children: [
                  const Icon(
                    Icons.movie_outlined,
                    size: 16,
                    color: MotionForgeColors.accent,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      item.name,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Fechar tela cheia',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, size: 18),
                  ),
                ],
              ),
            ),
            Expanded(
              child: StreamBuilder<bool>(
                stream: player.stream.playing,
                initialData: initialPlaying,
                builder: (context, playingSnap) {
                  return StreamBuilder<Duration>(
                    stream: player.stream.position,
                    initialData: initialPosition,
                    builder: (context, posSnap) {
                      return StreamBuilder<Duration>(
                        stream: player.stream.duration,
                        initialData: initialDuration,
                        builder: (context, durSnap) {
                          return StreamBuilder<double>(
                            stream: player.stream.volume,
                            initialData: initialVolume,
                            builder: (context, volSnap) {
                              return Stack(
                                alignment: Alignment.center,
                                children: [
                                  Positioned.fill(
                                    child: Video(
                                      controller: videoController,
                                      controls: NoVideoControls,
                                      fill: Colors.black,
                                    ),
                                  ),
                                  Positioned(
                                    left: 0,
                                    right: 0,
                                    bottom: 0,
                                    child: _MediaControlsOverlay(
                                      player: player,
                                      isPlaying:
                                          playingSnap.data ?? initialPlaying,
                                      position:
                                          posSnap.data ?? initialPosition,
                                      duration:
                                          durSnap.data ?? initialDuration,
                                      volume: volSnap.data ?? initialVolume,
                                      onToggleMute: onToggleMute,
                                      showFullscreenButton: false,
                                    ),
                                  ),
                                ],
                              );
                            },
                          );
                        },
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MediaControlsOverlay extends StatefulWidget {
  const _MediaControlsOverlay({
    required this.player,
    required this.isPlaying,
    required this.position,
    required this.duration,
    required this.volume,
    required this.onToggleMute,
    required this.showFullscreenButton,
    this.onFullscreen,
  });

  final Player player;
  final bool isPlaying;
  final Duration position;
  final Duration duration;
  final double volume;
  final Future<void> Function() onToggleMute;
  final bool showFullscreenButton;
  final VoidCallback? onFullscreen;

  @override
  State<_MediaControlsOverlay> createState() => _MediaControlsOverlayState();
}

class _MediaControlsOverlayState extends State<_MediaControlsOverlay> {
  bool _isDraggingSeek = false;
  double _dragSeekMs = 0;

  @override
  Widget build(BuildContext context) {
    final totalMs = widget.duration.inMilliseconds.toDouble();
    final currentMs = _isDraggingSeek
        ? _dragSeekMs
        : widget.position.inMilliseconds.toDouble().clamp(
            0.0,
            totalMs > 0 ? totalMs : 0.0,
          );

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 18, 12, 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.transparent,
            MotionForgeColors.bgBase.withValues(alpha: 0.92),
          ],
        ),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: widget.isPlaying ? 'Pausar' : 'Reproduzir',
            visualDensity: VisualDensity.compact,
            onPressed: widget.player.playOrPause,
            icon: Icon(
              widget.isPlaying
                  ? Icons.pause_rounded
                  : Icons.play_arrow_rounded,
              color: MotionForgeColors.textPrimary,
              size: 22,
            ),
          ),
          Text(
            '${_formatDuration(widget.position)} / ${_formatDuration(widget.duration)}',
            style: const TextStyle(
              fontSize: 11.5,
              fontFeatures: [FontFeature.tabularFigures()],
              color: MotionForgeColors.textSecondary,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 3,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5.5),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 11),
                activeTrackColor: MotionForgeColors.accent,
                inactiveTrackColor: Colors.white24,
                thumbColor: Colors.white,
                overlayColor: MotionForgeColors.accentGlow,
              ),
              child: Slider(
                value: totalMs > 0 ? currentMs.clamp(0.0, totalMs) : 0.0,
                min: 0.0,
                max: totalMs > 0 ? totalMs : 1.0,
                onChangeStart: totalMs > 0
                    ? (v) {
                        setState(() {
                          _isDraggingSeek = true;
                          _dragSeekMs = v;
                        });
                      }
                    : null,
                onChanged: totalMs > 0
                    ? (v) => setState(() => _dragSeekMs = v)
                    : null,
                onChangeEnd: totalMs > 0
                    ? (v) async {
                        await widget.player.seek(
                          Duration(milliseconds: v.round()),
                        );
                        if (mounted) {
                          setState(() => _isDraggingSeek = false);
                        }
                      }
                    : null,
              ),
            ),
          ),
          IconButton(
            tooltip: widget.volume <= 0 ? 'Ativar som' : 'Silenciar',
            visualDensity: VisualDensity.compact,
            onPressed: widget.onToggleMute,
            icon: Icon(
              widget.volume <= 0
                  ? Icons.volume_off_rounded
                  : (widget.volume < 50
                        ? Icons.volume_down_rounded
                        : Icons.volume_up_rounded),
              size: 19,
              color: MotionForgeColors.textSecondary,
            ),
          ),
          if (widget.showFullscreenButton && widget.onFullscreen != null)
            IconButton(
              tooltip: 'Abrir em tela cheia',
              visualDensity: VisualDensity.compact,
              onPressed: widget.onFullscreen,
              icon: const Icon(
                Icons.fullscreen_rounded,
                size: 20,
                color: MotionForgeColors.textSecondary,
              ),
            ),
        ],
      ),
    );
  }

  static String _formatDuration(Duration d) {
    final totalSeconds = d.inSeconds;
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }
}

class _AnimatedAudioBars extends StatelessWidget {
  const _AnimatedAudioBars({
    required this.animation,
    required this.isPlaying,
  });

  final Animation<double> animation;
  final bool isPlaying;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        final t = animation.value;
        return Container(
          width: 96,
          height: 56,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: MotionForgeColors.accentGlow,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: MotionForgeColors.accent.withValues(alpha: 0.4),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: List.generate(7, (index) {
              final phase = index * 0.75;
              final height = isPlaying
                  ? 12 + (math.sin(t * math.pi * 2 + phase).abs() * 24)
                  : (12 + ((index % 3) * 8)).toDouble();
              return Container(
                width: 4,
                height: height,
                decoration: BoxDecoration(
                  color: MotionForgeColors.accent,
                  borderRadius: BorderRadius.circular(3),
                ),
              );
            }),
          ),
        );
      },
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: MotionForgeColors.bgElevated,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: MotionForgeColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: MotionForgeColors.accent),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              color: MotionForgeColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _StageTagBadge extends StatelessWidget {
  const _StageTagBadge({
    required this.label,
    this.icon,
    this.highlight = false,
  });

  final String label;
  final IconData? icon;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: highlight
            ? MotionForgeColors.accentGlow.withValues(alpha: 0.9)
            : MotionForgeColors.bgBase.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: highlight
              ? MotionForgeColors.accent.withValues(alpha: 0.6)
              : MotionForgeColors.border,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: MotionForgeColors.textSecondary),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: highlight
                  ? MotionForgeColors.textPrimary
                  : MotionForgeColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
