import 'dart:async';
import 'dart:convert';
import 'dart:io';

class DiscoveredHost {
  const DiscoveredHost({required this.ip, required this.name, required this.port});
  final String ip;
  final String name;
  final int port;
}

/// One broadcast scan; doesn't read or transmit pairing PINs.
Future<List<DiscoveredHost>> discoverHosts({
  Duration duration = const Duration(seconds: 3),
}) async {
  final results = <String, DiscoveredHost>{};
  final socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
  socket.broadcastEnabled = true;
  final subscription = socket.listen((event) {
    if (event != RawSocketEvent.read) return;
    Datagram? datagram;
    while ((datagram = socket.receive()) != null) {
      final packet = datagram!;
      try {
        final json = jsonDecode(utf8.decode(packet.data));
        if (json is! Map || json['type'] != 'as_gamepad_host' ||
            json['version'] != 1 || json['name'] is! String ||
            json['port'] != 8765) continue;
        final ip = packet.address.address;
        results[ip] = DiscoveredHost(
          ip: ip, name: (json['name'] as String).trim(), port: 8765);
      } catch (_) {
        // Other UDP traffic may reach the ephemeral reply port.
      }
    }
  });
  try {
    socket.send(utf8.encode('AS_GAMEPAD_DISCOVER_V1'),
        InternetAddress('255.255.255.255'), 8766);
    await Future<void>.delayed(duration);
    return results.values.toList()..sort((a, b) => a.name.compareTo(b.name));
  } finally {
    await subscription.cancel();
    socket.close();
  }
}
