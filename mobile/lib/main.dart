import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'controller_canvas.dart';
import 'host_discovery.dart';

void main() => runApp(const AsGamepadApp());

class AsGamepadApp extends StatelessWidget {
  const AsGamepadApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'AS Gamepad',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF2563EB), brightness: Brightness.dark),
      useMaterial3: true,
    ),
    home: const ControllerPage(),
  );
}

class ControllerPage extends StatefulWidget {
  const ControllerPage({super.key});
  @override
  State<ControllerPage> createState() => _ControllerPageState();
}

class _ControllerPageState extends State<ControllerPage>
    with WidgetsBindingObserver {
  final ip = TextEditingController();
  final pin = TextEditingController();
  final deviceName = TextEditingController(text: 'Phone');
  WebSocket? socket;
  StreamSubscription<dynamic>? subscription;
  bool connected = false;
  bool connecting = false;
  bool editMode = false;
  bool workspaceOpen = false;
  bool menuOpen = false;
  bool scanning = false;
  String connectedHostName = '';
  List<DiscoveredHost> discovered = [];
  Timer? discoveryTimer;
  String message = 'Not connected';
  Map<String, String> mappings = {};
  List<dynamic> assignments = [];
  List<String> availableKeys = [];
  final Set<String> held = {};
  final List<CanvasControl> controls = initialControls();
  String? selectedId;
  int nextControlId = 1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _enterControllerDisplay();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _scanHosts();
    });
    discoveryTimer = Timer.periodic(const Duration(seconds: 12), (_) {
      if (mounted && !workspaceOpen && !connected && !connecting) _scanHosts();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) releaseAll();
  }

  Future<void> _enterControllerDisplay() async {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight,
    ]);
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  Future<void> _leaveControllerDisplay() async {
    // Landscape orientation is intentionally maintained on every AS Gamepad page.
  }

  Future<void> _scanHosts() async {
    if (scanning) return;
    setState(() => scanning = true);
    try {
      final found = await discoverHosts();
      if (mounted) setState(() => discovered = found);
    } catch (error) {
      if (mounted) setState(() => message = 'Discovery unavailable: $error');
    } finally {
      if (mounted) setState(() => scanning = false);
    }
  }

  void openWorkspace() {
    releaseAll();
    setState(() { workspaceOpen = true; menuOpen = false; editMode = false; });
  }

  void openHome() {
    releaseAll();
    setState(() { workspaceOpen = false; menuOpen = false; editMode = false; });
    _scanHosts();
  }

  Future<void> showConnectDialog({DiscoveredHost? host}) async {
    final target = TextEditingController(text: host?.ip ?? ip.text);
    final enteredPin = TextEditingController();
    final name = TextEditingController(text: deviceName.text);
    final submitted = await showDialog<bool>(context: context, builder: (ctx) =>
      AlertDialog(
        title: Text(host == null ? 'Manual connection' : 'Connect to ${host.name}'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: target, readOnly: host != null,
            decoration: const InputDecoration(labelText: 'Windows PC IP address')),
          TextField(controller: enteredPin, keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Pairing PIN')),
          TextField(controller: name,
            decoration: const InputDecoration(labelText: 'Phone name')),
        ])),
        actions: [
          if (workspaceOpen) TextButton(onPressed: () {
            Navigator.pop(ctx, false);
            openHome();
          }, child: const Text('Home')),
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Connect')),
        ],
      ),
    );
    if (submitted == true && mounted) {
      ip.text = target.text.trim();
      pin.text = enteredPin.text.trim();
      deviceName.text = name.text.trim();
      connectedHostName = host?.name ?? ip.text;
      await connect();
    }
    target.dispose();
    enteredPin.dispose();
    name.dispose();
  }

  void send(Map<String, Object?> payload) {
    if (socket?.readyState == WebSocket.open) {
      socket!.add(jsonEncode(payload));
    }
  }

  void releaseAll() {
    held.clear();
    send({'type': 'release_all'});
  }

  Future<void> connect() async {
    if (connecting) return;
    if (ip.text.trim().isEmpty || pin.text.trim().isEmpty) {
      setState(() => message = 'Enter the PC IPv4 address and pairing PIN');
      return;
    }
    await disconnect();
    setState(() { connecting = true; message = 'Connecting…'; });
    WebSocket? candidate;
    try {
      candidate = await WebSocket.connect(
        'ws://${ip.text.trim()}:8765',
      ).timeout(const Duration(seconds: 8));
      socket = candidate;
      subscription = candidate.listen((data) {
        try {
          final event = jsonDecode(data as String) as Map<String, dynamic>;
          if (!mounted) return;
          switch (event['type']) {
            case 'welcome':
              setState(() {
                connected = true;
                editMode = false;
                workspaceOpen = true;
                menuOpen = false;
                message = 'Connected';
                availableKeys = List<String>.from(event['keys'] as List);
              });
              _enterControllerDisplay();
            case 'state':
              setState(() {
                mappings = Map<String, String>.from(event['mappings'] as Map);
                assignments = List<dynamic>.from(event['assignments'] as List);
              });
            case 'error':
              setState(() => message = event['message']?.toString() ?? 'Host error');
          }
        } catch (_) {
          if (mounted) setState(() => message = 'Unexpected host message');
        }
      }, onError: (Object error) => markDisconnected('$error'),
          onDone: () => markDisconnected('Connection closed'));
      send({'type': 'hello', 'pin': pin.text.trim(),
        'name': deviceName.text.trim()});
    } catch (error) {
      await candidate?.close();
      if (mounted) setState(() => message = 'Could not connect: $error');
    } finally {
      if (mounted) setState(() => connecting = false);
    }
  }

  void markDisconnected(String reason) {
    held.clear();
    if (!mounted) return;
    setState(() {
      connected = false;
      socket = null;
      mappings = {};
      assignments = [];
      selectedId = null;
      message = reason;
    });
  }

  Future<void> disconnect() async {
    releaseAll();
    await subscription?.cancel();
    subscription = null;
    await socket?.close();
    socket = null;
    if (mounted) {
      setState(() {
        connected = false;
        mappings = {};
        assignments = [];
        selectedId = null;
      });
    }
  }

  void press(String control) {
    if (!connected || editMode || !mappings.containsKey(control) ||
        !held.add(control)) return;
    setState(() {});
    send({'type': 'down', 'control': control});
  }

  void release(String control) {
    if (!held.remove(control)) return;
    if (mounted) setState(() {});
    send({'type': 'up', 'control': control});
  }

  void changeMode() {
    releaseAll();
    setState(() {
      editMode = !editMode;
      selectedId = editMode ? (controls.isEmpty ? null : controls.last.id) : null;
    });
  }

  void _addControl(ControlKind kind, String label, {double? x, double? y}) {
    final id = 'custom_${nextControlId++}';
    final isGroup = kind != ControlKind.button;
    final control = CanvasControl(
      id: id,
      label: label,
      kind: kind,
      x: x ?? 0.4,
      y: y ?? 0.28,
      width: isGroup ? 0.22 : 0.11,
      height: isGroup ? 0.46 : 0.24,
    )..clampToCanvas();
    setState(() {
      controls.add(control);
      selectedId = id;
    });
  }

  Future<void> showAddControls() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('Add to canvas', style: Theme.of(sheet).textTheme.titleLarge),
          ListTile(leading: const Icon(Icons.radio_button_checked),
            title: const Text('Single button'),
            onTap: () => Navigator.pop(sheet, 'button')),
          ListTile(leading: const Icon(Icons.sports_esports),
            title: const Text('Digital joystick'),
            subtitle: const Text('Four keys + diagonals'),
            onTap: () => Navigator.pop(sheet, 'joystick')),
          ListTile(leading: const Icon(Icons.control_camera),
            title: const Text('D-pad'),
            subtitle: const Text('Four directional keys'),
            onTap: () => Navigator.pop(sheet, 'dpad')),
          ListTile(leading: const Icon(Icons.apps),
            title: const Text('A / B / X / Y cluster'),
            subtitle: const Text('Adds four independent buttons'),
            onTap: () => Navigator.pop(sheet, 'cluster')),
        ]),
      )),
    );
    if (!mounted || choice == null) return;
    switch (choice) {
      case 'joystick': _addControl(ControlKind.joystick, 'Stick');
      case 'dpad': _addControl(ControlKind.dpad, 'D-pad');
      case 'cluster':
        _addControl(ControlKind.button, 'Y', x: 0.60, y: 0.17);
        _addControl(ControlKind.button, 'X', x: 0.48, y: 0.37);
        _addControl(ControlKind.button, 'B', x: 0.72, y: 0.37);
        _addControl(ControlKind.button, 'A', x: 0.60, y: 0.57);
      default: _addControl(ControlKind.button, 'Button');
    }
  }

  Future<void> renameSelected() async {
    final selected = controls.where((c) => c.id == selectedId).firstOrNull;
    if (selected == null) return;
    var newLabel = selected.label;
    final label = await showDialog<String>(context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Control label'),
        content: TextFormField(initialValue: selected.label, autofocus: true,
          maxLength: 18, onChanged: (value) => newLabel = value,
          decoration: const InputDecoration(labelText: 'Visible label')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, newLabel.trim()),
            child: const Text('Save')),
        ],
      ));
    if (!mounted || label == null || label.isEmpty) return;
    setState(() => selected.label = label);
  }

  void deleteSelected() {
    final selected = controls.where((c) => c.id == selectedId).firstOrNull;
    if (selected == null) return;
    releaseAll();
    // Unassign first, allowing the host to free globally reserved keys.
    for (final id in selected.inputIds) {
      if (mappings.containsKey(id)) {
        send({'type': 'assign', 'control': id, 'key': ''});
      }
    }
    setState(() {
      controls.remove(selected);
      selectedId = null;
    });
  }

  Future<void> mapSelected() async {
    final selected = controls.where((c) => c.id == selectedId).firstOrNull;
    if (selected == null) return;
    if (selected.kind == ControlKind.button) {
      await editMapping(selected.id, label: selected.label);
      return;
    }
    final direction = await showModalBottomSheet<String>(context: context,
      builder: (ctx) => SafeArea(child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const ListTile(title: Text('Choose direction to map')),
          for (final name in ['up', 'down', 'left', 'right'])
            ListTile(title: Text(name.toUpperCase()),
              subtitle: Text(mappings[selected.id == 'move' ? name
                  : '${selected.id}_$name'] ?? 'Unmapped'),
              onTap: () => Navigator.pop(ctx, name)),
        ],
      )));
    if (direction != null && mounted) {
      await editMapping(selected.id == 'move' ? direction
          : '${selected.id}_$direction', label: '${selected.label} $direction');
    }
  }

  Future<void> editMapping(String control, {String? label}) async {
    if (!connected) return;
    final current = mappings[control];
    final selected = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(child: SizedBox(
        height: MediaQuery.sizeOf(ctx).height * 0.78,
        child: Padding(padding: const EdgeInsets.all(12),
          child: Column(children: [
            Text('Assign ${label ?? control}',
              style: Theme.of(ctx).textTheme.titleLarge),
            const SizedBox(height: 8),
            Expanded(child: ListView(children: [
              ListTile(title: const Text('Unassign'),
                onTap: () => Navigator.pop(ctx, '')),
              for (final key in availableKeys)
                Builder(builder: (ctx) {
                  final owners = assignments.whereType<Map>().where(
                    (item) => item['key'] == key).toList();
                  final occupied = owners.isNotEmpty && current != key;
                  return ListTile(
                    title: Text(key),
                    subtitle: occupied ? Text('Taken: '
                        '${owners.first['device']} / ${owners.first['control']}') : null,
                    enabled: !occupied,
                    selected: current == key,
                    onTap: occupied ? null : () => Navigator.pop(ctx, key),
                  );
                }),
            ])),
          ]),
        ),
      )),
    );
    if (selected == null) return;
    release(control);
    send({'type': 'assign', 'control': control, 'key': selected});
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF101B2A),
    body: workspaceOpen ? _controllerScreen() : _homeScreen(),
  );

  Widget _homeScreen() => SafeArea(child: LayoutBuilder(
    builder: (context, constraints) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('AS Gamepad', textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Center(child: FilledButton.icon(
          onPressed: openWorkspace,
          icon: const Icon(Icons.sports_esports),
          label: const Text('Gamepad'),
        )),
        const SizedBox(height: 8),
        Row(children: [
          const Expanded(child: Text('Available Devices',
            style: TextStyle(fontWeight: FontWeight.w700))),
          if (scanning) const Padding(padding: EdgeInsets.only(right: 8),
            child: SizedBox.square(dimension: 16,
              child: CircularProgressIndicator(strokeWidth: 2))),
          IconButton(onPressed: scanning ? null : _scanHosts,
            tooltip: 'Scan again', icon: const Icon(Icons.refresh)),
          OutlinedButton.icon(onPressed: () => showConnectDialog(),
            icon: const Icon(Icons.add_link), label: const Text('Manual')),
        ]),
        Expanded(child: discovered.isEmpty
          ? Center(child: Text(scanning ? 'Scanning local network…'
              : 'No Windows hosts found. Use Manual to connect.',
              textAlign: TextAlign.center))
          : ListView.builder(
              itemCount: discovered.length,
              itemBuilder: (context, index) {
                final host = discovered[index];
                return Card(child: ListTile(
                  leading: const Icon(Icons.computer),
                  title: Text(host.name),
                  subtitle: Text(host.ip),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => showConnectDialog(host: host),
                ));
              },
            )),
        if (message != 'Not connected' && message != 'Connected')
          Text(message, textAlign: TextAlign.center,
            maxLines: 2, overflow: TextOverflow.ellipsis),
      ]),
    ),
  ));

  Widget _controllerScreen() => Stack(children: [
    Positioned.fill(child: ControllerCanvas(
      controls: controls,
      editMode: editMode,
      mappings: mappings,
      held: held,
      selectedId: selectedId,
      onSelect: (id) => setState(() => selectedId = id),
      onGeometryChanged: () => setState(() {}),
      onDown: press,
      onUp: release,
    )),
    if (editMode) Positioned(
      left: 0, right: 0, bottom: 0,
      child: SafeArea(top: false, child: Container(
        color: const Color(0xED1D2B40),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          IconButton(tooltip: 'Add', icon: const Icon(Icons.add_circle_outline),
            onPressed: showAddControls),
          IconButton(tooltip: 'Map selected', icon: const Icon(Icons.keyboard),
            onPressed: selectedId == null || !connected ? null : mapSelected),
          IconButton(tooltip: 'Rename', icon: const Icon(Icons.drive_file_rename_outline),
            onPressed: selectedId == null ? null : renameSelected),
          IconButton(tooltip: 'Delete', icon: const Icon(Icons.delete_outline),
            onPressed: selectedId == null ? null : deleteSelected),
          TextButton.icon(onPressed: changeMode,
            icon: const Icon(Icons.check), label: const Text('Done')),
        ]),
      )),
    ),
    Positioned(top: 0, left: 0, right: 0,
      child: SafeArea(bottom: false, child: Align(
        alignment: Alignment.topCenter,
        child: IconButton.filledTonal(
          tooltip: 'Main menu',
          onPressed: () {
            releaseAll();
            setState(() => menuOpen = !menuOpen);
          },
          icon: const Icon(Icons.menu),
        ),
      )),
    ),
    if (menuOpen) Positioned.fill(child: GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => setState(() => menuOpen = false),
      child: Align(alignment: Alignment.topCenter,
        child: SafeArea(child: Padding(
          padding: EdgeInsets.only(top: MediaQuery.sizeOf(context).height * 0.11),
          child: FractionallySizedBox(widthFactor: 0.42, heightFactor: 0.7,
            child: Material(color: const Color(0xFF24354D),
              elevation: 12, borderRadius: BorderRadius.circular(16),
              child: Padding(padding: const EdgeInsets.all(12),
                child: Column(children: [
                  Expanded(child: GridView.count(
                    crossAxisCount: 2,
                    childAspectRatio: 2.5,
                    mainAxisSpacing: 8, crossAxisSpacing: 8,
                    children: [
                      _menuButton('Library', Icons.library_books_outlined, () {
                        setState(() => menuOpen = false);
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                          content: Text('Library arrives in Phase 2D')));
                      }),
                      _menuButton('Editor', Icons.edit_outlined, () {
                        setState(() => menuOpen = false);
                        if (!editMode) changeMode();
                      }),
                      _menuButton('Mapping', Icons.keyboard_outlined, connected ? () {
                        setState(() => menuOpen = false);
                        if (!editMode) changeMode();
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                          content: Text('Select a control, then tap keyboard to map. Dedicated mode follows in Phase 2E.')));
                      } : null),
                      _menuButton('Play Mode', Icons.sports_esports, connected ? () {
                        setState(() => menuOpen = false);
                        if (editMode) changeMode();
                      } : null),
                    ],
                  )),
                  const SizedBox(height: 8),
                  SizedBox(width: double.infinity, child: _menuButton(
                    connected ? connectedHostName : 'Connect to Device',
                    Icons.devices,
                    () async {
                      setState(() => menuOpen = false);
                      if (connected) {
                        final disconnectNow = await showDialog<bool>(context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text('Connected Device'),
                            content: Text('$connectedHostName\n${ip.text}'),
                            actions: [
                              TextButton(onPressed: () {
                                Navigator.pop(ctx, false);
                                openHome();
                              }, child: const Text('Home')),
                              TextButton(onPressed: () => Navigator.pop(ctx, false),
                                child: const Text('Close')),
                              FilledButton(onPressed: () => Navigator.pop(ctx, true),
                                child: const Text('Disconnect')),
                            ],
                          ));
                        if (disconnectNow == true) await disconnect();
                      } else {
                        await showConnectDialog();
                      }
                    },
                  )),
                ]),
              ),
            ),
          ),
        )),
      ),
    )),
  ]);

  Widget _menuButton(String title, IconData icon, VoidCallback? action) =>
    FilledButton.tonalIcon(onPressed: action,
      icon: Icon(icon, size: 18), label: Text(title,
        textAlign: TextAlign.center, maxLines: 2,
        overflow: TextOverflow.ellipsis));

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    discoveryTimer?.cancel();
    releaseAll();
    subscription?.cancel();
    socket?.close();
    ip.dispose();
    pin.dispose();
    deviceName.dispose();
    super.dispose();
  }
}
