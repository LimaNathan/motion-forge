import 'package:flutter/material.dart';

/// Supported CLI agent harnesses and shells.
enum HarnessKind { claude, agy, codex, gemini, powershell }

/// Metadata and availability status for an agent harness or shell.
@immutable
class HarnessInfo {
  const HarnessInfo({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.command,
    required this.version,
    required this.isInstalled,
    required this.kind,
    required this.accentColor,
  });

  final String id;
  final String name;
  final String subtitle;
  final String command;
  final String? version;
  final bool isInstalled;
  final HarnessKind kind;
  final Color accentColor;

  HarnessInfo copyWith({
    String? id,
    String? name,
    String? subtitle,
    String? command,
    String? version,
    bool clearVersion = false,
    bool? isInstalled,
    HarnessKind? kind,
    Color? accentColor,
  }) {
    return HarnessInfo(
      id: id ?? this.id,
      name: name ?? this.name,
      subtitle: subtitle ?? this.subtitle,
      command: command ?? this.command,
      version: clearVersion ? null : (version ?? this.version),
      isInstalled: isInstalled ?? this.isInstalled,
      kind: kind ?? this.kind,
      accentColor: accentColor ?? this.accentColor,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is HarnessInfo &&
        other.id == id &&
        other.name == name &&
        other.subtitle == subtitle &&
        other.command == command &&
        other.version == version &&
        other.isInstalled == isInstalled &&
        other.kind == kind &&
        other.accentColor == accentColor;
  }

  @override
  int get hashCode => Object.hash(
        id,
        name,
        subtitle,
        command,
        version,
        isInstalled,
        kind,
        accentColor,
      );
}
