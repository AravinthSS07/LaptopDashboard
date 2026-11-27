import 'package:flutter/material.dart';

import '../../state/app_state.dart';
import '../widgets/media_volume_card.dart';
import '../widgets/notifications_card.dart';
import '../widgets/power_battery_card.dart';
import '../widgets/status_ribbon.dart';
import '../widgets/telemetry_grid.dart';

class PortraitLayout extends StatelessWidget {
  final AppState appState;

  const PortraitLayout({super.key, required this.appState});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12.0),
        child: LayoutBuilder(
          builder: (context, constraints) {
            const minHeightForZeroScroll = 680.0;
            final isTight = constraints.maxHeight < minHeightForZeroScroll;

            if (isTight) {
              return SingleChildScrollView(
                child: Column(
                  children: [
                    StatusRibbon(appState: appState),
                    const SizedBox(height: 4),
                    SizedBox(
                      height: 165,
                      child: TelemetryGrid(
                        telemetry: appState.telemetry,
                        isLandscape: false,
                      ),
                    ),
                    const SizedBox(height: 8),
                    PowerBatteryCard(
                      laptopBattery: appState.laptopBattery,
                      phoneBattery: appState.phoneBattery,
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 190,
                      child: NotificationsCard(
                        notifications: appState.notifications,
                        onClearAll: appState.clearAllNotifications,
                        onDismiss: appState.dismissNotification,
                      ),
                    ),
                    const SizedBox(height: 8),
                    MediaVolumeCard(
                      media: appState.media,
                      volume: appState.volume,
                      onPlayPause: () => appState.mediaControl('play_pause'),
                      onNext: () => appState.mediaControl('next'),
                      onPrev: () => appState.mediaControl('prev'),
                      onStepVolume: appState.stepVolume,
                      onToggleMute: appState.toggleMute,
                      isLandscape: false,
                    ),
                    const SizedBox(height: 8),
                  ],
                ),
              );
            }

            return Column(
              children: [
                // Top Status Ribbon
                StatusRibbon(appState: appState),
                const SizedBox(height: 4),

                // 1. 2×2 Telemetry Grid (Compact height to preserve vertical space)
                SizedBox(
                  height: 165,
                  child: TelemetryGrid(
                    telemetry: appState.telemetry,
                    isLandscape: false,
                  ),
                ),
                const SizedBox(height: 8),

                // 2. Dual Power & Battery Card
                PowerBatteryCard(
                  laptopBattery: appState.laptopBattery,
                  phoneBattery: appState.phoneBattery,
                ),
                const SizedBox(height: 8),

                // 3. Notifications Card (Expanded - zero scroll on root, internal list scroll)
                Expanded(
                  child: NotificationsCard(
                    notifications: appState.notifications,
                    onClearAll: appState.clearAllNotifications,
                    onDismiss: appState.dismissNotification,
                  ),
                ),
                const SizedBox(height: 8),

                // 4. Media & Volume Controller Card
                MediaVolumeCard(
                  media: appState.media,
                  volume: appState.volume,
                  onPlayPause: () => appState.mediaControl('play_pause'),
                  onNext: () => appState.mediaControl('next'),
                  onPrev: () => appState.mediaControl('prev'),
                  onStepVolume: appState.stepVolume,
                  onToggleMute: appState.toggleMute,
                  isLandscape: false,
                ),
                const SizedBox(height: 8),
              ],
            );
          },
        ),
      ),
    );
  }
}
