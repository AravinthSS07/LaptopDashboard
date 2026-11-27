import 'package:shared_preferences/shared_preferences.dart';

class StorageService {
  static const _keyHost = 'laptopmon_host';
  static const _keyPort = 'laptopmon_port';
  static const _keyPin = 'laptopmon_pin';
  static const _keyHostName = 'laptopmon_hostname';

  final SharedPreferences _prefs;

  StorageService(this._prefs);

  static Future<StorageService> init() async {
    final prefs = await SharedPreferences.getInstance();
    return StorageService(prefs);
  }

  String? get host => _prefs.getString(_keyHost);
  int get port => _prefs.getInt(_keyPort) ?? 8765;
  String? get pin => _prefs.getString(_keyPin);
  String? get hostName => _prefs.getString(_keyHostName);

  Future<void> saveConnectionInfo({
    required String host,
    required int port,
    required String pin,
    String? hostName,
  }) async {
    await _prefs.setString(_keyHost, host);
    await _prefs.setInt(_keyPort, port);
    await _prefs.setString(_keyPin, pin);
    if (hostName != null && hostName.isNotEmpty) {
      await _prefs.setString(_keyHostName, hostName);
    }
  }

  Future<void> clear() async {
    await _prefs.remove(_keyHost);
    await _prefs.remove(_keyPort);
    await _prefs.remove(_keyPin);
    await _prefs.remove(_keyHostName);
  }
}
