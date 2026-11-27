import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:motion_forge/services/ffmpeg_installer_service.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('mf_ffmpeg_installer_test_');
  });

  tearDown(() {
    if (tempDir.existsSync()) {
      try {
        tempDir.deleteSync(recursive: true);
      } catch (_) {}
    }
  });

  File createStubFile(String relPath) {
    final file = File(p.join(tempDir.path, relPath));
    file.parent.createSync(recursive: true);
    file.writeAsStringSync('stub');
    return file;
  }

  group('FfmpegInstallerService.resolveFfmpegPath', () {
    test('resolves via customPath when file exists', () async {
      final custom = createStubFile(p.join('custom', 'ffmpeg.exe'));

      final resolved = await FfmpegInstallerService.resolveFfmpegPath(
        customPath: custom.path,
        localAppDataOverride: tempDir.path,
        whereLookup: () async => null,
      );

      expect(resolved, custom.absolute.path);
    });

    test('resolves via whereLookup when customPath is absent', () async {
      final resolved = await FfmpegInstallerService.resolveFfmpegPath(
        localAppDataOverride: tempDir.path,
        whereLookup: () async => r'C:\Tools\ffmpeg.exe',
      );

      expect(resolved, r'C:\Tools\ffmpeg.exe');
    });

    test(
      'resolves inside managed MotionForge tools directory',
      () async {
        final managed = createStubFile(
          p.join('MotionForge', 'tools', 'ffmpeg', 'bin', 'ffmpeg.exe'),
        );

        final resolved = await FfmpegInstallerService.resolveFfmpegPath(
          localAppDataOverride: tempDir.path,
          whereLookup: () async => null,
        );

        expect(resolved, managed.absolute.path);
      },
    );

    test(
      'resolves inside WinGet Links directory',
      () async {
        final wingetLink = createStubFile(
          p.join('Microsoft', 'WinGet', 'Links', 'ffmpeg.exe'),
        );

        final resolved = await FfmpegInstallerService.resolveFfmpegPath(
          localAppDataOverride: tempDir.path,
          whereLookup: () async => null,
        );

        expect(resolved, wingetLink.absolute.path);
      },
    );

    test(
      'resolves inside WinGet Packages Gyan.FFmpeg subfolder',
      () async {
        final packageExe = createStubFile(
          p.join(
            'Microsoft',
            'WinGet',
            'Packages',
            'Gyan.FFmpeg_Microsoft.Winget.Source_8wekyb3d8bbwe',
            'ffmpeg-7.1-essentials_build',
            'bin',
            'ffmpeg.exe',
          ),
        );

        final resolved = await FfmpegInstallerService.resolveFfmpegPath(
          localAppDataOverride: tempDir.path,
          whereLookup: () async => null,
        );

        expect(resolved, packageExe.absolute.path);
      },
    );

    test('returns null when ffmpeg does not exist in any path', () async {
      final resolved = await FfmpegInstallerService.resolveFfmpegPath(
        customPath: p.join(tempDir.path, 'missing', 'ffmpeg.exe'),
        localAppDataOverride: tempDir.path,
        whereLookup: () async => null,
      );

      expect(resolved, isNull);
    });
  });

  group('FfmpegInstallerService.install', () {
    test('returns method existing when already detected', () async {
      final managed = createStubFile(
        p.join('MotionForge', 'tools', 'ffmpeg', 'bin', 'ffmpeg.exe'),
      );

      final service = FfmpegInstallerService(
        localAppDataOverride: tempDir.path,
        whereLookup: () async => null,
      );

      final result = await service.install();

      expect(result.installed, isTrue);
      expect(result.method, 'existing');
      expect(result.executablePath, managed.absolute.path);
    });
  });
}
