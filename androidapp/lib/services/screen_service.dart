import 'package:flutter/services.dart';

class ScreenService {
  ScreenService._();

  static const MethodChannel _channel =
      MethodChannel('com.aravinthss07.androidapp/screen');

  static Future<void> setKeepScreenOn(bool enabled) async {
    try {
      await _channel.invokeMethod('setKeepScreenOn', {'enabled': enabled});
    } catch (_) {
      // Ignored on unsupported platforms or during tests
    }
  }
}
