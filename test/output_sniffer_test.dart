import 'package:flutter_test/flutter_test.dart';
import 'package:motion_forge/services/output_sniffer.dart';

void main() {
  group('OutputSniffer.stripAnsi', () {
    test('returns empty or plain text unchanged', () {
      expect(OutputSniffer.stripAnsi(''), '');
      expect(OutputSniffer.stripAnsi('plain output 123'), 'plain output 123');
    });

    test('strips CSI color sequences, OSC sequences, and carriage returns', () {
      const raw =
          '\x1B]0;Motion Forge\x07\x1B[32mOK\x1B[0m\r\n\x1B[1;34msaved out/render.mp4\x1B[0m\x1B]8;;\x1B\\';
      expect(
        OutputSniffer.stripAnsi(raw),
        'OK\nsaved out/render.mp4',
      );
    });
  });

  group('OutputSniffer.extractSavedMediaPath', () {
    test('extracts Windows mp4 path', () {
      const chunk = r'rendered -> saved C:\proj\out\video.mp4';
      expect(
        OutputSniffer.extractSavedMediaPath(chunk),
        r'C:\proj\out\video.mp4',
      );
    });

    test('extracts relative mp3 path with ANSI codes', () {
      const chunk = '\x1B[32msaved out/vo.mp3\x1B[0m\r\n';
      expect(OutputSniffer.extractSavedMediaPath(chunk), 'out/vo.mp3');
    });

    test('supports quoted paths and other supported media extensions', () {
      expect(
        OutputSniffer.extractSavedMediaPath('saved "out/mix final.wav"'),
        'out/mix final.wav',
      );
      expect(
        OutputSniffer.extractSavedMediaPath("saved 'out/clip.webm'"),
        'out/clip.webm',
      );
      expect(
        OutputSniffer.extractSavedMediaPath('saved out/readme.txt'),
        isNull,
      );
    });
  });
}
