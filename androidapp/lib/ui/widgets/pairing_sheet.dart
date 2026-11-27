import 'package:flutter/material.dart';

import '../../services/bonsoir_discovery_service.dart';
import '../../services/websocket_client_service.dart';
import '../../state/app_state.dart';
import '../../theme/tonal_theme.dart';

class PairingSheet extends StatefulWidget {
  final AppState appState;

  const PairingSheet({super.key, required this.appState});

  @override
  State<PairingSheet> createState() => _PairingSheetState();
}

class _PairingSheetState extends State<PairingSheet> {
  final _pinController = TextEditingController();
  final _ipController = TextEditingController();
  final _portController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _pinController.text = widget.appState.pin ?? '';
    _ipController.text = widget.appState.hostIp ?? '';
    _portController.text = widget.appState.hostPort.toString();

    // Start discovery when sheet opens
    widget.appState.discoveryService.startDiscovery();
  }

  @override
  void dispose() {
    _pinController.dispose();
    _ipController.dispose();
    _portController.dispose();
    super.dispose();
  }

  void _connect(String host, int port, String pin, [String? name]) {
    widget.appState.connect(host, port, pin, name);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final isConnected =
        widget.appState.connectionStatus == ConnectionStatus.connected;

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Host Pairing & Discovery',
                  style: TextStyle(
                    color: TonalTheme.onSurface,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: TonalTheme.onSurfaceVariant),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 12),

            if (isConnected) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: TonalTheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.check_circle, color: TonalTheme.tertiary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Connected to ${widget.appState.hostName}',
                            style: const TextStyle(
                              color: TonalTheme.onSurface,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            '${widget.appState.hostIp}:${widget.appState.hostPort}',
                            style: const TextStyle(
                              color: TonalTheme.onSurfaceVariant,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: TonalTheme.error,
                      ),
                      onPressed: () {
                        widget.appState.disconnect();
                        setState(() {});
                      },
                      child: const Text('Disconnect'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            ValueListenableBuilder<String?>(
              valueListenable: widget.appState.wsService.errorNotifier,
              builder: (context, errorMsg, child) {
                if (errorMsg == null) return const SizedBox.shrink();
                final scheme = Theme.of(context).colorScheme;
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: scheme.errorContainer,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.error_outline, color: scheme.onErrorContainer, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          errorMsg,
                          style: TextStyle(
                            color: scheme.onErrorContainer,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),

            // Discovered Hosts List
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Discovered Windows Agents',
                  style: TextStyle(
                    color: TonalTheme.onSurfaceVariant,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                ValueListenableBuilder<bool>(
                  valueListenable: widget.appState.discoveryService.isSearching,
                  builder: (context, searching, child) {
                    if (searching) {
                      return const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: TonalTheme.primaryContainer,
                        ),
                      );
                    }
                    return TextButton(
                      onPressed: () => widget.appState.discoveryService.startDiscovery(),
                      child: const Text('Rescan', style: TextStyle(fontSize: 12)),
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: 8),

            ValueListenableBuilder<List<DiscoveredHost>>(
              valueListenable: widget.appState.discoveryService.discoveredHosts,
              builder: (context, hosts, child) {
                if (hosts.isEmpty) {
                  return Container(
                    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                    decoration: BoxDecoration(
                      color: TonalTheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.wifi_find, size: 20, color: TonalTheme.outline),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Searching local network for _laptopmon._tcp...',
                            style: TextStyle(
                              color: TonalTheme.onSurfaceVariant,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }

                return Column(
                  children: hosts.map((host) {
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: TonalTheme.surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.laptop_windows, color: TonalTheme.primaryContainer),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  host.name,
                                  style: const TextStyle(
                                    color: TonalTheme.onSurface,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                  ),
                                ),
                                Text(
                                  '${host.host}:${host.port}',
                                  style: const TextStyle(
                                    color: TonalTheme.onSurfaceVariant,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: TonalTheme.primaryContainer,
                              foregroundColor: TonalTheme.onPrimaryContainer,
                              shape: const StadiumBorder(),
                              elevation: 0,
                            ),
                            onPressed: () {
                              _ipController.text = host.host;
                              _portController.text = host.port.toString();
                              final pin = _pinController.text.trim();
                              if (pin.length >= 4) {
                                _connect(
                                  host.host,
                                  host.port,
                                  pin,
                                  host.name,
                                );
                              } else {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Please enter the 6-digit PIN from your laptop tray icon first.'),
                                    duration: Duration(seconds: 3),
                                  ),
                                );
                              }
                            },
                            child: const Text('Pair'),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                );
              },
            ),

            const SizedBox(height: 16),

            // PIN Input Section
            const Text(
              '6-Digit Security PIN',
              style: TextStyle(
                color: TonalTheme.onSurfaceVariant,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _pinController,
              keyboardType: TextInputType.number,
              maxLength: 6,
              style: const TextStyle(
                color: TonalTheme.onSurface,
                fontSize: 18,
                letterSpacing: 4,
                fontFeatures: TonalTheme.tabularFigures,
              ),
              decoration: InputDecoration(
                filled: true,
                fillColor: TonalTheme.surfaceContainerHigh,
                hintText: 'e.g. 123456',
                hintStyle: const TextStyle(
                  color: TonalTheme.outline,
                  letterSpacing: 1,
                  fontSize: 14,
                ),
                counterText: '',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
                prefixIcon: const Icon(Icons.key, color: TonalTheme.primaryContainer),
              ),
            ),

            const SizedBox(height: 16),

            // Manual Connection Fallback
            ExpansionTile(
              title: const Text(
                'Manual Host Configuration',
                style: TextStyle(
                  color: TonalTheme.onSurfaceVariant,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
              tilePadding: EdgeInsets.zero,
              children: [
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: TextField(
                        controller: _ipController,
                        style: const TextStyle(color: TonalTheme.onSurface, fontSize: 14),
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: TonalTheme.surfaceContainerHigh,
                          hintText: '192.168.x.x',
                          hintStyle: const TextStyle(color: TonalTheme.outline),
                          labelText: 'Host IP',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: _portController,
                        keyboardType: TextInputType.number,
                        style: const TextStyle(color: TonalTheme.onSurface, fontSize: 14),
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: TonalTheme.surfaceContainerHigh,
                          hintText: '8765',
                          hintStyle: const TextStyle(color: TonalTheme.outline),
                          labelText: 'Port',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: TonalTheme.primaryContainer,
                      foregroundColor: TonalTheme.onPrimaryContainer,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      elevation: 0,
                    ),
                    onPressed: () {
                      final host = _ipController.text.trim();
                      final port = int.tryParse(_portController.text.trim()) ?? 8765;
                      final pin = _pinController.text.trim();
                      if (host.isNotEmpty && pin.isNotEmpty) {
                        _connect(host, port, pin);
                      }
                    },
                    child: const Text('Connect Manually', style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
