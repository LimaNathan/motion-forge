/// Pure static helpers to sanitize terminal output and extract Motion Forge media signals.
abstract final class OutputSniffer {
  // Matches OSC sequences (e.g., terminal title updates), CSI sequences, and single ESC codes.
  static final RegExp _ansiPattern = RegExp(
    r'\x1B\][^\x07\x1B]*(?:\x07|\x1B\\)'
    r'|\x1B\[[0-9;?]*[ -/]*[@-~]'
    r'|\x1B[@-Z\\-_]'
    r'|\r',
  );

  static final RegExp _savedMediaPattern = RegExp(
    r'''\bsaved\s+["']?([^\r\n"']+?\.(?:mp4|wav|mp3|mov|webm))["']?(?=\s|$)''',
    caseSensitive: false,
  );

  /// Removes ANSI escape sequences and carriage returns from [input].
  static String stripAnsi(String input) {
    if (input.isEmpty) return input;
    return input.replaceAll(_ansiPattern, '');
  }

  /// Extracts the file path from a `saved <path>.(mp4|wav|mp3|mov|webm)` line.
  static String? extractSavedMediaPath(String chunk) {
    final clean = stripAnsi(chunk);
    if (clean.isEmpty) return null;

    final match = _savedMediaPattern.firstMatch(clean);
    if (match == null) return null;
    final path = match.group(1)?.trim();
    return (path == null || path.isEmpty) ? null : path;
  }
}
