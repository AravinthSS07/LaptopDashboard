import 'dart:async';
import 'package:bonsoir/bonsoir.dart';
import 'package:flutter/foundation.dart';

class DiscoveredHost {
  final String name;
  final String host;
  final int port;

  const DiscoveredHost({
    required this.name,
    required this.host,
    required this.port,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DiscoveredHost &&
          runtimeType == other.runtimeType &&
          host == other.host &&
          port == other.port;

  @override
  int get hashCode => host.hashCode ^ port.hashCode;
}

class BonsoirDiscoveryService {
  static const String serviceType = '_laptopmon._tcp';

  BonsoirDiscovery? _discovery;
  StreamSubscription<BonsoirDiscoveryEvent>? _subscription;
  final ValueNotifier<List<DiscoveredHost>> discoveredHosts = ValueNotifier([]);
  final ValueNotifier<bool> isSearching = ValueNotifier(false);

  Future<void> startDiscovery() async {
    await stopDiscovery();

    try {
      isSearching.value = true;
      _discovery = BonsoirDiscovery(type: serviceType);
      await _discovery!.ready;

      _subscription = _discovery!.eventStream?.listen((event) {
        if (event.type == BonsoirDiscoveryEventType.discoveryServiceResolved && event.service != null) {
          final service = event.service!;
          String? resolvedHost;
          if (service is ResolvedBonsoirService) {
            resolvedHost = service.host;
          }
          final hostAddress = service.attributes['ip'] ??
              resolvedHost?.split('%').first ??
              service.name;
          final host = DiscoveredHost(
            name: service.name,
            host: hostAddress,
            port: service.port,
          );

          final currentList = List<DiscoveredHost>.from(discoveredHosts.value);
          if (!currentList.contains(host)) {
            currentList.add(host);
            discoveredHosts.value = currentList;
          }
        } else if (event.type == BonsoirDiscoveryEventType.discoveryServiceFound && event.service != null) {
          event.service!.resolve(_discovery!.serviceResolver);
        } else if (event.type == BonsoirDiscoveryEventType.discoveryServiceLost && event.service != null) {
          final lostName = event.service!.name;
          final currentList = List<DiscoveredHost>.from(discoveredHosts.value)
            ..removeWhere((h) => h.name == lostName);
          discoveredHosts.value = currentList;
        }
      });

      await _discovery!.start();
    } catch (e) {
      debugPrint('mDNS discovery error: $e');
      isSearching.value = false;
    }
  }

  Future<void> stopDiscovery() async {
    try {
      await _subscription?.cancel();
      _subscription = null;
      if (_discovery != null) {
        await _discovery!.stop();
        _discovery = null;
      }
    } catch (e) {
      debugPrint('mDNS stop discovery error: $e');
    } finally {
      isSearching.value = false;
    }
  }

  void dispose() {
    stopDiscovery();
    discoveredHosts.dispose();
    isSearching.dispose();
  }
}
