import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

enum ConnectionStatus {
  disconnected,
  connecting,
  connected,
}

class WebSocketClientService {
  WebSocketChannel? _channel;
  StreamSubscription? _subscription;
  Timer? _reconnectTimer;

  String? _host;
  int _port = 8765;
  String? _pin;
  bool _manualDisconnect = false;
  String _currentMode = 'full';

  final ValueNotifier<ConnectionStatus> statusNotifier =
      ValueNotifier(ConnectionStatus.disconnected);

  final StreamController<Map<String, dynamic>> _inboundController =
      StreamController<Map<String, dynamic>>.broadcast();

  Stream<Map<String, dynamic>> get inboundStream => _inboundController.stream;

  void connect({
    required String host,
    required int port,
    required String pin,
  }) {
    _manualDisconnect = false;
    _host = host;
    _port = port;
    _pin = pin;

    _reconnectTimer?.cancel();
    _reconnectTimer = null;

    _performConnect();
  }

  void _performConnect() {
    if (_host == null || _pin == null) return;
    _subscription?.cancel();
    _channel?.sink.close();

    statusNotifier.value = ConnectionStatus.connecting;

    try {
      final uri = Uri.parse('ws://$_host:$_port/?pin=$_pin');
      _channel = WebSocketChannel.connect(uri);

      _subscription = _channel!.stream.listen(
        (data) {
          if (statusNotifier.value != ConnectionStatus.connected) {
            statusNotifier.value = ConnectionStatus.connected;
            // Send initial mode on connection
            setMode(_currentMode);
          }

          if (data is String) {
            try {
              final json = jsonDecode(data) as Map<String, dynamic>;
              _inboundController.add(json);
            } catch (e) {
              debugPrint('Failed to parse incoming WS JSON: $e');
            }
          }
        },
        onError: (error) {
          debugPrint('WebSocket error: $error');
          _handleDisconnect();
        },
        onDone: () {
          debugPrint('WebSocket closed');
          _handleDisconnect();
        },
      );
    } catch (e) {
      debugPrint('WebSocket connection attempt failed: $e');
      _handleDisconnect();
    }
  }

  void _handleDisconnect() {
    _subscription?.cancel();
    _subscription = null;
    statusNotifier.value = ConnectionStatus.disconnected;

    if (!_manualDisconnect && _host != null && _pin != null) {
      _reconnectTimer?.cancel();
      _reconnectTimer = Timer(const Duration(seconds: 3), () {
        if (!_manualDisconnect && statusNotifier.value == ConnectionStatus.disconnected) {
          _performConnect();
        }
      });
    }
  }

  void disconnect() {
    _manualDisconnect = true;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _subscription?.cancel();
    _subscription = null;
    _channel?.sink.close();
    _channel = null;
    statusNotifier.value = ConnectionStatus.disconnected;
  }

  void setMode(String mode) {
    _currentMode = mode;
    _sendJson({'type': 'mode', 'value': mode});
  }

  void setVolume(int level) {
    _sendJson({'type': 'set_volume', 'level': level.clamp(0, 100)});
  }

  void setMute(bool muted) {
    _sendJson({'type': 'set_mute', 'muted': muted});
  }

  void mediaControl(String action) {
    _sendJson({'type': 'media_control', 'action': action});
  }

  void _sendJson(Map<String, dynamic> data) {
    if (statusNotifier.value == ConnectionStatus.connected && _channel != null) {
      try {
        _channel!.sink.add(jsonEncode(data));
      } catch (e) {
        debugPrint('Failed to send WS message: $e');
      }
    }
  }

  void dispose() {
    disconnect();
    statusNotifier.dispose();
    _inboundController.close();
  }
}
