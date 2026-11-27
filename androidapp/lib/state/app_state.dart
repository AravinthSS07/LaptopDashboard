import 'dart:async';
import 'package:flutter/material.dart';

import '../models/battery_model.dart';
import '../models/media_model.dart';
import '../models/notification_model.dart';
import '../models/telemetry_model.dart';
import '../models/volume_model.dart';
import '../services/bonsoir_discovery_service.dart';
import '../services/local_battery_service.dart';
import '../services/notification_service.dart';
import '../services/screen_service.dart';
import '../services/storage_service.dart';
import '../services/websocket_client_service.dart';

class AppState extends ChangeNotifier {
  final StorageService storageService;
  final BonsoirDiscoveryService discoveryService;
  final LocalBatteryService localBatteryService;
  final NotificationService notificationService;
  final WebSocketClientService wsService;

  StreamSubscription? _wsStreamSubscription;

  // Connection info
  String hostName = 'Windows Host';
  String? hostIp;
  int hostPort = 8765;
  String? pin;

  ConnectionStatus connectionStatus = ConnectionStatus.disconnected;

  // Real-time telemetry & states
  TelemetryModel telemetry = TelemetryModel.empty;
  BatteryModel laptopBattery = BatteryModel.empty;
  LocalBatteryInfo phoneBattery = const LocalBatteryInfo();
  VolumeModel volume = const VolumeModel(level: 65, muted: false);
  final List<NotificationModel> notifications = [];
  MediaModel media = const MediaModel(
    title: 'No media playing',
    artist: '',
    album: '',
    source: '',
    isPlaying: false,
    position: Duration.zero,
    duration: Duration.zero,
  );

  AppState({
    required this.storageService,
    required this.discoveryService,
    required this.localBatteryService,
    required this.notificationService,
    required this.wsService,
  }) {
    _init();
  }

  void _init() {
    // Load persisted settings
    hostIp = storageService.host;
    hostPort = storageService.port;
    pin = storageService.pin;
    if (storageService.hostName != null && storageService.hostName!.isNotEmpty) {
      hostName = storageService.hostName!;
    }

    // Listen to local battery
    localBatteryService.batteryNotifier.addListener(() {
      phoneBattery = localBatteryService.batteryNotifier.value;
      notifyListeners();
    });

    // Listen to WS connection status
    wsService.statusNotifier.addListener(() {
      connectionStatus = wsService.statusNotifier.value;
      ScreenService.setKeepScreenOn(connectionStatus == ConnectionStatus.connected);
      notifyListeners();
    });

    // Listen to inbound WS messages
    _wsStreamSubscription = wsService.inboundStream.listen(_handleInboundMessage);

    // Auto-connect if credentials exist
    if (hostIp != null && pin != null && pin!.isNotEmpty) {
      connect(hostIp!, hostPort, pin!, hostName);
    }
  }

  void _handleInboundMessage(Map<String, dynamic> json) {
    final type = json['type'] as String?;
    if (type == null) return;

    switch (type) {
      case 'telemetry':
        telemetry = TelemetryModel.fromJson(json);
        notifyListeners();
        break;

      case 'battery':
        laptopBattery = BatteryModel.fromJson(json);
        notifyListeners();
        break;

      case 'volume':
        volume = VolumeModel.fromJson(json);
        notifyListeners();
        break;

      case 'notification':
        final notif = NotificationModel.fromJson(json);
        notifications.insert(0, notif);
        notificationService.showNotification(
          id: notif.id,
          app: notif.app,
          title: notif.title,
          body: notif.body,
        );
        notifyListeners();
        break;

      case 'media':
        final title = (json['title'] as String?)?.trim();
        media = media.copyWith(
          title: (title != null && title.isNotEmpty) ? title : 'No media playing',
          isPlaying: json['isPlaying'] as bool? ?? false,
        );
        notifyListeners();
        break;
    }
  }

  void handleLifecycleChange(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      wsService.setMode('full');
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      wsService.setMode('notif_only');
    }
  }

  void connect(String host, int port, String pinCode, [String? name]) {
    hostIp = host;
    hostPort = port;
    pin = pinCode;
    if (name != null && name.isNotEmpty) {
      hostName = name;
    }

    storageService.saveConnectionInfo(
      host: host,
      port: port,
      pin: pinCode,
      hostName: hostName,
    );

    wsService.connect(host: host, port: port, pin: pinCode);
    notifyListeners();
  }

  void disconnect() {
    wsService.disconnect();
    notifyListeners();
  }

  void stepVolume(int delta) {
    final newLevel = (volume.level + delta).clamp(0, 100);
    volume = volume.copyWith(level: newLevel);
    wsService.setVolume(newLevel);
    notifyListeners();
  }

  void toggleMute() {
    final newMute = !volume.muted;
    volume = volume.copyWith(muted: newMute);
    wsService.setMute(newMute);
    notifyListeners();
  }

  void mediaControl(String action) {
    if (action == 'play_pause') {
      media = media.copyWith(isPlaying: !media.isPlaying);
    }
    wsService.mediaControl(action);
    notifyListeners();
  }

  void dismissNotification(int id) {
    notifications.removeWhere((n) => n.id == id);
    notifyListeners();
  }

  void clearAllNotifications() {
    notifications.clear();
    notifyListeners();
  }

  @override
  void dispose() {
    ScreenService.setKeepScreenOn(false);
    _wsStreamSubscription?.cancel();
    super.dispose();
  }
}
