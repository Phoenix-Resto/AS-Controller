import 'dart:async';
import 'dart:convert';
import 'dart:io';

class DiscoveredHost {
  const DiscoveredHost({required this.ip, required this.name, required this.port});
  final String ip;
  final String name;
  final int port;
}

/// A cancelable UDP discovery scan. Cancel closes its timer and socket
/// immediately, including when the owning widget is removed during a test.
class HostDiscoveryScan {
  HostDiscoveryScan({this.duration = const Duration(seconds: 3)});
  final Duration duration;
  RawDatagramSocket? _socket;
  StreamSubscription<RawSocketEvent>? _subscription;
  Timer? _timer;
  Completer<void>? _completed;
  bool _cancelled = false;

  Future<List<DiscoveredHost>> run() async {
    if (_cancelled) { return []; }
    final results = <String, DiscoveredHost>{};
    try {
      final socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      if (_cancelled) {
        socket.close();
        return [];
      }
      _socket = socket;
      socket.broadcastEnabled = true;
      _subscription = socket.listen((event) {
        if (event != RawSocketEvent.read) { return; }
        Datagram? datagram;
        while ((datagram = socket.receive()) != null) {
          final packet = datagram!;
          try {
            final json = jsonDecode(utf8.decode(packet.data));
            if (json is! Map || json['type'] != 'as_gamepad_host' ||
                json['version'] != 1 || json['name'] is! String ||
                json['port'] != 8765) {
              continue;
            }
            final ip = packet.address.address;
            results[ip] = DiscoveredHost(
              ip: ip, name: (json['name'] as String).trim(), port: 8765);
          } catch (_) {
            // Ignore packets unrelated to host discovery.
          }
        }
      });
      _completed = Completer<void>();
      if (_cancelled) {
        return [];
      }
      socket.send(utf8.encode('AS_GAMEPAD_DISCOVER_V1'),
          InternetAddress('255.255.255.255'), 8766);
      _timer = Timer(duration, () {
        if (!(_completed?.isCompleted ?? true)) { _completed!.complete(); }
      });
      await _completed!.future;
      if (_cancelled) { return []; }
      return results.values.toList()..sort((a, b) => a.name.compareTo(b.name));
    } finally {
      cancel();
      await _subscription?.cancel();
    }
  }

  void cancel() {
    _cancelled = true;
    _timer?.cancel();
    _timer = null;
    _socket?.close();
    _socket = null;
    if (_completed != null && !_completed!.isCompleted) {
      _completed!.complete();
    }
  }
}

/// Convenience API for callers that do not need cancellation.
Future<List<DiscoveredHost>> discoverHosts({
  Duration duration = const Duration(seconds: 3),
}) => HostDiscoveryScan(duration: duration).run();
