import 'package:flutter/foundation.dart';

/// Media category for previewed project outputs and audio assets.
enum MediaKind { video, audio }

/// Represents a generated video or audio file inside a Motion Forge project.
@immutable
class MediaItem {
  const MediaItem({
    required this.id,
    required this.path,
    required this.name,
    required this.label,
    required this.kind,
    required this.modifiedAt,
    required this.sizeBytes,
    this.timestampsJsonPath,
    this.deliveryGroup = 'Principal',
    this.deliveryPath = '',
    this.aspectRatioLabel,
  });

  final String id;
  final String path;
  final String name;
  final String label;
  final MediaKind kind;
  final DateTime modifiedAt;
  final int sizeBytes;
  final String? timestampsJsonPath;
  final String deliveryGroup;
  final String deliveryPath;
  final String? aspectRatioLabel;

  bool get hasTimestamps => timestampsJsonPath != null;

  MediaItem copyWith({
    String? id,
    String? path,
    String? name,
    String? label,
    MediaKind? kind,
    DateTime? modifiedAt,
    int? sizeBytes,
    String? timestampsJsonPath,
    bool clearTimestampsJsonPath = false,
    String? deliveryGroup,
    String? deliveryPath,
    String? aspectRatioLabel,
    bool clearAspectRatioLabel = false,
  }) {
    return MediaItem(
      id: id ?? this.id,
      path: path ?? this.path,
      name: name ?? this.name,
      label: label ?? this.label,
      kind: kind ?? this.kind,
      modifiedAt: modifiedAt ?? this.modifiedAt,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      timestampsJsonPath: clearTimestampsJsonPath
          ? null
          : (timestampsJsonPath ?? this.timestampsJsonPath),
      deliveryGroup: deliveryGroup ?? this.deliveryGroup,
      deliveryPath: deliveryPath ?? this.deliveryPath,
      aspectRatioLabel: clearAspectRatioLabel
          ? null
          : (aspectRatioLabel ?? this.aspectRatioLabel),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is MediaItem &&
        other.id == id &&
        other.path == path &&
        other.name == name &&
        other.label == label &&
        other.kind == kind &&
        other.modifiedAt == modifiedAt &&
        other.sizeBytes == sizeBytes &&
        other.timestampsJsonPath == timestampsJsonPath &&
        other.deliveryGroup == deliveryGroup &&
        other.deliveryPath == deliveryPath &&
        other.aspectRatioLabel == aspectRatioLabel;
  }

  @override
  int get hashCode => Object.hash(
        id,
        path,
        name,
        label,
        kind,
        modifiedAt,
        sizeBytes,
        timestampsJsonPath,
        deliveryGroup,
        deliveryPath,
        aspectRatioLabel,
      );
}
