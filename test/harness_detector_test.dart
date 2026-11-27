import 'package:flutter_test/flutter_test.dart';
import 'package:motion_forge/services/harness_detector_service.dart';

void main() {
  group('HarnessDetectorService.parseVersionLine', () {
    test('extracts semver from Claude Code output', () {
      expect(
        HarnessDetectorService.parseVersionLine('2.1.216 (Claude Code)'),
        '2.1.216',
      );
    });

    test('extracts semver from Codex CLI output', () {
      expect(
        HarnessDetectorService.parseVersionLine('codex-cli 0.167.1'),
        '0.167.1',
      );
    });

    test('extracts plain semver output', () {
      expect(HarnessDetectorService.parseVersionLine('1.5.17'), '1.5.17');
    });

    test('strips ANSI sequences and handles multiline output', () {
      expect(
        HarnessDetectorService.parseVersionLine(
          '\r\n\x1B[32mv2.4.0-beta.1\x1B[0m\nbuild info',
        ),
        'v2.4.0-beta.1',
      );
    });

    test('returns null for empty or ANSI-only output', () {
      expect(HarnessDetectorService.parseVersionLine(''), isNull);
      expect(HarnessDetectorService.parseVersionLine('   \r\n  '), isNull);
      expect(HarnessDetectorService.parseVersionLine('\x1B[0m'), isNull);
    });
  });
}
