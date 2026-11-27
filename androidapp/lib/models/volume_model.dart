class VolumeModel {
  final int level;
  final bool muted;

  const VolumeModel({
    this.level = 0,
    this.muted = false,
  });

  factory VolumeModel.fromJson(Map<String, dynamic> json) {
    return VolumeModel(
      level: (json['level'] as num?)?.toInt() ?? 0,
      muted: json['muted'] as bool? ?? false,
    );
  }

  VolumeModel copyWith({int? level, bool? muted}) {
    return VolumeModel(
      level: level ?? this.level,
      muted: muted ?? this.muted,
    );
  }

  static const empty = VolumeModel();
}
