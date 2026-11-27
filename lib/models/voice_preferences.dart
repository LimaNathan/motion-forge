import 'package:flutter/foundation.dart';

/// Immutable Edge-TTS voiceover preferences synced between Studio UI and agent state.
@immutable
class VoicePreferences {
  const VoicePreferences({
    this.locale = 'pt-BR',
    this.voice = 'pt-BR-AntonioNeural',
    this.rate = '+14%',
    this.pitch = '+0Hz',
    this.volume = '+0%',
    this.phonetic = true,
    this.normalize = true,
    this.master = false,
  });

  final String locale;
  final String voice;
  final String rate;
  final String pitch;
  final String volume;
  final bool phonetic;
  final bool normalize;
  final bool master;

  VoicePreferences copyWith({
    String? locale,
    String? voice,
    String? rate,
    String? pitch,
    String? volume,
    bool? phonetic,
    bool? normalize,
    bool? master,
  }) {
    return VoicePreferences(
      locale: locale ?? this.locale,
      voice: voice ?? this.voice,
      rate: rate ?? this.rate,
      pitch: pitch ?? this.pitch,
      volume: volume ?? this.volume,
      phonetic: phonetic ?? this.phonetic,
      normalize: normalize ?? this.normalize,
      master: master ?? this.master,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'locale': locale,
      'voice': voice,
      'rate': rate,
      'pitch': pitch,
      'volume': volume,
      'phonetic': phonetic,
      'normalize': normalize,
      'master': master,
    };
  }

  factory VoicePreferences.fromJson(Map<String, dynamic> json) {
    const defaults = VoicePreferences();
    return VoicePreferences(
      locale: _readString(json['locale']) ?? defaults.locale,
      voice: _readString(json['voice']) ?? defaults.voice,
      rate: _readString(json['rate']) ?? defaults.rate,
      pitch: _readString(json['pitch']) ?? defaults.pitch,
      volume: _readString(json['volume']) ?? defaults.volume,
      phonetic: _readBool(json['phonetic']) ?? defaults.phonetic,
      normalize: _readBool(json['normalize']) ?? defaults.normalize,
      master: _readBool(json['master']) ?? defaults.master,
    );
  }

  static String? _readString(Object? value) {
    if (value is String && value.trim().isNotEmpty) {
      return value.trim();
    }
    return null;
  }

  static bool? _readBool(Object? value) {
    return value is bool ? value : null;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is VoicePreferences &&
        other.locale == locale &&
        other.voice == voice &&
        other.rate == rate &&
        other.pitch == pitch &&
        other.volume == volume &&
        other.phonetic == phonetic &&
        other.normalize == normalize &&
        other.master == master;
  }

  @override
  int get hashCode => Object.hash(
        locale,
        voice,
        rate,
        pitch,
        volume,
        phonetic,
        normalize,
        master,
      );
}
