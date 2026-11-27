import 'dart:math' as math;
import 'dart:typed_data';

import '../services/skill_config_parser.dart';
import 'forge_physics.dart';

/// Discrete SFX trigger scheduled on the Motion Forge scene timeline.
class ForgeSfxEvent {
  const ForgeSfxEvent({
    required this.time,
    required this.type,
    this.gain = 0.7,
  });

  final double time;
  final String type;
  final double gain;

  Map<String, dynamic> toJson() => {
        'time': time,
        'type': type,
        'gain': gain,
      };

  factory ForgeSfxEvent.fromJson(Map<String, dynamic> json) {
    return ForgeSfxEvent(
      time: (json['time'] as num?)?.toDouble() ?? 0.0,
      type: (json['type'] as String?) ?? 'key-click',
      gain: (json['gain'] as num?)?.toDouble() ?? 0.7,
    );
  }
}

/// Pure-Dart deterministic PCM 16-bit WAV synthesizer for Motion Forge SFX.
abstract final class ForgeSfxSynth {
  static const Map<String, String> _toggleKeyByType = {
    'key-click': 'keyClick',
    'terminal-beep': 'terminalBeep',
    'relay-tick': 'relayTick',
    'glitch-burst': 'glitchBurst',
  };

  /// Synthesizes [events] over [durationSec] into a valid RIFF/WAVE PCM 16-bit byte buffer.
  static Uint8List renderToWavBytes(
    List<ForgeSfxEvent> events,
    double durationSec, {
    ForgeSoundConfig? sound,
    int sampleRate = 44100,
  }) {
    final safeDuration = math.max(0.1, durationSec);
    final safeRate = math.max(8000, sampleRate);
    final totalSamples = (safeDuration * safeRate).ceil();
    final buffer = Float64List(totalSamples);

    final sfxEnabled = sound?.sfxEnabled ?? true;
    final masterVol = (sound?.masterVolume ?? 0.85).clamp(0.0, 1.0);
    final sfxDb = sound?.sfxVolumeDb ?? -6.0;
    final sfxLinear = math.pow(10.0, sfxDb / 20.0).toDouble();
    final globalGain = sfxEnabled ? masterVol * sfxLinear : 0.0;

    if (globalGain > 0.0001) {
      for (var i = 0; i < events.length; i++) {
        final event = events[i];
        final toggleKey = _toggleKeyByType[event.type];
        if (toggleKey != null && sound != null) {
          final allowed = sound.sfxToggles[toggleKey] ?? true;
          if (!allowed) continue;
        }
        _mixEvent(
          buffer,
          safeRate,
          event,
          globalGain * event.gain.clamp(0.0, 2.0),
          seed: 0x13579BDF ^ (i * 2654435761),
        );
      }
    }

    return _encodeMonoWav16(buffer, safeRate);
  }

  static void _mixEvent(
    Float64List buffer,
    int sampleRate,
    ForgeSfxEvent event,
    double gain, {
    required int seed,
  }) {
    final startIdx = (event.time * sampleRate).round();
    if (startIdx >= buffer.length || startIdx < -sampleRate) return;

    final prng = ForgePrng(seed);
    final double eventLenSec;
    switch (event.type) {
      case 'key-click':
        eventLenSec = 0.018;
      case 'terminal-beep':
        eventLenSec = 0.075;
      case 'relay-tick':
        eventLenSec = 0.026;
      case 'glitch-burst':
        eventLenSec = 0.095;
      default:
        eventLenSec = 0.030;
    }

    final count = (eventLenSec * sampleRate).round();
    var prevNoise = 0.0;

    for (var n = 0; n < count; n++) {
      final idx = startIdx + n;
      if (idx < 0 || idx >= buffer.length) continue;
      final dt = n / sampleRate;
      final norm = n / math.max(1, count - 1);

      double sample;
      switch (event.type) {
        case 'key-click':
          final rawNoise = prng.nextDouble() * 2.0 - 1.0;
          final hpNoise = rawNoise - prevNoise * 0.72;
          prevNoise = rawNoise;
          final env = math.exp(-dt * 240.0);
          final body = math.sin(2.0 * math.pi * 1850.0 * dt) * 0.45;
          sample = (hpNoise * 0.55 + body) * env;
        case 'terminal-beep':
          final attack = math.min(1.0, dt / 0.004);
          final decay = math.exp(-dt * 32.0);
          final tone = math.sin(2.0 * math.pi * 880.0 * dt) * 0.65 +
              math.sin(2.0 * math.pi * 1760.0 * dt) * 0.25;
          sample = tone * attack * decay * (1.0 - norm * 0.15);
        case 'relay-tick':
          final env = math.exp(-dt * 185.0);
          final click = (prng.nextDouble() * 2.0 - 1.0) * 0.35;
          final metal = math.sin(2.0 * math.pi * 2400.0 * dt) * 0.45 +
              math.sin(2.0 * math.pi * 3700.0 * dt) * 0.30;
          sample = (click + metal) * env;
        case 'glitch-burst':
          // Bit-crushed stepped PRNG burst with square frequency step.
          if (n % 6 == 0) {
            prevNoise = prng.nextDouble() * 2.0 - 1.0;
          }
          final freq = norm < 0.5 ? 520.0 : 980.0;
          final sq = math.sin(2.0 * math.pi * freq * dt) >= 0 ? 1.0 : -1.0;
          final env = (1.0 - norm) * math.exp(-dt * 12.0);
          sample = (prevNoise * 0.65 + sq * 0.35) * env;
        default:
          sample = math.sin(2.0 * math.pi * 1000.0 * dt) * math.exp(-dt * 120.0);
      }

      buffer[idx] += sample * gain;
    }
  }

  static Uint8List _encodeMonoWav16(Float64List samples, int sampleRate) {
    const channels = 1;
    const bitsPerSample = 16;
    const bytesPerSample = bitsPerSample ~/ 8;
    final dataSize = samples.length * bytesPerSample;
    final byteData = ByteData(44 + dataSize);

    // RIFF header
    _writeAscii(byteData, 0, 'RIFF');
    byteData.setUint32(4, 36 + dataSize, Endian.little);
    _writeAscii(byteData, 8, 'WAVE');

    // fmt chunk
    _writeAscii(byteData, 12, 'fmt ');
    byteData.setUint32(16, 16, Endian.little); // PCM chunk size
    byteData.setUint16(20, 1, Endian.little); // PCM format
    byteData.setUint16(22, channels, Endian.little);
    byteData.setUint32(24, sampleRate, Endian.little);
    byteData.setUint32(28, sampleRate * channels * bytesPerSample, Endian.little);
    byteData.setUint16(32, channels * bytesPerSample, Endian.little);
    byteData.setUint16(34, bitsPerSample, Endian.little);

    // data chunk
    _writeAscii(byteData, 36, 'data');
    byteData.setUint32(40, dataSize, Endian.little);

    for (var i = 0; i < samples.length; i++) {
      // Soft clip via tanh-like curve to prevent harsh digital clipping.
      final x = samples[i].clamp(-1.5, 1.5);
      final limited = x / (1.0 + 0.35 * x.abs());
      final pcm = (limited.clamp(-1.0, 1.0) * 32767.0).round();
      byteData.setInt16(44 + i * 2, pcm, Endian.little);
    }

    return byteData.buffer.asUint8List();
  }

  static void _writeAscii(ByteData data, int offset, String ascii) {
    for (var i = 0; i < ascii.length; i++) {
      data.setUint8(offset + i, ascii.codeUnitAt(i));
    }
  }
}
