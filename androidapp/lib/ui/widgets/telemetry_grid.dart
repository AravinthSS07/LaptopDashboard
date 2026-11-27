import 'package:flutter/material.dart';

import '../../models/telemetry_model.dart';
import '../../theme/tonal_theme.dart';

class TelemetryGrid extends StatelessWidget {
  final TelemetryModel telemetry;
  final bool isLandscape;

  const TelemetryGrid({
    super.key,
    required this.telemetry,
    this.isLandscape = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: Row(
            children: [
              Expanded(
                child: _MetricCard(
                  label: 'CPU USAGE',
                  value: telemetry.cpu,
                  temp: telemetry.cpuTemp,
                  accentColor: TonalTheme.primaryContainer,
                  isLandscape: isLandscape,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MetricCard(
                  label: 'GPU USAGE',
                  value: telemetry.gpu?.toDouble(),
                  temp: telemetry.gpuTemp?.toDouble(),
                  accentColor: TonalTheme.secondary,
                  isLandscape: isLandscape,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: Row(
            children: [
              Expanded(
                child: _MetricCard(
                  label: 'RAM USAGE',
                  value: telemetry.ram,
                  temp: null,
                  accentColor: TonalTheme.tertiary,
                  isLandscape: isLandscape,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _MetricCard(
                  label: 'DISK USAGE',
                  value: telemetry.disk,
                  temp: null,
                  accentColor: TonalTheme.primary,
                  isLandscape: isLandscape,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  final String label;
  final double? value;
  final double? temp;
  final Color accentColor;
  final bool isLandscape;

  const _MetricCard({
    required this.label,
    required this.value,
    required this.temp,
    required this.accentColor,
    required this.isLandscape,
  });

  @override
  Widget build(BuildContext context) {
    final double displayVal = value ?? 0.0;
    final double progress = (displayVal / 100.0).clamp(0.0, 1.0);
    final String tempText = temp != null ? '${temp!.round()}°C • ' : '';

    final double readoutFontSize = isLandscape ? 44.0 : 28.0;
    final double barHeight = isLandscape ? 6.0 : 4.0;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isLandscape ? 16.0 : 10.0,
        vertical: isLandscape ? 16.0 : 8.0,
      ),
      decoration: BoxDecoration(
        color: TonalTheme.surfaceContainer,
        borderRadius: BorderRadius.circular(TonalTheme.radiusMetricCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Top Row: Metric Label & Live Temp
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: accentColor,
                    fontSize: isLandscape ? 12.0 : 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Text(
                '$tempText/ 100%',
                style: TextStyle(
                  color: TonalTheme.outline,
                  fontSize: isLandscape ? 11.0 : 10.0,
                  fontWeight: FontWeight.w500,
                  fontFeatures: TonalTheme.tabularFigures,
                ),
              ),
            ],
          ),

          // Center: Large Tabular Percentage
          FittedBox(
            alignment: Alignment.centerLeft,
            fit: BoxFit.scaleDown,
            child: Text(
              value != null ? '${displayVal.toStringAsFixed(1)}%' : '--.-%',
              style: TextStyle(
                color: TonalTheme.onSurface,
                fontSize: readoutFontSize,
                fontWeight: FontWeight.w700,
                fontFeatures: TonalTheme.tabularFigures,
                letterSpacing: -0.5,
              ),
            ),
          ),

          // Bottom: Subtle Rounded Linear Progress Bar
          ClipRRect(
            borderRadius: BorderRadius.circular(barHeight / 2),
            child: SizedBox(
              height: barHeight,
              child: LinearProgressIndicator(
                value: progress,
                backgroundColor: TonalTheme.surfaceContainerHighest,
                valueColor: AlwaysStoppedAnimation<Color>(accentColor),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
