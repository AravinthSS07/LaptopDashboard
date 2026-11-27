import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:androidapp/main.dart';
import 'package:androidapp/models/notification_model.dart';
import 'package:androidapp/services/bonsoir_discovery_service.dart';
import 'package:androidapp/services/local_battery_service.dart';
import 'package:androidapp/services/notification_service.dart';
import 'package:androidapp/services/storage_service.dart';
import 'package:androidapp/services/websocket_client_service.dart';
import 'package:androidapp/state/app_state.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Portrait Layout renders zero-scroll telemetry and cards',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(() => tester.view.resetPhysicalSize());

    final storage = await StorageService.init();
    final discovery = BonsoirDiscoveryService();
    final localBattery = LocalBatteryService();
    final notifications = NotificationService();
    final ws = WebSocketClientService();

    final appState = AppState(
      storageService: storage,
      discoveryService: discovery,
      localBatteryService: localBattery,
      notificationService: notifications,
      wsService: ws,
    );

    await tester.pumpWidget(LaptopMonitorApp(appState: appState));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('CPU USAGE'), findsOneWidget);
    expect(find.text('GPU USAGE'), findsOneWidget);
    expect(find.text('RAM USAGE'), findsOneWidget);
    expect(find.text('DISK USAGE'), findsOneWidget);
    expect(find.text('LAPTOP BATTERY'), findsOneWidget);
    expect(find.text('PHONE BATTERY'), findsOneWidget);
    expect(find.text('Notifications'), findsOneWidget);
    expect(find.text('No new notifications'), findsOneWidget);
    expect(find.text('No media playing'), findsOneWidget);
    expect(find.text('Spotify Host'), findsNothing);
    expect(find.text('Starboy (feat. Daft Punk)'), findsNothing);
  });

  testWidgets('Portrait Layout with active notifications on compact height (no RenderFlex overflow)',
      (WidgetTester tester) async {
    // 576dp height - previously triggered the 33px overflow
    tester.view.physicalSize = const Size(1080, 576 * 2.75);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(() => tester.view.resetPhysicalSize());

    final storage = await StorageService.init();
    final discovery = BonsoirDiscoveryService();
    final localBattery = LocalBatteryService();
    final notifications = NotificationService();
    final ws = WebSocketClientService();

    final appState = AppState(
      storageService: storage,
      discoveryService: discovery,
      localBatteryService: localBattery,
      notificationService: notifications,
      wsService: ws,
    );

    appState.notifications.add(NotificationModel(
      id: 1,
      app: 'Microsoft Visual Studio Code Insider',
      title: 'Build finished with 0 errors',
      body: 'Compilation completed successfully in 1.2s across all workspace targets.',
      timestamp: DateTime.now(),
    ));

    await tester.pumpWidget(LaptopMonitorApp(appState: appState));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Clear All'), findsOneWidget);
    expect(find.text('Build finished with 0 errors'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Landscape Layout renders 3-column desk dock split',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(2400, 1080);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final storage = await StorageService.init();
    final discovery = BonsoirDiscoveryService();
    final localBattery = LocalBatteryService();
    final notifications = NotificationService();
    final ws = WebSocketClientService();

    final appState = AppState(
      storageService: storage,
      discoveryService: discovery,
      localBatteryService: localBattery,
      notificationService: notifications,
      wsService: ws,
    );

    await tester.pumpWidget(LaptopMonitorApp(appState: appState));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('CPU USAGE'), findsOneWidget);
    expect(find.text('GPU USAGE'), findsOneWidget);
    expect(find.text('RAM USAGE'), findsOneWidget);
    expect(find.text('DISK USAGE'), findsOneWidget);
    expect(find.text('LAPTOP BATTERY'), findsOneWidget);
    expect(find.text('PHONE BATTERY'), findsOneWidget);
  });
}
