class TelemetryModel {
  final double? cpu;
  final double? cpuTemp;
  final double? ram;
  final double? disk;
  final int? gpu;
  final int? gpuTemp;

  const TelemetryModel({
    this.cpu,
    this.cpuTemp,
    this.ram,
    this.disk,
    this.gpu,
    this.gpuTemp,
  });

  factory TelemetryModel.fromJson(Map<String, dynamic> json) {
    return TelemetryModel(
      cpu: (json['cpu'] as num?)?.toDouble(),
      cpuTemp: (json['cpuTemp'] as num?)?.toDouble(),
      ram: (json['ram'] as num?)?.toDouble(),
      disk: (json['disk'] as num?)?.toDouble(),
      gpu: (json['gpu'] as num?)?.toInt(),
      gpuTemp: (json['gpuTemp'] as num?)?.toInt(),
    );
  }

  static const empty = TelemetryModel();
}
