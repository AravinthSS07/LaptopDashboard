class BatteryModel {
  final int? percent;
  final String status;

  const BatteryModel({
    this.percent,
    this.status = 'NotPresent',
  });

  bool get isCharging => status.toLowerCase() == 'charging';
  bool get isPresent => status.toLowerCase() != 'notpresent' && percent != null;

  factory BatteryModel.fromJson(Map<String, dynamic> json) {
    return BatteryModel(
      percent: (json['percent'] as num?)?.toInt(),
      status: json['status'] as String? ?? 'NotPresent',
    );
  }

  static const empty = BatteryModel();
}
