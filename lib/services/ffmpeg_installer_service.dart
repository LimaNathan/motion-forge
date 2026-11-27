import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

/// Progress snapshot emitted during [FfmpegInstallerService.install].
@immutable
class FfmpegInstallProgress {
  const FfmpegInstallProgress({required this.stage, this.progress});

  final String stage;
  final double? progress;
}

/// Summary returned upon completion of [FfmpegInstallerService.install].
@immutable
class FfmpegInstallResult {
  const FfmpegInstallResult({
    required this.installed,
    this.executablePath,
    required this.message,
    required this.method,
  });

  final bool installed;
  final String? executablePath;
  final String message;
  final String method;
}

/// Discovers and installs `ffmpeg` on Windows with 1-click automation.
class FfmpegInstallerService {
  const FfmpegInstallerService({
    this.localAppDataOverride,
    this.whereLookup,
  });

  static final Uri _essentialsZipUri = Uri.parse(
    'https://www.gyan.dev/ffmpeg/builds/ffmpeg-release-essentials.zip',
  );

  final String? localAppDataOverride;
  final Future<String?> Function()? whereLookup;

  /// Returns the managed installation root directory for Motion Forge tools.
  static String managedInstallDir({String? localAppDataOverride}) {
    final localAppData =
        localAppDataOverride ??
        Platform.environment['LOCALAPPDATA'] ??
        Directory.systemTemp.path;
    return p.join(localAppData, 'MotionForge', 'tools', 'ffmpeg');
  }

  /// Resolves an existing `ffmpeg` executable path from [customPath], PATH, or local Windows directories.
  static Future<String?> resolveFfmpegPath({
    String? customPath,
    String? localAppDataOverride,
    Future<String?> Function()? whereLookup,
  }) async {
    if (customPath != null && customPath.trim().isNotEmpty) {
      final candidate = File(customPath.trim());
      if (await candidate.exists()) {
        return candidate.absolute.path;
      }
    }

    final lookup = whereLookup ?? _defaultWhereFfmpeg;
    try {
      final whereResult = await lookup();
      if (whereResult != null && whereResult.trim().isNotEmpty) {
        return whereResult.trim();
      }
    } catch (_) {}

    if (Platform.isWindows || localAppDataOverride != null) {
      final localAppData =
          localAppDataOverride ?? Platform.environment['LOCALAPPDATA'];
      if (localAppData != null && localAppData.trim().isNotEmpty) {
        final managedExe = File(
          p.join(
            managedInstallDir(localAppDataOverride: localAppData),
            'bin',
            'ffmpeg.exe',
          ),
        );
        if (await managedExe.exists()) {
          return managedExe.absolute.path;
        }

        final wingetLinkExe = File(
          p.join(localAppData, 'Microsoft', 'WinGet', 'Links', 'ffmpeg.exe'),
        );
        if (await wingetLinkExe.exists()) {
          return wingetLinkExe.absolute.path;
        }

        final packagesDir = Directory(
          p.join(localAppData, 'Microsoft', 'WinGet', 'Packages'),
        );
        final packageExe = await _findInWingetPackages(packagesDir);
        if (packageExe != null) {
          return packageExe;
        }
      }
    }

    return null;
  }

  static Future<String?> _findInWingetPackages(Directory packagesDir) async {
    if (!await packagesDir.exists()) return null;
    try {
      await for (final entity in packagesDir.list(followLinks: false)) {
        if (entity is! Directory) continue;
        final name = p.basename(entity.path).toLowerCase();
        if (!name.startsWith('gyan.ffmpeg')) continue;

        final directBin = File(p.join(entity.path, 'bin', 'ffmpeg.exe'));
        if (await directBin.exists()) {
          return directBin.absolute.path;
        }

        await for (final child in entity.list(followLinks: false)) {
          if (child is! Directory) continue;
          final nestedBin = File(p.join(child.path, 'bin', 'ffmpeg.exe'));
          if (await nestedBin.exists()) {
            return nestedBin.absolute.path;
          }
        }
      }
    } catch (_) {}
    return null;
  }

  static Future<String?> _defaultWhereFfmpeg() async {
    try {
      final executable = Platform.isWindows ? 'where.exe' : 'which';
      final result = await Process.run(
        executable,
        const ['ffmpeg'],
        runInShell: false,
      ).timeout(const Duration(seconds: 3));
      if (result.exitCode != 0) return null;
      final lines = LineSplitter.split('${result.stdout}')
          .map((line) => line.trim())
          .where((line) => line.isNotEmpty)
          .toList();
      return lines.isEmpty ? null : lines.first;
    } catch (_) {
      return null;
    }
  }

  Future<bool> _hasWinget() async {
    if (!Platform.isWindows) return false;
    try {
      final result = await Process.run(
        'where.exe',
        const ['winget'],
        runInShell: false,
      ).timeout(const Duration(seconds: 3));
      return result.exitCode == 0;
    } catch (_) {
      return false;
    }
  }

  /// Installs FFmpeg automatically via existing binary, WinGet, or direct ZIP download.
  Future<FfmpegInstallResult> install({
    void Function(FfmpegInstallProgress)? onProgress,
  }) async {
    try {
      final existing = await resolveFfmpegPath(
        localAppDataOverride: localAppDataOverride,
        whereLookup: whereLookup,
      );
      if (existing != null) {
        return FfmpegInstallResult(
          installed: true,
          executablePath: existing,
          message: 'FFmpeg já está instalado.',
          method: 'existing',
        );
      }

      if (await _hasWinget()) {
        onProgress?.call(
          const FfmpegInstallProgress(
            stage: 'Instalando FFmpeg via WinGet...',
          ),
        );
        try {
          await Process.run(
            'winget',
            const [
              'install',
              '--id',
              'Gyan.FFmpeg',
              '-e',
              '--accept-package-agreements',
              '--accept-source-agreements',
              '--disable-interactivity',
            ],
            runInShell: false,
          ).timeout(const Duration(minutes: 5));
        } catch (_) {}

        final afterWinget = await resolveFfmpegPath(
          localAppDataOverride: localAppDataOverride,
          whereLookup: whereLookup,
        );
        if (afterWinget != null) {
          return FfmpegInstallResult(
            installed: true,
            executablePath: afterWinget,
            message: 'FFmpeg instalado via WinGet.',
            method: 'winget',
          );
        }
      }

      return await _installFromDirectDownload(onProgress: onProgress);
    } catch (e) {
      return FfmpegInstallResult(
        installed: false,
        executablePath: null,
        message: 'Falha ao instalar FFmpeg: $e',
        method: 'failed',
      );
    }
  }

  Future<FfmpegInstallResult> _installFromDirectDownload({
    void Function(FfmpegInstallProgress)? onProgress,
  }) async {
    Directory? tempDir;
    HttpClient? httpClient;
    try {
      tempDir = await Directory.systemTemp.createTemp('motion_forge_ffmpeg_');
      final zipFile = File(p.join(tempDir.path, 'ffmpeg-essentials.zip'));
      final extractDir = Directory(p.join(tempDir.path, 'extracted'));
      await extractDir.create(recursive: true);

      onProgress?.call(
        const FfmpegInstallProgress(stage: 'Baixando FFmpeg...', progress: 0.0),
      );

      httpClient = HttpClient()
        ..connectionTimeout = const Duration(seconds: 30);
      final request = await httpClient.getUrl(_essentialsZipUri);
      request.headers.set(
        HttpHeaders.userAgentHeader,
        'MotionForge-Desktop/1.0',
      );
      final response = await request.close();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        return FfmpegInstallResult(
          installed: false,
          executablePath: null,
          message:
              'Falha ao baixar FFmpeg (HTTP ${response.statusCode}).',
          method: 'failed',
        );
      }

      final totalBytes = response.contentLength;
      var receivedBytes = 0;
      var lastReportedPercent = -1;
      final sink = zipFile.openWrite();
      try {
        await for (final chunk in response) {
          sink.add(chunk);
          receivedBytes += chunk.length;
          if (totalBytes > 0) {
            final ratio = (receivedBytes / totalBytes).clamp(0.0, 1.0);
            final percent = (ratio * 100).floor();
            if (percent != lastReportedPercent) {
              lastReportedPercent = percent;
              onProgress?.call(
                FfmpegInstallProgress(
                  stage: 'Baixando FFmpeg...',
                  progress: ratio,
                ),
              );
            }
          }
        }
        await sink.flush();
      } finally {
        await sink.close();
      }

      onProgress?.call(
        const FfmpegInstallProgress(stage: 'Extraindo FFmpeg...'),
      );

      final escapedZip = zipFile.path.replaceAll("'", "''");
      final escapedDest = extractDir.path.replaceAll("'", "''");
      final expandResult = await Process.run(
        'powershell.exe',
        [
          '-NoProfile',
          '-Command',
          "Expand-Archive -Path '$escapedZip' -DestinationPath '$escapedDest' -Force",
        ],
        runInShell: false,
      ).timeout(const Duration(minutes: 3));

      if (expandResult.exitCode != 0) {
        return FfmpegInstallResult(
          installed: false,
          executablePath: null,
          message:
              'Falha ao extrair FFmpeg: ${'${expandResult.stderr}'.trim()}',
          method: 'failed',
        );
      }

      File? foundFfmpeg;
      File? foundFfprobe;
      await for (final entity in extractDir.list(
        recursive: true,
        followLinks: false,
      )) {
        if (entity is! File) continue;
        final fileName = p.basename(entity.path).toLowerCase();
        if (fileName == 'ffmpeg.exe' && foundFfmpeg == null) {
          foundFfmpeg = entity;
        } else if (fileName == 'ffprobe.exe' && foundFfprobe == null) {
          foundFfprobe = entity;
        }
        if (foundFfmpeg != null && foundFfprobe != null) break;
      }

      if (foundFfmpeg == null) {
        return const FfmpegInstallResult(
          installed: false,
          executablePath: null,
          message: 'ffmpeg.exe não encontrado no arquivo baixado.',
          method: 'failed',
        );
      }

      final targetBinDir = Directory(
        p.join(
          managedInstallDir(localAppDataOverride: localAppDataOverride),
          'bin',
        ),
      );
      await targetBinDir.create(recursive: true);

      await foundFfmpeg.copy(p.join(targetBinDir.path, 'ffmpeg.exe'));
      if (foundFfprobe != null) {
        await foundFfprobe.copy(p.join(targetBinDir.path, 'ffprobe.exe'));
      }

      final resolved = await resolveFfmpegPath(
        localAppDataOverride: localAppDataOverride,
        whereLookup: whereLookup,
      );
      if (resolved == null) {
        return const FfmpegInstallResult(
          installed: false,
          executablePath: null,
          message: 'FFmpeg foi extraído, mas não pôde ser validado.',
          method: 'failed',
        );
      }

      return FfmpegInstallResult(
        installed: true,
        executablePath: resolved,
        message: 'FFmpeg instalado com sucesso.',
        method: 'download',
      );
    } catch (e) {
      return FfmpegInstallResult(
        installed: false,
        executablePath: null,
        message: 'Falha ao baixar/instalar FFmpeg: $e',
        method: 'failed',
      );
    } finally {
      httpClient?.close(force: true);
      if (tempDir != null) {
        try {
          if (await tempDir.exists()) {
            await tempDir.delete(recursive: true);
          }
        } catch (_) {}
      }
    }
  }
}
