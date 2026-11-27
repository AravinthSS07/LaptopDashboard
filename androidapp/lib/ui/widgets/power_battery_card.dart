import 'package:flutter/material.dart';

import '../../models/battery_model.dart';
import '../../services/local_battery_service.dart';
import '../../theme/tonal_theme.dart';

class PowerBatteryCard extends StatelessWidget {
  final BatteryModel laptopBattery;
  final LocalBatteryInfo phoneBattery;

  const PowerBatteryCard({
    super.key,
    required this.laptopBattery,
    required this.phoneBattery,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 10.0),
      decoration: BoxDecoration(
        color: TonalTheme.surfaceContainer,
        borderRadius: BorderRadius.circular(TonalTheme.radiusMetricCard),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Row 1: Laptop Battery
          _buildLaptopBatteryRow(),

          // Subtle Divider
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8.0),
            child: Container(
              height: 1,
              color: TonalTheme.outlineVariant.withValues(alpha: 0.3),
            ),
          ),

          // Row 2: Phone Battery
          _buildPhoneBatteryRow(),
        ],
      ),
    );
  }

  Widget _buildLaptopBatteryRow() {
    final hasBattery = laptopBattery.isPresent;
    final percent = laptopBattery.percent ?? 0;
    final progress = (percent / 100.0).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              laptopBattery.isCharging
                  ? Icons.battery_charging_full
                  : Icons.laptop_mac,
              color: TonalTheme.tertiary,
              size: 18,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'LAPTOP BATTERY',
                    style: TextStyle(
                      color: TonalTheme.tertiary,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    hasBattery ? laptopBattery.status : 'A/C Connected',
                    style: const TextStyle(
                      color: TonalTheme.onSurfaceVariant,
                      fontSize: 11,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              hasBattery ? '$percent%' : 'N/A',
              style: const TextStyle(
                color: TonalTheme.onSurface,
                fontSize: 15,
                fontWeight: FontWeight.w700,
                fontFeatures: TonalTheme.tabularFigures,
              ),
            ),
          ],
        ),
        if (hasBattery) ...[
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: SizedBox(
              height: 4,
              child: LinearProgressIndicator(
                value: progress,
                backgroundColor: TonalTheme.surfaceContainerHighest,
                valueColor: const AlwaysStoppedAnimation<Color>(TonalTheme.tertiary),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildPhoneBatteryRow() {
    final percent = phoneBattery.level;
    final progress = (percent / 100.0).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              phoneBattery.isCharging
                  ? Icons.battery_charging_full
                  : Icons.smartphone,
              color: TonalTheme.secondary,
              size: 18,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'PHONE BATTERY',
                    style: TextStyle(
                      color: TonalTheme.secondary,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    'Wireless Link • ${phoneBattery.stateDescription}',
                    style: const TextStyle(
                      color: TonalTheme.onSurfaceVariant,
                      fontSize: 11,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '$percent%',
              style: const TextStyle(
                color: TonalTheme.onSurface,
                fontSize: 15,
                fontWeight: FontWeight.w700,
                fontFeatures: TonalTheme.tabularFigures,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: SizedBox(
            height: 4,
            child: LinearProgressIndicator(
              value: progress,
              backgroundColor: TonalTheme.surfaceContainerHighest,
              valueColor: const AlwaysStoppedAnimation<Color>(TonalTheme.secondary),
            ),
          ),
        ),
      ],
    );
  }
}
