import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import 'ffmpeg_installer_service.dart';

/// Voice metadata returned by `edge-tts --list-voices` or fallback presets.
@immutable
class VoiceOption {
  const VoiceOption({
    required this.shortName,
    required this.locale,
    required this.gender,
    required this.friendlyName,
  });

  final String shortName;
  final String locale;
  final String gender;
  final String friendlyName;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is VoiceOption &&
        other.shortName == shortName &&
        other.locale == locale &&
        other.gender == gender &&
        other.friendlyName == friendlyName;
  }

  @override
  int get hashCode => Object.hash(shortName, locale, gender, friendlyName);
}

/// Output of a native Motion Forge voiceover generation run.
@immutable
class TtsResult {
  const TtsResult({
    required this.success,
    required this.outputPath,
    this.timestampsPath,
    required this.stdout,
    required this.stderr,
  });

  final bool success;
  final String outputPath;
  final String? timestampsPath;
  final String stdout;
  final String stderr;
}

/// Wraps `edge-tts` voice discovery and native Python inline voiceover synthesis.
class TtsService {
  static const List<VoiceOption> fallbackVoices = [
    VoiceOption(
      shortName: 'pt-BR-AntonioNeural',
      locale: 'pt-BR',
      gender: 'Male',
      friendlyName: 'Antonio (PT-BR)',
    ),
    VoiceOption(
      shortName: 'pt-BR-ThalitaMultilingualNeural',
      locale: 'pt-BR',
      gender: 'Female',
      friendlyName: 'Thalita Multilingual (PT-BR)',
    ),
    VoiceOption(
      shortName: 'pt-BR-FranciscaNeural',
      locale: 'pt-BR',
      gender: 'Female',
      friendlyName: 'Francisca (PT-BR)',
    ),
    VoiceOption(
      shortName: 'en-US-AndrewNeural',
      locale: 'en-US',
      gender: 'Male',
      friendlyName: 'Andrew (EN-US)',
    ),
    VoiceOption(
      shortName: 'en-US-AvaNeural',
      locale: 'en-US',
      gender: 'Female',
      friendlyName: 'Ava (EN-US)',
    ),
    VoiceOption(
      shortName: 'es-ES-AlvaroNeural',
      locale: 'es-ES',
      gender: 'Male',
      friendlyName: 'Alvaro (ES-ES)',
    ),
    VoiceOption(
      shortName: 'es-ES-ElviraNeural',
      locale: 'es-ES',
      gender: 'Female',
      friendlyName: 'Elvira (ES-ES)',
    ),
  ];

  static final RegExp _shortNamePattern = RegExp(
    r'^([a-z]{2,3}-[A-Z]{2,3}-[^\s]+)$',
  );

  /// Lists available `edge-tts` voices, falling back to [fallbackVoices] on error.
  Future<List<VoiceOption>> listVoices() async {
    try {
      final result = await Process.run(
        'python',
        const ['-m', 'edge_tts', '--list-voices'],
        runInShell: false,
      ).timeout(const Duration(seconds: 10));

      if (result.exitCode != 0) {
        return fallbackVoices;
      }

      final parsed = parseVoicesOutput(result.stdout as String);
      return parsed.isEmpty ? fallbackVoices : parsed;
    } catch (_) {
      return fallbackVoices;
    }
  }

  /// Parses `python -m edge_tts --list-voices` stdout into [VoiceOption] entries.
  static List<VoiceOption> parseVoicesOutput(String output) {
    final trimmed = output.trim();
    if (trimmed.isEmpty) return const [];

    if (trimmed.contains('ShortName:') || trimmed.contains('Name:')) {
      return _parseKeyValueBlocks(trimmed);
    }

    return _parseColumnTable(trimmed);
  }

  static List<VoiceOption> _parseColumnTable(String output) {
    final voices = <VoiceOption>[];
    for (final rawLine in output.split(RegExp(r'\r?\n'))) {
      final line = rawLine.trim();
      if (line.isEmpty ||
          line.startsWith('Name ') ||
          line.startsWith('---')) {
        continue;
      }

      final columns = line.split(RegExp(r'\s{2,}'));
      if (columns.isEmpty) continue;

      final shortName = columns.first.trim();
      if (!_shortNamePattern.hasMatch(shortName)) continue;

      final locale = _extractLocale(shortName);
      final gender = columns.length > 1 ? columns[1].trim() : 'Unknown';
      final friendlyName = _buildFriendlyName(shortName, locale);

      voices.add(
        VoiceOption(
          shortName: shortName,
          locale: locale,
          gender: gender,
          friendlyName: friendlyName,
        ),
      );
    }
    return voices;
  }

  static List<VoiceOption> _parseKeyValueBlocks(String output) {
    final voices = <VoiceOption>[];
    String? shortName;
    String? gender;
    String? locale;
    String? friendlyName;

    void flush() {
      final currentShortName = shortName;
      if (currentShortName != null && currentShortName.isNotEmpty) {
        final resolvedLocale = locale ?? _extractLocale(currentShortName);
        voices.add(
          VoiceOption(
            shortName: currentShortName,
            locale: resolvedLocale,
            gender: gender ?? 'Unknown',
            friendlyName:
                friendlyName ??
                _buildFriendlyName(currentShortName, resolvedLocale),
          ),
        );
      }
      shortName = null;
      gender = null;
      locale = null;
      friendlyName = null;
    }

    for (final rawLine in output.split(RegExp(r'\r?\n'))) {
      final line = rawLine.trim();
      if (line.isEmpty) {
        flush();
        continue;
      }
      final sep = line.indexOf(':');
      if (sep <= 0) continue;
      final key = line.substring(0, sep).trim();
      final value = line.substring(sep + 1).trim();

      switch (key) {
        case 'ShortName':
          shortName = value;
        case 'Name':
          shortName ??= value;
          friendlyName ??= value;
        case 'Gender':
          gender = value;
        case 'Locale':
          locale = value;
        case 'FriendlyName':
          friendlyName = value;
      }
    }
    flush();

    return voices;
  }

  static String _extractLocale(String shortName) {
    final parts = shortName.split('-');
    if (parts.length >= 2) {
      return '${parts[0]}-${parts[1]}';
    }
    return 'unknown';
  }

  static String _buildFriendlyName(String shortName, String locale) {
    final parts = shortName.split('-');
    final rawVoice = parts.length >= 3 ? parts.sublist(2).join('-') : shortName;
    final cleanVoice = rawVoice
        .replaceAll('MultilingualNeural', ' Multilingual')
        .replaceAll('Neural', '');
    return '$cleanVoice (${locale.toUpperCase()})';
  }

  static const String _inlineTtsRunner = r'''
import asyncio
import json
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

try:
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    sys.stderr.reconfigure(encoding="utf-8", errors="replace")
except Exception:
    pass

PHONETIC_PTBR = {
    "pull request": "púl rikuést",
    "code review": "côude riviú",
    "open-source": "ôupen sórce",
    "open source": "ôupen sórce",
    "machine learning": "machíne lârninh",
    "fine-tuning": "fáine tiúning",
    "hot reload": "hót rilôud",
    "Next.js": "Nékst djêi ésse",
    "Node.js": "Nôude djêi ésse",
    "React Native": "Riéct Nêitiv",
    "CI/CD": "Cê-Í Cê-Dê",
    "Flutter": "Flâter",
    "Docker": "Dóker",
    "Python": "Páiton",
    "TypeScript": "Táipiscrípt",
    "JavaScript": "Djávascrípt",
    "PostgreSQL": "Póstigris Quéli",
    "GraphQL": "Gréf Quéli",
    "boilerplate": "bóilerpleite",
    "framework": "frêimiuork",
    "workflow": "uôrkflôu",
    "pipeline": "páipelaine",
    "backend": "bék-éndi",
    "frontend": "frônti-éndi",
    "endpoint": "éndipoint",
    "webhook": "uébi-húk",
    "payload": "pêiloud",
    "deploy": "diplói",
    "commit": "comít",
    "branch": "brêntch",
    "merge": "mêrdji",
    "token": "tôuken",
    "tokens": "tôukens",
    "prompt": "prômpti",
    "cache": "kéche",
    "debug": "debâg",
    "streaming": "istríminh",
    "timeout": "taimáut",
    "fallback": "fólbék",
    "build": "bíud",
    "runtime": "rântaime",
    "async": "ássink",
    "mock": "mók",
    "schema": "iskíma",
    "query": "kuéri",
    "LLM": "Éli-Éli-Émi",
    "MCP": "Émi-Cê-Pê",
    "CLI": "Cê-Éli-Í",
    "API": "Éi-Pi-Ái",
    "SDK": "Éssi-Dê-Ká",
    "JSON": "Djêison",
    "SQL": "Éssi-Quéli",
    "HTML": "Agá-Tê-Émi-Éli",
    "CSS": "Cê-Éssi-Éssi",
    "UI": "Iú-Ái",
    "UX": "Iú-Éks",
    "LUFS": "Lúfs",
}

def normalize_text(text: str) -> str:
    lines = [line.strip() for line in text.splitlines() if line.strip()]
    joined = " ".join(lines)
    return re.sub(r"\s+", " ", joined).strip()

def apply_phonetic_ptbr(text: str):
    cleaned = re.sub(r"\s+([,.;:!?])", r"\1", text)
    cleaned = re.sub(r"\.{3,}", "...", cleaned)
    keys = sorted(PHONETIC_PTBR.keys(), key=len, reverse=True)
    pattern = re.compile(
        r"(?<![A-Za-zÀ-ÿ0-9_])(" + "|".join(re.escape(k) for k in keys) + r")(?![A-Za-zÀ-ÿ0-9_])",
        flags=re.IGNORECASE,
    )
    lookup = {k.lower(): PHONETIC_PTBR[k] for k in keys}
    applied = []
    def _replace(match):
        orig = match.group(1)
        rep = lookup.get(orig.lower(), orig)
        applied.append({"original": orig, "phonetic": rep})
        return rep
    return pattern.sub(_replace, cleaned), applied

def find_ffmpeg(configured_path=None):
    if configured_path and Path(configured_path).exists():
        return configured_path
    exe = shutil.which("ffmpeg")
    if exe:
        return exe
    try:
        import imageio_ffmpeg
        exe = imageio_ffmpeg.get_ffmpeg_exe()
        if exe and Path(exe).exists():
            return exe
    except Exception:
        pass
    return None

async def synthesize(tts_text: str, output_mp3: Path, voice: str, rate: str, pitch: str, volume: str):
    import edge_tts
    communicate = edge_tts.Communicate(
        text=tts_text,
        voice=voice,
        rate=rate,
        pitch=pitch,
        volume=volume,
        boundary="WordBoundary",
    )
    output_mp3.parent.mkdir(parents=True, exist_ok=True)
    words = []
    with open(output_mp3, "wb") as f:
        async for chunk in communicate.stream():
            ctype = chunk.get("type")
            if ctype == "audio":
                f.write(chunk["data"])
            elif ctype == "WordBoundary":
                offset_s = float(chunk["offset"]) / 10_000_000.0
                dur_s = float(chunk["duration"]) / 10_000_000.0
                words.append({
                    "word": chunk.get("text", ""),
                    "start": round(offset_s, 4),
                    "end": round(offset_s + dur_s, 4),
                    "duration": round(dur_s, 4),
                })
    return words

def master_audio(mp3_path: Path, ffmpeg_exe: str, target_lufs: float = -14.0, target_tp: float = -1.5):
    with tempfile.NamedTemporaryFile(suffix=".mp3", delete=False, dir=str(mp3_path.parent)) as tmp:
        tmp_path = Path(tmp.name)
    try:
        measure_cmd = [
            ffmpeg_exe, "-hide_banner", "-y", "-i", str(mp3_path),
            "-af", f"loudnorm=I={target_lufs}:TP={target_tp}:LRA=11:print_format=json",
            "-f", "null", "-",
        ]
        proc = subprocess.run(measure_cmd, capture_output=True, text=True, encoding="utf-8", errors="replace")
        stats_match = re.search(r"\{[^{}]*\"input_i\"[^{}]*\}", proc.stderr, flags=re.DOTALL)
        if proc.returncode == 0 and stats_match:
            stats = json.loads(stats_match.group(0))
            loudnorm_filter = (
                f"loudnorm=I={target_lufs}:TP={target_tp}:LRA=11:linear=true:"
                f"measured_I={stats['input_i']}:measured_TP={stats['input_tp']}:"
                f"measured_LRA={stats['input_lra']}:measured_thresh={stats['input_thresh']}:"
                f"offset={stats['target_offset']}"
            )
        else:
            loudnorm_filter = f"loudnorm=I={target_lufs}:TP={target_tp}:LRA=11"
        render_cmd = [
            ffmpeg_exe, "-v", "error", "-y", "-i", str(mp3_path),
            "-af", loudnorm_filter, "-ar", "44100", "-b:a", "192k", str(tmp_path),
        ]
        subprocess.check_call(render_cmd)
        shutil.move(str(tmp_path), str(mp3_path))
    finally:
        if tmp_path.exists():
            tmp_path.unlink(missing_ok=True)

def main():
    cfg_path = Path(sys.argv[1])
    cfg = json.loads(cfg_path.read_text(encoding="utf-8"))
    raw_text = cfg["text"]
    normalized_text = normalize_text(raw_text) if cfg.get("normalize", True) else raw_text.strip()
    if not normalized_text:
        print("Erro: texto de entrada vazio.", file=sys.stderr)
        return 1
    phonetic_enabled = bool(cfg.get("phonetic", True))
    if phonetic_enabled:
        tts_text, replacements = apply_phonetic_ptbr(normalized_text)
    else:
        tts_text, replacements = normalized_text, []
    output_mp3 = Path(cfg["output_path"])
    timestamps_path = Path(cfg["timestamps_path"])
    voice = cfg["voice"]
    rate = cfg["rate"]
    pitch = cfg["pitch"]
    volume = cfg["volume"]
    words = asyncio.run(synthesize(tts_text, output_mp3, voice, rate, pitch, volume))
    mastered = False
    if cfg.get("master", False):
        ffmpeg_exe = find_ffmpeg(cfg.get("ffmpeg_path"))
        if ffmpeg_exe:
            master_audio(output_mp3, ffmpeg_exe)
            mastered = True
        else:
            print("Aviso: ffmpeg não encontrado; masterização -14 LUFS ignorada.", file=sys.stderr)
    total_duration = round(float(words[-1]["end"]), 4) if words else 0.0
    payload = {
        "voice": voice,
        "rate": rate,
        "pitch": pitch,
        "volume": volume,
        "phonetic_enabled": phonetic_enabled,
        "mastered_lufs": -14.0 if mastered else None,
        "mastered_tp_db": -1.5 if mastered else None,
        "audio_file": str(output_mp3),
        "original_text": normalized_text,
        "tts_text": tts_text,
        "phonetic_replacements": replacements,
        "duration": total_duration,
        "word_count": len(words),
        "words": words,
    }
    timestamps_path.parent.mkdir(parents=True, exist_ok=True)
    timestamps_path.write_text(json.dumps(payload, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"Áudio gerado: {output_mp3}")
    print(f"Timestamps gerados ({len(words)} palavras, ~{total_duration:.2f}s): {timestamps_path}")
    return 0

raise SystemExit(main())
''';

  /// Generates a voiceover audio file and word-level timestamps JSON natively via `edge_tts`.
  Future<TtsResult> generateVoiceover({
    String? skillScriptsPath,
    required String text,
    required String outputPath,
    String voice = 'pt-BR-AntonioNeural',
    String rate = '+14%',
    String pitch = '+0Hz',
    String volume = '+0%',
    bool noPhonetic = false,
    bool noNormalize = false,
    bool master = false,
  }) async {
    final stem = p.basenameWithoutExtension(outputPath);
    final expectedTimestamps = p.join(
      p.dirname(outputPath),
      '${stem}_timestamps.json',
    );

    Directory? tempDir;
    try {
      final resolvedFfmpegPath = master
          ? await FfmpegInstallerService.resolveFfmpegPath()
          : null;
      tempDir = await Directory.systemTemp.createTemp('motion_forge_tts_');
      final configFile = File(p.join(tempDir.path, 'tts_request.json'));
      await configFile.writeAsString(
        jsonEncode({
          'text': text,
          'output_path': outputPath,
          'timestamps_path': expectedTimestamps,
          'voice': voice,
          'rate': rate,
          'pitch': pitch,
          'volume': volume,
          'phonetic': !noPhonetic,
          'normalize': !noNormalize,
          'master': master,
          'ffmpeg_path': resolvedFfmpegPath,
        }),
        flush: true,
      );

      final result = await Process.run(
        'python',
        ['-c', _inlineTtsRunner, configFile.path],
        runInShell: false,
        environment: {
          ...Platform.environment,
          'PYTHONUTF8': '1',
          'PYTHONIOENCODING': 'utf-8',
        },
      );

      final tsExists = await File(expectedTimestamps).exists();

      return TtsResult(
        success: result.exitCode == 0,
        outputPath: outputPath,
        timestampsPath: tsExists ? expectedTimestamps : null,
        stdout: result.stdout as String,
        stderr: result.stderr as String,
      );
    } catch (e) {
      return TtsResult(
        success: false,
        outputPath: outputPath,
        timestampsPath: null,
        stdout: '',
        stderr: e.toString(),
      );
    } finally {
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
