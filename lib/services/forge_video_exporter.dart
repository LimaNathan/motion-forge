import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../engine/forge_engine.dart';
import 'ffmpeg_installer_service.dart';
import 'skill_config_parser.dart';

/// Error thrown when native Motion Forge rendering or video export fails.
class ForgeExportException implements Exception {
  const ForgeExportException(this.message);

  final String message;

  @override
  String toString() => 'ForgeExportException: $message';
}

/// Progress snapshot emitted during [ForgeVideoExporter.exportMp4].
@immutable
class ForgeExportProgress {
  const ForgeExportProgress({
    required this.currentFrame,
    required this.totalFrames,
    required this.phase,
    required this.elapsed,
  });

  final int currentFrame;
  final int totalFrames;
  final String phase;
  final Duration elapsed;

  double get progress =>
      totalFrames <= 0 ? 0.0 : (currentFrame / totalFrames).clamp(0.0, 1.0);
}

/// Summary returned upon successful completion of [ForgeVideoExporter.exportMp4].
@immutable
class ForgeExportResult {
  const ForgeExportResult({
    required this.outputPath,
    required this.durationSec,
    required this.width,
    required this.height,
    required this.fps,
    required this.totalFrames,
    required this.elapsed,
  });

  final String outputPath;
  final double durationSec;
  final int width;
  final int height;
  final int fps;
  final int totalFrames;
  final Duration elapsed;
}

/// Cooperative cancellation token for [ForgeVideoExporter.exportMp4].
class ForgeExportCancellationToken {
  bool _isCancelled = false;

  bool get isCancelled => _isCancelled;

  void cancel() {
    _isCancelled = true;
  }
}

/// Resolved external audio tracks (narration voice and background music) for muxing.
@immutable
class ForgeAudioInputs {
  const ForgeAudioInputs({this.voicePath, this.musicPath});

  final String? voicePath;
  final String? musicPath;

  bool get hasVoice => voicePath != null && voicePath!.isNotEmpty;
  bool get hasMusic => musicPath != null && musicPath!.isNotEmpty;
}

/// Native Flutter Canvas + FFmpeg pipe exporter for Motion Forge scenes.
class ForgeVideoExporter {
  const ForgeVideoExporter({this.customFfmpegPath});

  static const Set<String> _supportedAudioExtensions = {
    '.mp3',
    '.wav',
    '.m4a',
  };

  final String? customFfmpegPath;

  /// Resolves optional narration voice and background music tracks from [baseDir].
  static ForgeAudioInputs resolveAudioInputs({
    required String baseDir,
    required ForgeSoundConfig sound,
  }) {
    String? resolvedMusicPath;
    final rawMusic = sound.musicTrack.trim();
    if (rawMusic.isNotEmpty) {
      final candidate = p.normalize(
        p.isAbsolute(rawMusic) ? rawMusic : p.join(baseDir, rawMusic),
      );
      if (File(candidate).existsSync()) {
        resolvedMusicPath = candidate;
      }
    }

    String? resolvedVoicePath;
    final audioDir = Directory(p.join(baseDir, 'assets', 'audio'));
    if (audioDir.existsSync()) {
      final candidates = <({File file, DateTime modified})>[];
      for (final entity in audioDir.listSync(followLinks: false)) {
        if (entity is! File) continue;
        final normalizedPath = p.normalize(entity.path);
        final fileNameLower = p.basename(normalizedPath).toLowerCase();
        final ext = p.extension(fileNameLower);
        if (!_supportedAudioExtensions.contains(ext)) continue;
        if (fileNameLower.endsWith('_sfx.wav')) continue;
        if (resolvedMusicPath != null &&
            p.equals(
              p.normalize(p.absolute(normalizedPath)),
              p.normalize(p.absolute(resolvedMusicPath)),
            )) {
          continue;
        }
        candidates.add((
          file: entity,
          modified: entity.statSync().modified,
        ));
      }
      if (candidates.isNotEmpty) {
        candidates.sort((a, b) {
          final cmp = b.modified.compareTo(a.modified);
          if (cmp != 0) return cmp;
          return b.file.path.compareTo(a.file.path);
        });
        resolvedVoicePath = p.normalize(candidates.first.file.path);
      }
    }

    return ForgeAudioInputs(
      voicePath: resolvedVoicePath,
      musicPath: resolvedMusicPath,
    );
  }

  /// Builds the FFmpeg CLI argument list for raw RGBA video + audio muxing.
  static List<String> buildFfmpegArgs({
    required int width,
    required int height,
    required int fps,
    required String sfxWavPath,
    required String outputPath,
    required ForgeSoundConfig sound,
    ForgeAudioInputs audioInputs = const ForgeAudioInputs(),
  }) {
    final args = <String>[
      '-y',
      '-f',
      'rawvideo',
      '-pix_fmt',
      'rgba',
      '-s',
      '${width}x$height',
      '-r',
      '$fps',
      '-i',
      '-',
      '-i',
      sfxWavPath,
    ];

    if (!audioInputs.hasVoice && !audioInputs.hasMusic) {
      return [
        ...args,
        '-c:v',
        'libx264',
        '-pix_fmt',
        'yuv420p',
        '-preset',
        'medium',
        '-crf',
        '18',
        '-c:a',
        'aac',
        '-b:a',
        '192k',
        '-shortest',
        outputPath,
      ];
    }

    var nextInputIdx = 2;
    int? voiceIdx;
    int? musicIdx;

    if (audioInputs.hasVoice) {
      args.addAll(['-i', audioInputs.voicePath!]);
      voiceIdx = nextInputIdx++;
    }
    if (audioInputs.hasMusic) {
      args.addAll(['-i', audioInputs.musicPath!]);
      musicIdx = nextInputIdx++;
    }

    final filters = <String>[];
    final mixInputs = <String>['[1:a]'];
    final shouldDuck =
        voiceIdx != null && musicIdx != null && sound.duckingDb < 0;

    if (voiceIdx != null) {
      if (shouldDuck) {
        filters.add(
          '[$voiceIdx:a]volume=${sound.voiceVolumeDb}dB,asplit=2[avoice][avoice_sc]',
        );
      } else {
        filters.add('[$voiceIdx:a]volume=${sound.voiceVolumeDb}dB[avoice]');
      }
      mixInputs.add('[avoice]');
    }

    if (musicIdx != null) {
      final fadeFilter =
          sound.fadeInSec > 0 ? ',afade=t=in:st=0:d=${sound.fadeInSec}' : '';
      if (shouldDuck) {
        final ratio =
            (sound.duckingDb.abs() / 2.5).clamp(2.0, 12.0).toStringAsFixed(1);
        filters.add(
          '[$musicIdx:a]volume=${sound.musicGainDb}dB$fadeFilter[amusic_pre]',
        );
        filters.add(
          '[amusic_pre][avoice_sc]sidechaincompress=threshold=0.03:ratio=$ratio:attack=40:release=250[amusic]',
        );
      } else {
        filters.add(
          '[$musicIdx:a]volume=${sound.musicGainDb}dB$fadeFilter[amusic]',
        );
      }
      mixInputs.add('[amusic]');
    }

    filters.add(
      '${mixInputs.join()}amix=inputs=${mixInputs.length}:duration=first:dropout_transition=0[amix]',
    );
    filters.add(
      '[amix]loudnorm=I=${sound.targetLufs}:TP=${sound.truePeakDb}:LRA=11[aout]',
    );

    return [
      ...args,
      '-filter_complex',
      filters.join(';'),
      '-map',
      '0:v:0',
      '-map',
      '[aout]',
      '-c:v',
      'libx264',
      '-pix_fmt',
      'yuv420p',
      '-preset',
      'medium',
      '-crf',
      '18',
      '-c:a',
      'aac',
      '-b:a',
      '192k',
      '-shortest',
      outputPath,
    ];
  }

  /// Renders a single frame at [timeSec] into an offscreen [ui.Image].
  ///
  /// Callers own the returned image and must call `image.dispose()`.
  Future<ui.Image> renderFrameImage({
    required double timeSec,
    required ForgeSceneDocument scene,
    required ForgeThemeConfig theme,
    required ForgeRenderMode mode,
  }) async {
    final format = ForgeFrameRenderer.resolveFormat(scene, theme);
    final size = ForgeFrameRenderer.resolveSize(format, mode);
    final width = size.width.round();
    final height = size.height.round();

    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(
      recorder,
      ui.Rect.fromLTWH(0, 0, size.width, size.height),
    );
    ForgeFrameRenderer.paintFrame(
      canvas,
      size,
      timeSec,
      scene: scene,
      theme: theme,
      mode: mode,
    );

    final picture = recorder.endRecording();
    try {
      return await picture.toImage(width, height);
    } finally {
      picture.dispose();
    }
  }

  /// Exports a single PNG frame at [timeSec] to [outputPath] without needing `ffmpeg`.
  Future<File> exportFramePng({
    required String outputPath,
    required double timeSec,
    required ForgeSceneDocument scene,
    required ForgeThemeConfig theme,
    required ForgeRenderMode mode,
  }) async {
    final image = await renderFrameImage(
      timeSec: timeSec,
      scene: scene,
      theme: theme,
      mode: mode,
    );
    try {
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        throw const ForgeExportException(
          'Failed to encode rendered frame as PNG bytes.',
        );
      }
      final file = File(outputPath);
      await file.parent.create(recursive: true);
      final tempFile = File('${file.path}.tmp');
      await tempFile.writeAsBytes(byteData.buffer.asUint8List(), flush: true);
      if (await file.exists()) {
        await file.delete();
      }
      return await tempFile.rename(file.path);
    } finally {
      image.dispose();
    }
  }

  /// Synthesizes scene SFX to a 16-bit PCM WAV file at [outputPath] without `ffmpeg`.
  Future<File> exportSfxWav({
    required String outputPath,
    required ForgeSceneDocument scene,
    ForgeSoundConfig? sound,
    int sampleRate = 44100,
  }) async {
    final duration = ForgeFrameRenderer.resolveDurationSec(scene);
    final events = ForgeFrameRenderer.buildSfxEvents(scene);
    final wavBytes = ForgeSfxSynth.renderToWavBytes(
      events,
      duration,
      sound: sound,
      sampleRate: sampleRate,
    );

    final file = File(outputPath);
    await file.parent.create(recursive: true);
    final tempFile = File('${file.path}.tmp');
    await tempFile.writeAsBytes(wavBytes, flush: true);
    if (await file.exists()) {
      await file.delete();
    }
    return await tempFile.rename(file.path);
  }

  /// Resolves the `ffmpeg` binary path via [FfmpegInstallerService.resolveFfmpegPath].
  Future<String?> resolveFfmpegPath({String? customPath}) {
    return FfmpegInstallerService.resolveFfmpegPath(
      customPath: customPath ?? customFfmpegPath,
    );
  }

  /// Renders all frames via `ui.PictureRecorder` and pipes `rawRgba` + WAV SFX into `ffmpeg`.
  Future<ForgeExportResult> exportMp4({
    required String outputPath,
    required ForgeSceneDocument scene,
    required ForgeThemeConfig theme,
    required ForgeSoundConfig sound,
    required ForgeRenderMode mode,
    String? projectDir,
    void Function(ForgeExportProgress)? onProgress,
    ForgeExportCancellationToken? cancelToken,
  }) async {
    final stopwatch = Stopwatch()..start();
    final ffmpegPath = await resolveFfmpegPath();
    if (ffmpegPath == null) {
      throw const ForgeExportException(
        'FFmpeg não encontrado no PATH. Instale via `winget install Gyan.FFmpeg` '
        'ou configure um caminho customizado de ffmpeg.',
      );
    }

    final format = ForgeFrameRenderer.resolveFormat(scene, theme);
    final size = ForgeFrameRenderer.resolveSize(format, mode);
    final width = size.width.round();
    final height = size.height.round();
    final fps = mode.fps;
    final durationSec = ForgeFrameRenderer.resolveDurationSec(scene);
    final totalFrames = (durationSec * fps).ceil().clamp(1, 100000);

    final outFile = File(outputPath);
    await outFile.parent.create(recursive: true);

    final tempDir = await Directory.systemTemp.createTemp('motion_forge_export_');
    Process? ffmpegProcess;

    try {
      final wavPath = p.join(tempDir.path, 'sfx.wav');
      final tempMp4Path = p.join(tempDir.path, 'render.mp4');

      onProgress?.call(
        ForgeExportProgress(
          currentFrame: 0,
          totalFrames: totalFrames,
          phase: 'synthesizing-audio',
          elapsed: stopwatch.elapsed,
        ),
      );

      await exportSfxWav(
        outputPath: wavPath,
        scene: scene,
        sound: sound,
      );

      if (cancelToken?.isCancelled ?? false) {
        throw const ForgeExportException('Exportação cancelada pelo usuário.');
      }

      final audioInputs = projectDir != null && projectDir.trim().isNotEmpty
          ? resolveAudioInputs(baseDir: projectDir, sound: sound)
          : const ForgeAudioInputs();
      final ffmpegArgs = buildFfmpegArgs(
        width: width,
        height: height,
        fps: fps,
        sfxWavPath: wavPath,
        outputPath: tempMp4Path,
        sound: sound,
        audioInputs: audioInputs,
      );

      ffmpegProcess = await Process.start(
        ffmpegPath,
        ffmpegArgs,
        workingDirectory: projectDir,
      );

      final stderrBuffer = StringBuffer();
      final stderrSub = ffmpegProcess.stderr
          .transform(utf8.decoder)
          .listen(stderrBuffer.write);

      for (var frame = 0; frame < totalFrames; frame++) {
        if (cancelToken?.isCancelled ?? false) {
          ffmpegProcess.kill();
          await stderrSub.cancel();
          throw const ForgeExportException('Exportação cancelada pelo usuário.');
        }

        final timeSec = frame / fps;
        final image = await renderFrameImage(
          timeSec: timeSec,
          scene: scene,
          theme: theme,
          mode: mode,
        );
        try {
          final byteData =
              await image.toByteData(format: ui.ImageByteFormat.rawRgba);
          if (byteData == null) {
            throw ForgeExportException(
              'Falha ao extrair rawRgba no frame $frame.',
            );
          }
          ffmpegProcess.stdin.add(byteData.buffer.asUint8List());
        } finally {
          image.dispose();
        }

        if (frame % 6 == 5) {
          await ffmpegProcess.stdin.flush();
        }

        onProgress?.call(
          ForgeExportProgress(
            currentFrame: frame + 1,
            totalFrames: totalFrames,
            phase: 'rendering-frames',
            elapsed: stopwatch.elapsed,
          ),
        );
      }

      await ffmpegProcess.stdin.flush();
      await ffmpegProcess.stdin.close();

      onProgress?.call(
        ForgeExportProgress(
          currentFrame: totalFrames,
          totalFrames: totalFrames,
          phase: 'muxing-mp4',
          elapsed: stopwatch.elapsed,
        ),
      );

      final exitCode = await ffmpegProcess.exitCode;
      await stderrSub.cancel();
      ffmpegProcess = null;

      if (exitCode != 0) {
        throw ForgeExportException(
          'ffmpeg encerrou com código $exitCode: ${stderrBuffer.toString().trim()}',
        );
      }

      // Atomic publish from temp file to destination path.
      final tempMp4 = File(tempMp4Path);
      if (!await tempMp4.exists()) {
        throw const ForgeExportException(
          'ffmpeg finalizou sem gerar o arquivo MP4 temporário.',
        );
      }
      final stagedOut = File('${outFile.path}.tmp');
      await tempMp4.copy(stagedOut.path);
      if (await outFile.exists()) {
        await outFile.delete();
      }
      await stagedOut.rename(outFile.path);

      stopwatch.stop();
      return ForgeExportResult(
        outputPath: outFile.path,
        durationSec: durationSec,
        width: width,
        height: height,
        fps: fps,
        totalFrames: totalFrames,
        elapsed: stopwatch.elapsed,
      );
    } finally {
      ffmpegProcess?.kill();
      if (await tempDir.exists()) {
        try {
          await tempDir.delete(recursive: true);
        } catch (_) {}
      }
    }
  }
}
