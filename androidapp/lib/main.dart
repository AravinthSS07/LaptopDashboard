import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'services/bonsoir_discovery_service.dart';
import 'services/local_battery_service.dart';
import 'services/notification_service.dart';
import 'services/storage_service.dart';
import 'services/websocket_client_service.dart';
import 'state/app_state.dart';
import 'theme/tonal_theme.dart';
import 'ui/layouts/landscape_layout.dart';
import 'ui/layouts/portrait_layout.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Hide system status bar for a clean, full-screen dashboard experience
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  final storageService = await StorageService.init();
  final discoveryService = BonsoirDiscoveryService();
  final localBatteryService = LocalBatteryService();
  await localBatteryService.init();

  final notificationService = NotificationService();
  await notificationService.init();

  final wsService = WebSocketClientService();

  final appState = AppState(
    storageService: storageService,
    discoveryService: discoveryService,
    localBatteryService: localBatteryService,
    notificationService: notificationService,
    wsService: wsService,
  );

  runApp(LaptopMonitorApp(appState: appState));
}

class LaptopMonitorApp extends StatefulWidget {
  final AppState appState;

  const LaptopMonitorApp({super.key, required this.appState});

  @override
  State<LaptopMonitorApp> createState() => _LaptopMonitorAppState();
}

class _LaptopMonitorAppState extends State<LaptopMonitorApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    widget.appState.handleLifecycleChange(state);
    if (state == AppLifecycleState.resumed) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.appState,
      builder: (context, _) {
        return MaterialApp(
          title: 'Laptop Companion',
          debugShowCheckedModeBanner: false,
          theme: TonalTheme.darkTheme,
          home: Scaffold(
            backgroundColor: TonalTheme.surface,
            body: OrientationBuilder(
              builder: (context, orientation) {
                return LayoutBuilder(
                  builder: (context, constraints) {
                    final isLandscape = orientation == Orientation.landscape ||
                        constraints.maxWidth >= 600;
                    if (isLandscape) {
                      return LandscapeLayout(appState: widget.appState);
                    } else {
                      return PortraitLayout(appState: widget.appState);
                    }
                  },
                );
              },
            ),
          ),
        );
      },
    );
  }
}
