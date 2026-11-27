import 'dart:async';
import 'package:flutter/material.dart';

import '../../services/websocket_client_service.dart';
import '../../state/app_state.dart';
import '../../theme/tonal_theme.dart';
import 'pairing_sheet.dart';

class StatusRibbon extends StatefulWidget {
  final AppState appState;

  const StatusRibbon({super.key, required this.appState});

  @override
  State<StatusRibbon> createState() => _StatusRibbonState();
}

class _StatusRibbonState extends State<StatusRibbon>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;
  Timer? _clockTimer;
  DateTime _currentTime = DateTime.now();

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 0.35, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() {
          _currentTime = DateTime.now();
        });
      }
    });
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _clockTimer?.cancel();
    super.dispose();
  }

  String _formatTime(DateTime time) {
    final hour12 = time.hour % 12 == 0 ? 12 : time.hour % 12;
    final h = hour12.toString().padLeft(2, '0');
    final m = time.minute.toString().padLeft(2, '0');
    final s = time.second.toString().padLeft(2, '0');
    final period = time.hour >= 12 ? 'PM' : 'AM';
    return '$h:$m:$s $period';
  }

  String _formatDate(DateTime time) {
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    final dayStr = days[time.weekday - 1];
    final monthStr = months[time.month - 1];
    return '$dayStr, $monthStr ${time.day}';
  }

  void _openPairingSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: TonalTheme.surfaceContainer,
      builder: (ctx) => PairingSheet(appState: widget.appState),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isConnected =
        widget.appState.connectionStatus == ConnectionStatus.connected;
    final isConnecting =
        widget.appState.connectionStatus == ConnectionStatus.connecting;

    final dotColor = isConnected
        ? TonalTheme.tertiary
        : isConnecting
            ? TonalTheme.primaryContainer
            : TonalTheme.outline;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Left Pill: Connection & Host Name
          Flexible(
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: _openPairingSheet,
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 6.0),
                  decoration: BoxDecoration(
                    color: TonalTheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedBuilder(
                        animation: _pulseAnimation,
                        builder: (context, child) {
                          return Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: dotColor.withValues(
                                alpha: isConnected ? _pulseAnimation.value : 0.8,
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          isConnected
                              ? widget.appState.hostName
                              : isConnecting
                                  ? 'Connecting...'
                                  : 'Tap to Connect',
                          style: const TextStyle(
                            color: TonalTheme.onSurface,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.arrow_drop_down,
                        size: 18,
                        color: TonalTheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),

          // Right: Digital Clock & Date
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _formatTime(_currentTime),
                style: const TextStyle(
                  color: TonalTheme.primary,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  fontFeatures: TonalTheme.tabularFigures,
                  letterSpacing: 0.5,
                ),
              ),
              Text(
                _formatDate(_currentTime),
                style: const TextStyle(
                  color: TonalTheme.onSurfaceVariant,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
