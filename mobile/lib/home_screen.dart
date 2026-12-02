import 'package:flutter/material.dart';
import 'app_surface.dart';
import 'host_discovery.dart';

/// UI-only device state. Connection/discovery continue to be owned by the host controller.
class HomeDevice {
  const HomeDevice({required this.ip, required this.name,
    this.connected = false, this.online = false});
  final String ip;
  final String name;
  final bool connected;
  final bool online;
}

class GamepadHomeScreen extends StatelessWidget {
  const GamepadHomeScreen({super.key, required this.onGamepad,
    required this.saved, required this.available, required this.scanning,
    required this.onScan, required this.onManual,
    required this.onSelectSaved, required this.onSelectAvailable,
    this.status, this.appTitle = 'AS Gamepad', this.gamepadLabel = 'Gamepad',
    this.gamepadWidthFactor = .56, this.leftFlex = 4, this.rightFlex = 6,
    this.gamepadRadius = 24, this.contentPadding = const EdgeInsets.all(16)});

  final VoidCallback onGamepad;
  final List<HomeDevice> saved;
  final List<DiscoveredHost> available;
  final bool scanning;
  final VoidCallback? onScan;
  final VoidCallback onManual;
  final ValueChanged<HomeDevice> onSelectSaved;
  final ValueChanged<DiscoveredHost> onSelectAvailable;
  final String? status;
  final String appTitle, gamepadLabel;
  final double gamepadWidthFactor;
  final int leftFlex, rightFlex;
  final double gamepadRadius;
  final EdgeInsetsGeometry contentPadding;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final shownAvailable = available.where(
      (host) => !saved.any((paired) => paired.ip == host.ip)).toList();
    return SafeArea(child: Padding(
      padding: contentPadding,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(appTitle, style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 12),
          Expanded(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: leftFlex, child: Center(child: FractionallySizedBox(
                widthFactor: gamepadWidthFactor,
                child: AspectRatio(aspectRatio: 1.15,
                  child: AppSurface(key: const Key('gamepad-entry'),
                    color: scheme.primaryContainer,
                    radius: BorderRadius.circular(gamepadRadius),
                    onTap: onGamepad,
                    child: Column(mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Flexible(child: FittedBox(child: Icon(Icons.sports_esports,
                          color: scheme.onPrimaryContainer, size: 46))),
                        const SizedBox(height: 5),
                        Flexible(child: FittedBox(child: Text(gamepadLabel,
                          style: Theme.of(context).textTheme.titleLarge,
                          maxLines: 1))),
                      ]),
                  ),
                ),
              ))),
              const SizedBox(width: 12),
              Expanded(flex: rightFlex,
                child: AppSurface(padding: const EdgeInsets.all(12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(children: [
                        Expanded(child: Text('Devices',
                          style: Theme.of(context).textTheme.titleLarge)),
                        IconButton(key: const Key('scan-hosts'),
                          tooltip: 'Scan again', onPressed: onScan,
                          icon: const Icon(Icons.refresh)),
                        IconButton(key: const Key('manual-connect'),
                          tooltip: 'Manual connection', onPressed: onManual,
                          icon: const Icon(Icons.add_link)),
                      ]),
                      Expanded(child: ListView(children: [
                        if (saved.isNotEmpty) ...[
                          Text('Paired', style: Theme.of(context).textTheme.titleSmall),
                          for (final device in saved)
                            _deviceTile(context, device.name,
                              device.connected ? 'Connected' :
                                device.online ? 'Available' : 'Saved',
                              key: Key('saved-${device.ip}'),
                              connected: device.connected,
                              onTap: () => onSelectSaved(device)),
                          const Divider(),
                        ],
                        Row(children: [
                          Expanded(child: Text(scanning ? 'Searching for devices…' :
                            'Available devices',
                            style: Theme.of(context).textTheme.titleSmall)),
                          if (scanning) const SizedBox.square(dimension: 16,
                            child: CircularProgressIndicator(strokeWidth: 2)),
                        ]),
                        for (final host in shownAvailable)
                          _deviceTile(context, host.name, 'Online',
                            key: Key('available-${host.ip}'),
                            onTap: () => onSelectAvailable(host)),
                        if (!scanning && shownAvailable.isEmpty)
                          Padding(padding: const EdgeInsets.symmetric(vertical: 10),
                            child: Text('No new hosts found',
                              style: Theme.of(context).textTheme.bodySmall)),
                        if (status != null && status!.isNotEmpty)
                          Text(status!, style: Theme.of(context).textTheme.bodySmall),
                      ])),
                    ]),
                )),
            ])),
        ]),
    ));
  }

  Widget _deviceTile(BuildContext context, String title, String detail, {
    required Key key, required VoidCallback onTap, bool connected = false,
  }) => ListTile(key: key, dense: true,
    leading: Icon(connected ? Icons.check_circle : Icons.computer,
      color: connected ? Theme.of(context).colorScheme.primary : null),
    title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
    subtitle: Text(detail), trailing: const Icon(Icons.chevron_right),
    onTap: onTap);
}
