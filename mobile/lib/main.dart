import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'controller_canvas.dart';
import 'host_discovery.dart';
import 'preset_library.dart';
import 'preset_library_screen.dart';
import 'keyboard_picker.dart';
import 'keyboard_catalog.dart';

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
  Timer? heartbeatTimer;
  bool connected = false;
  bool connecting = false;
  bool editMode = false;
  bool mappingMode = false;
  bool workspaceOpen = false;
  bool menuOpen = false;
  bool libraryOpen = false;
  bool scanning = false;
  String connectedHostName = '';
  List<DiscoveredHost> discovered = [];
  Timer? discoveryTimer;
  HostDiscoveryScan? activeDiscovery;
  String message = 'Not connected';
  Map<String, String> mappings = {};
  List<dynamic> assignments = [];
  List<String> availableKeys = [];
  final Set<String> held = {};
  int inputResetGeneration = 0;
  final List<CanvasControl> controls = initialControls();
  String? selectedId;
  int nextControlId = 1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _enterControllerDisplay();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) { _scanHosts(); }
    });
    discoveryTimer = Timer.periodic(const Duration(seconds: 12), (_) {
      if (mounted && !workspaceOpen && !connected && !connecting) { _scanHosts(); }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      releaseAll();
    }
    if (mounted) { setState(() {}); }
  }

  Future<void> _enterControllerDisplay() async {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight,
    ]);
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  Future<void> _scanHosts() async {
    if (scanning || !mounted) { return; }
    setState(() => scanning = true);
    final scan = HostDiscoveryScan();
    activeDiscovery = scan;
    try {
      final found = await scan.run();
      if (mounted) { setState(() => discovered = found); }
    } catch (error) {
      if (mounted) { setState(() => message = 'Discovery unavailable: $error'); }
    } finally {
      if (identical(activeDiscovery, scan)) { activeDiscovery = null; }
      if (mounted) { setState(() => scanning = false); }
    }
  }

  void openWorkspace() {
    releaseAll();
    setState(() {
      workspaceOpen = true;
      menuOpen = false;
      libraryOpen = false;
      editMode = false;
      mappingMode = false;
      selectedId = null;
    });
  }

  void openHome() {
    releaseAll();
    setState(() { workspaceOpen = false; menuOpen = false; libraryOpen = false; editMode = false; mappingMode = false; });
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
    inputResetGeneration++;
    held.clear();
    send({'type': 'release_all'});
  }

  Future<void> connect() async {
    if (connecting) { return; }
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
          if (!mounted) { return; }
          switch (event['type']) {
            case 'welcome':
              setState(() {
                connected = true;
                editMode = false;
                mappingMode = false;
                workspaceOpen = true;
                menuOpen = false;
                message = 'Connected';
                availableKeys = List<String>.from(event['keys'] as List);
              });
              _startHeartbeat();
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
          if (mounted) { setState(() => message = 'Unexpected host message'); }
        }
      }, onError: (Object error) => markDisconnected('$error'),
          onDone: () => markDisconnected('Connection closed'));
      send({'type': 'hello', 'pin': pin.text.trim(),
        'name': deviceName.text.trim()});
    } catch (error) {
      await candidate?.close();
      if (mounted) { setState(() => message = 'Could not connect: $error'); }
    } finally {
      if (mounted) { setState(() => connecting = false); }
    }
  }

  void _startHeartbeat() {
    heartbeatTimer?.cancel();
    heartbeatTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (connected) { send({'type': 'heartbeat'}); }
    });
    send({'type': 'heartbeat'});
  }

  void markDisconnected(String reason) {
    heartbeatTimer?.cancel();
    heartbeatTimer = null;
    held.clear();
    if (!mounted) { return; }
    setState(() {
      connected = false;
      socket = null;
      mappings = {};
      assignments = [];
      selectedId = null;
      mappingMode = false;
      message = reason;
    });
  }

  Future<void> disconnect() async {
    releaseAll();
    heartbeatTimer?.cancel();
    heartbeatTimer = null;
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
        mappingMode = false;
      });
    }
  }

  void press(String control) {
    if (!connected || !workspaceOpen || libraryOpen || menuOpen ||
        editMode || mappingMode || !mappings.containsKey(control) ||
        !held.add(control)) { return; }
    setState(() {});
    send({'type': 'down', 'control': control});
  }

  void release(String control) {
    if (!held.remove(control)) { return; }
    if (mounted) { setState(() {}); }
    send({'type': 'up', 'control': control});
  }

  void _enterEditor() {
    releaseAll();
    setState(() {
      menuOpen = false;
      libraryOpen = false;
      editMode = true;
      mappingMode = false;
      selectedId ??= controls.isEmpty ? null : controls.last.id;
    });
  }

  void _enterPlay() {
    releaseAll();
    setState(() {
      menuOpen = false;
      libraryOpen = false;
      editMode = false;
      mappingMode = false;
      selectedId = null;
    });
  }

  void _enterMapping() {
    if (!connected) { return; }
    releaseAll();
    setState(() {
      menuOpen = false;
      libraryOpen = false;
      editMode = false;
      mappingMode = true;
      selectedId = null;
    });
  }

  Future<void> _mapCanvasControl(CanvasControl control) async {
    if (!mappingMode || !connected) { return; }
    if (control.kind == ControlKind.button) {
      await editMapping(control.id, label: control.label);
      return;
    }
    final direction = await showModalBottomSheet<String>(context: context,
      builder: (ctx) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(title: Text('Map ${control.label} direction')),
          for (final name in ['up', 'down', 'left', 'right'])
            ListTile(
              leading: Icon(switch (name) {
                'up' => Icons.arrow_upward,
                'down' => Icons.arrow_downward,
                'left' => Icons.arrow_back,
                _ => Icons.arrow_forward,
              }),
              title: Text(name.toUpperCase()),
              subtitle: Text(keyboardLabel(mappings[
                control.id == 'move' ? name : '${control.id}_$name'] ?? 'Unmapped')),
              onTap: () => Navigator.pop(ctx, name)),
        ],
      )));
    if (direction != null && mounted) {
      final id = control.id == 'move' ? direction : '${control.id}_$direction';
      await editMapping(id, label: '${control.label} $direction');
    }
  }

  void _openLibrary() {
    releaseAll();
    setState(() { menuOpen = false; libraryOpen = true; });
  }

  void _closeLibrary() => setState(() => libraryOpen = false);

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

  Future<void> showAddControls({String? category}) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('Add to canvas', style: Theme.of(sheet).textTheme.titleLarge),
          if (category != 'Movement') ListTile(leading: const Icon(Icons.radio_button_checked),
            title: const Text('Single button'),
            onTap: () => Navigator.pop(sheet, 'button')),
          if (category != 'Action') ListTile(leading: const Icon(Icons.sports_esports),
            title: const Text('Digital joystick'),
            subtitle: const Text('Four keys + diagonals'),
            onTap: () => Navigator.pop(sheet, 'joystick')),
          if (category != 'Action') ListTile(leading: const Icon(Icons.control_camera),
            title: const Text('D-pad'),
            subtitle: const Text('Four directional keys'),
            onTap: () => Navigator.pop(sheet, 'dpad')),
          if (category != 'Movement') ListTile(leading: const Icon(Icons.apps),
            title: const Text('A / B / X / Y cluster'),
            subtitle: const Text('Adds four independent buttons'),
            onTap: () => Navigator.pop(sheet, 'cluster')),
        ]),
      )),
    );
    if (!mounted || choice == null) { return; }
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
    if (selected == null) { return; }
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
    if (!mounted || label == null || label.isEmpty) { return; }
    setState(() => selected.label = label);
  }

  void duplicateSelected() {
    final selected = controls.where((c) => c.id == selectedId).firstOrNull;
    if (selected == null) { return; }
    final copy = CanvasControl(
      id: 'custom_${nextControlId++}', label: selected.label,
      kind: selected.kind,
      x: selected.x + 0.04, y: selected.y + 0.04,
      width: selected.width, height: selected.height,
      rotation: selected.rotation,
    )..clampToCanvas();
    // Mappings are deliberately NOT copied: every active PC key has one owner.
    setState(() { controls.add(copy); selectedId = copy.id; });
  }

  void rotateSelected() {
    final selected = controls.where((c) => c.id == selectedId).firstOrNull;
    if (selected == null) { return; }
    setState(() => selected.rotation += 0.2617993877991494); // 15 degrees
  }

  void deleteSelected() {
    final selected = controls.where((c) => c.id == selectedId).firstOrNull;
    if (selected == null) { return; }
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
    if (selected == null) { return; }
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
    if (!connected) { return; }
    final current = mappings[control];
    final selected = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => KeyboardPicker(
        controlLabel: label ?? control,
        current: current,
        supportedKeys: availableKeys,
        assignments: assignments,
      ),
    );
    if (selected == null) { return; }
    release(control);
    send({'type': 'assign', 'control': control, 'key': selected});
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF101B2A),
    body: workspaceOpen
        ? (libraryOpen ? _libraryScreen() : _controllerScreen())
        : _homeScreen(),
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

  Widget _canvas() => ControllerCanvas(
    controls: controls,
    editMode: editMode,
    mappingMode: mappingMode,
    inputEnabled: connected && !menuOpen && !libraryOpen &&
        !editMode && !mappingMode,
    inputResetGeneration: inputResetGeneration,
    onMapControl: _mapCanvasControl,
    mappings: mappings,
    held: held,
    selectedId: selectedId,
    onSelect: (id) => setState(() => selectedId = id),
    onGeometryChanged: () => setState(() {}),
    onDown: press,
    onUp: release,
  );

  Widget _controllerScreen() => Stack(children: [
    Positioned.fill(child: editMode
        ? Row(children: [
            Expanded(flex: 7, child: _canvas()),
            Expanded(flex: 3, child: _editorTools()),
          ])
        : _canvas()),
    // Menu is overlaid on the existing workspace; the canvas is never rebuilt
    // from preset data when moving between Edit and Play.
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
    if (menuOpen) _menuOverlay(),
  ]);

  Widget _editorTools() => ColoredBox(
    color: const Color(0xFF1D2B40),
    child: SafeArea(left: false, top: false, child: LayoutBuilder(
      builder: (context, limits) => SingleChildScrollView(
        padding: EdgeInsets.all(limits.maxWidth * 0.04),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Avoid a fixed height; controls adapt to the available 30% width.
            Text('Editor', style: Theme.of(context).textTheme.titleMedium),
            Text('${controls.length} controls',
              style: Theme.of(context).textTheme.bodySmall),
            const Divider(),
            _editorAction(Icons.add_circle_outline, 'All controls',
              () => showAddControls()),
            _editorAction(Icons.gamepad_outlined, 'Movement',
              () => showAddControls(category: 'Movement')),
            _editorAction(Icons.radio_button_checked, 'Action',
              () => showAddControls(category: 'Action')),
            _editorAction(Icons.settings_input_component, 'Shoulders', null),
            _editorAction(Icons.menu, 'Menu controls', null),
            _editorAction(Icons.mouse, 'Mouse', null),
            _editorAction(Icons.auto_awesome, 'Advanced', null),
            const Divider(),
            Text(selectedId == null ? 'Select a control on the canvas' :
              'Selected: ${controls.where((c) => c.id == selectedId).firstOrNull?.label ?? "None"}',
              maxLines: 2, overflow: TextOverflow.ellipsis),
            _editorAction(Icons.keyboard, 'Map keys',
              selectedId != null && connected ? mapSelected : null),
            _editorAction(Icons.drive_file_rename_outline, 'Rename',
              selectedId != null ? renameSelected : null),
            _editorAction(Icons.copy, 'Duplicate',
              selectedId != null ? duplicateSelected : null),
            _editorAction(Icons.rotate_right, 'Rotate 15°',
              selectedId != null ? rotateSelected : null),
            _editorAction(Icons.delete_outline, 'Delete',
              selectedId != null ? deleteSelected : null),
            const Divider(),
            _editorAction(Icons.check, 'Done editing', _enterPlay),
          ],
        ),
      ),
    )),
  );

  Widget _editorAction(IconData icon, String title, VoidCallback? action) =>
    TextButton.icon(
      onPressed: action,
      style: TextButton.styleFrom(alignment: Alignment.centerLeft),
      icon: Icon(icon),
      label: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
    );

  Widget _menuOverlay() => Positioned.fill(
    child: Stack(children: [
      Positioned.fill(child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => menuOpen = false),
        child: const ColoredBox(color: Color(0x55000000)),
      )),
      Align(alignment: Alignment.topCenter,
        child: SafeArea(child: Padding(
          padding: EdgeInsets.only(
            top: MediaQuery.sizeOf(context).height * 0.11),
          child: FractionallySizedBox(
            widthFactor: 0.52,
            child: Material(color: const Color(0xFF24354D),
              elevation: 12, borderRadius: BorderRadius.circular(16),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  GridView.count(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisCount: 2,
                    childAspectRatio: 3.1,
                    mainAxisSpacing: 6, crossAxisSpacing: 6,
                    children: [
                      _menuButton('Library', Icons.library_books_outlined,
                        _openLibrary),
                      _menuButton('Editor', Icons.edit_outlined, _enterEditor),
                      _menuButton('Mapping', Icons.keyboard_outlined,
                        connected ? _enterMapping : null),
                      _menuButton('Play Mode', Icons.sports_esports,
                        connected ? _enterPlay : null),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SizedBox(width: double.infinity,
                    child: _menuButton(
                      connected ? 'Connected: $connectedHostName' : 'Connect to Device',
                      connected ? Icons.devices : Icons.add_link,
                      _openDeviceMenu,
                    )),
                ]),
              ),
            ),
          ),
        )),
      ),
    ]),
  );

  Future<void> _openDeviceMenu() async {
    releaseAll();
    setState(() => menuOpen = false);
    if (!connected) {
      await showConnectDialog();
      return;
    }
    final action = await showDialog<String>(context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Connected Device'),
        content: Column(mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(connectedHostName),
            SelectableText(ip.text),
            const Text('Connected over local Wi-Fi'),
          ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, 'home'),
            child: const Text('Home')),
          TextButton(onPressed: () => Navigator.pop(ctx),
            child: const Text('Close')),
          FilledButton(onPressed: () => Navigator.pop(ctx, 'disconnect'),
            child: const Text('Disconnect')),
        ],
      ),
    );
    if (!mounted) { return; }
    if (action == 'home') { openHome(); }
    if (action == 'disconnect') { await disconnect(); }
  }

  Future<void> _applyPreset(ControllerPreset preset) async {
    if (controls.isNotEmpty) {
      final replace = await showDialog<bool>(context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Replace current layout?'),
          content: Text('Applying ${preset.name} replaces all controls in the '
              'current workspace. Unsaved layout changes will be lost. '
              'Existing keyboard assignments on this phone will be released.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Replace layout')),
          ],
        ));
      if (replace != true || !mounted) { return; }
    }
    releaseAll();
    final oldInputs = controls.expand((control) => control.inputIds).toSet();
    for (final id in oldInputs) {
      if (mappings.containsKey(id)) {
        send({'type': 'assign', 'control': id, 'key': ''});
      }
    }
    // New independent control identities ensure no stale assignment survives.
    final replacement = preset.instantiate(() => 'custom_${nextControlId++}');
    setState(() {
      controls..clear()..addAll(replacement);
      selectedId = null;
      libraryOpen = false;
      editMode = false;
      mappingMode = false;
      menuOpen = false;
    });
  }

  void _addLibraryControl(String item) {
    switch (item) {
      case 'Digital joystick':
        _addControl(ControlKind.joystick, 'Joystick');
      case 'D-pad':
        _addControl(ControlKind.dpad, 'D-pad');
      case 'A / B / X / Y cluster':
        _addControl(ControlKind.button, 'Y', x: .60, y: .17);
        _addControl(ControlKind.button, 'X', x: .48, y: .37);
        _addControl(ControlKind.button, 'B', x: .72, y: .37);
        _addControl(ControlKind.button, 'A', x: .60, y: .57);
      default:
        _addControl(ControlKind.button, 'Button');
    }
    _enterEditor();
  }

  Widget _libraryScreen() => PresetLibraryScreen(
    onBack: _closeLibrary,
    onApplyPreset: _applyPreset,
    onAddControl: _addLibraryControl,
    onOpenEditor: _enterEditor,
  );

  Widget _menuButton(String title, IconData icon, VoidCallback? action) =>
    FilledButton.tonalIcon(
      onPressed: action,
      icon: Icon(icon, size: 18),
      label: Text(title, textAlign: TextAlign.center,
        maxLines: 2, overflow: TextOverflow.ellipsis),
    );

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    discoveryTimer?.cancel();
    activeDiscovery?.cancel();
    heartbeatTimer?.cancel();
    releaseAll();
    subscription?.cancel();
    socket?.close();
    ip.dispose();
    pin.dispose();
    deviceName.dispose();
    super.dispose();
  }
}
