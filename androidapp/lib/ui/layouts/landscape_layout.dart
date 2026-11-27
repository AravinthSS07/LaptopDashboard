import 'package:flutter/material.dart';

import '../../state/app_state.dart';
import '../widgets/media_volume_card.dart';
import '../widgets/notifications_card.dart';
import '../widgets/power_battery_card.dart';
import '../widgets/status_ribbon.dart';
import '../widgets/telemetry_grid.dart';

class LandscapeLayout extends StatelessWidget {
  final AppState appState;

  const LandscapeLayout({super.key, required this.appState});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
        child: Column(
          children: [
            // Top Ribbon
            StatusRibbon(appState: appState),
            const SizedBox(height: 8),

            // 3-Column Desk Dock Split (flex: 5, flex: 3, flex: 4)
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Column 1 (5/12): 2×2 Telemetry Grid (44px readouts, 6px progress bars)
                  Expanded(
                    flex: 5,
                    child: TelemetryGrid(
                      telemetry: appState.telemetry,
                      isLandscape: true,
                    ),
                  ),
                  const SizedBox(width: 12),

                  // Column 2 (3/12): Power & Battery stacked above Notifications
                  Expanded(
                    flex: 3,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        PowerBatteryCard(
                          laptopBattery: appState.laptopBattery,
                          phoneBattery: appState.phoneBattery,
                        ),
                        const SizedBox(height: 10),
                        Expanded(
                          child: NotificationsCard(
                            notifications: appState.notifications,
                            onClearAll: appState.clearAllNotifications,
                            onDismiss: appState.dismissNotification,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),

                  // Column 3 (4/12): Expanded Media & Volume Hub
                  Expanded(
                    flex: 4,
                    child: Center(
                      child: SingleChildScrollView(
                        child: MediaVolumeCard(
                          media: appState.media,
                          volume: appState.volume,
                          onPlayPause: () => appState.mediaControl('play_pause'),
                          onNext: () => appState.mediaControl('next'),
                          onPrev: () => appState.mediaControl('prev'),
                          onStepVolume: appState.stepVolume,
                          onToggleMute: appState.toggleMute,
                          isLandscape: true,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
