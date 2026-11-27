import 'dart:async';
import 'package:battery_plus/battery_plus.dart';
import 'package:flutter/foundation.dart';

class LocalBatteryInfo {
  final int level;
  final BatteryState state;

  const LocalBatteryInfo({
    this.level = 100,
    this.state = BatteryState.unknown,
  });

  bool get isCharging =>
      state == BatteryState.charging || state == BatteryState.full;

  String get stateDescription {
    switch (state) {
      case BatteryState.charging:
        return 'Charging';
      case BatteryState.discharging:
        return 'Discharging';
      case BatteryState.full:
        return 'Full';
      case BatteryState.connectedNotCharging:
        return 'Connected (Not Charging)';
      case BatteryState.unknown:
        return 'Wireless Link';
    }
  }
}

class LocalBatteryService {
  final Battery _battery = Battery();
  StreamSubscription<BatteryState>? _stateSubscription;
  Timer? _periodicTimer;

  final ValueNotifier<LocalBatteryInfo> batteryNotifier =
      ValueNotifier(const LocalBatteryInfo());

  Future<void> init() async {
    await _updateBattery();

    _stateSubscription = _battery.onBatteryStateChanged.listen((state) async {
      final level = await _getSafeLevel();
      batteryNotifier.value = LocalBatteryInfo(level: level, state: state);
    });

    _periodicTimer = Timer.periodic(const Duration(seconds: 30), (_) => _updateBattery());
  }

  Future<void> _updateBattery() async {
    try {
      final level = await _getSafeLevel();
      final state = await _battery.batteryState;
      batteryNotifier.value = LocalBatteryInfo(level: level, state: state);
    } catch (_) {}
  }

  Future<int> _getSafeLevel() async {
    try {
      return await _battery.batteryLevel;
    } catch (_) {
      return batteryNotifier.value.level;
    }
  }

  void dispose() {
    _stateSubscription?.cancel();
    _periodicTimer?.cancel();
    batteryNotifier.dispose();
  }
}
