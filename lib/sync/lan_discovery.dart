import 'dart:async';
import 'dart:math';

import 'package:bonsoir/bonsoir.dart';

/// Finds other phones running Tabkin on the same Wi-Fi via mDNS/DNS-SD, and
/// announces this phone's sync port so they can find it.
///
/// The announcement holds a random instance name and the port only, no
/// member or group ids. Whether a found phone shares a group shows only when
/// a sync is tried: the other phone refuses groups it is not part of.
class LanDiscovery {
  LanDiscovery({required this.onFound});

  static const serviceType = '_tabkin._tcp';

  /// Called when a phone is found or its address changes.
  final void Function(String address) onFound;

  final String _name = 'tabkin-${Random.secure().nextInt(1 << 32)}';
  final Map<String, String> _byName = {};
  BonsoirBroadcast? _broadcast;
  BonsoirDiscovery? _discovery;
  StreamSubscription<BonsoirDiscoveryEvent>? _events;

  /// `host:port` of Tabkin phones currently seen on the network.
  Iterable<String> get addresses => _byName.values;

  bool get running => _discovery != null;

  /// Announces [port] and starts looking for other phones.
  Future<void> start(int port) async {
    if (running) return;
    final broadcast = BonsoirBroadcast(
      printLogs: false,
      service: BonsoirService(name: _name, type: serviceType, port: port),
    );
    final discovery = BonsoirDiscovery(printLogs: false, type: serviceType);
    _broadcast = broadcast;
    _discovery = discovery;
    await broadcast.initialize();
    await broadcast.start();
    await discovery.initialize();
    _events = discovery.eventStream?.listen((event) {
      switch (event) {
        case BonsoirDiscoveryServiceFoundEvent(:final service):
          if (service.name != _name) {
            service.resolve(discovery.serviceResolver).ignore();
          }
        case BonsoirDiscoveryServiceResolvedEvent(:final service) ||
            BonsoirDiscoveryServiceUpdatedEvent(:final service):
          _resolved(service);
        case BonsoirDiscoveryServiceLostEvent(:final service):
          _byName.remove(service.name);
        default:
          break;
      }
    });
    await discovery.start();
  }

  void _resolved(BonsoirService service) {
    if (service.name == _name) return;
    final ipv4 = service.hostAddresses.where((a) => !a.contains(':'));
    if (ipv4.isEmpty) return;
    final address = '${ipv4.first}:${service.port}';
    if (_byName[service.name] == address) return;
    _byName[service.name] = address;
    onFound(address);
  }

  /// Stops announcing and looking. Found phones are forgotten.
  Future<void> stop() async {
    await _events?.cancel();
    _events = null;
    final broadcast = _broadcast;
    final discovery = _discovery;
    _broadcast = null;
    _discovery = null;
    _byName.clear();
    await discovery?.stop();
    await broadcast?.stop();
  }
}
