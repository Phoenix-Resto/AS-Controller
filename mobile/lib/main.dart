import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'controller_canvas.dart';

void main() => runApp(const AsControllerApp());

class AsControllerApp extends StatelessWidget {
  const AsControllerApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'AS Controller',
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
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    await SystemChrome.setPreferredOrientations(DeviceOrientation.values);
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
    _leaveControllerDisplay();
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
    await _leaveControllerDisplay();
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
    body: SafeArea(child: connected ? _controllerScreen() : _pairingScreen()),
  );

  Widget _pairingScreen() => Center(child: SingleChildScrollView(
    padding: const EdgeInsets.all(24),
    child: Column(mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(Icons.sports_esports, size: 50),
          Text('AS Controller', textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 18),
          TextField(controller: ip, decoration: const InputDecoration(
            labelText: 'Windows PC IPv4 address', hintText: '192.168.1.100')),
          TextField(controller: pin, keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Pairing PIN')),
          TextField(controller: deviceName,
            decoration: const InputDecoration(labelText: 'Phone name')),
          const SizedBox(height: 12),
          FilledButton(onPressed: connecting ? null : connect,
            child: Text(connecting ? 'Connecting…' : 'Connect to PC')),
          const SizedBox(height: 8),
          Text(message, textAlign: TextAlign.center),
        ],
      ),
  ));

  Widget _controllerScreen() => LayoutBuilder(builder: (ctx, constraints) {
    return Column(children: [
      Padding(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        child: Row(children: [
          const Icon(Icons.gamepad, size: 18),
          const SizedBox(width: 6),
          const Expanded(child: Text('AS Controller',
            maxLines: 1, overflow: TextOverflow.ellipsis)),
          if (editMode) ...[
            IconButton(icon: const Icon(Icons.add_circle_outline),
              tooltip: 'Add control', onPressed: showAddControls),
            IconButton(icon: const Icon(Icons.keyboard),
              tooltip: 'Map selected control',
              onPressed: selectedId == null ? null : mapSelected),
            IconButton(icon: const Icon(Icons.drive_file_rename_outline),
              tooltip: 'Rename selected control',
              onPressed: selectedId == null ? null : renameSelected),
            IconButton(icon: const Icon(Icons.delete_outline),
              tooltip: 'Remove selected control',
              onPressed: selectedId == null ? null : deleteSelected),
          ],
          TextButton.icon(onPressed: changeMode,
            icon: Icon(editMode ? Icons.check : Icons.edit, size: 17),
            label: Text(editMode ? 'Done' : 'Edit')),
          IconButton(icon: const Icon(Icons.link_off),
            tooltip: 'Disconnect', onPressed: disconnect),
        ]),
      ),
      if (message != 'Connected')
        Padding(padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Text(message, maxLines: 1,
            style: const TextStyle(color: Colors.orangeAccent))),
      Expanded(child: Padding(padding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
        child: ControllerCanvas(
          controls: controls,
          editMode: editMode,
          mappings: mappings,
          held: held,
          selectedId: selectedId,
          onSelect: (id) => setState(() => selectedId = id),
          onGeometryChanged: () => setState(() {}),
          onDown: press,
          onUp: release,
        ),
      )),
    ]);
  });

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    releaseAll();
    subscription?.cancel();
    socket?.close();
    ip.dispose();
    pin.dispose();
    deviceName.dispose();
    super.dispose();
  }
}
