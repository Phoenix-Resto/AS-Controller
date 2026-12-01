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
import 'in_app_keyboard.dart';
import 'profile_store.dart';
import 'custom_profiles_screen.dart';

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
  bool customProfilesOpen = false;
  bool scanning = false;
  String connectedHostName = '';
  List<DiscoveredHost> discovered = [];
  final Map<String, String> knownHosts = {};
  final List<GamepadProfile> savedProfiles = [];
  final List<String> customCategories = ['Custom'];
  final Map<String, String> savedMappings = {};
  Timer? saveTimer;
  bool loadingState = true;
  bool restoringProfile = false;
  bool awaitingProfileApply = false;
  Map<String, String>? pendingMappings;
  List<CanvasControl>? pendingControls;
  String? activePresetId;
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
    _loadState();
    discoveryTimer = Timer.periodic(const Duration(seconds: 12), (_) {
      if (mounted && !workspaceOpen && !connecting) { _scanHosts(); }
    });
  }

  Future<void> _loadState() async {
    final data = await ProfileStore.load();
    if (!mounted) return;
    setState(() {
      controls..clear()..addAll(data.controls);
      savedMappings..clear()..addAll(data.mappings);
      savedProfiles..clear()..addAll(data.profiles);
      knownHosts..clear()..addAll(data.knownHosts);
      customCategories..clear()..addAll(data.categories);
      if (customCategories.isEmpty) customCategories.add('Custom');
      nextControlId = _nextId();
      deviceName.text = data.phoneName;
      loadingState = false;
    });
  }

  int _nextId() {
    var maxId = 0;
    for (final c in controls) {
      final match = RegExp(r'^custom_(\d+)$').firstMatch(c.id);
      if (match != null) {
        final number = int.parse(match.group(1)!);
        if (number > maxId) maxId = number;
      }
    }
    return maxId + 1;
  }

  void _scheduleSave() {
    if (loadingState) return;
    saveTimer?.cancel();
    saveTimer = Timer(const Duration(milliseconds: 350), _persist);
  }

  Future<void> _persist() async {
    await ProfileStore.save(GamepadData(
      controls: controls, mappings: savedMappings,
      profiles: savedProfiles, knownHosts: knownHosts,
      categories: customCategories, phoneName: deviceName.text));
  }

  List<CanvasControl> _cloneControls(List<CanvasControl> source) =>
      source.map((c) => controlFromJson(controlToJson(c))).toList();

  void _refreshSavedMappings() {
    savedMappings..clear()..addAll(mappings);
    _scheduleSave();
  }

  void _activateMappings(Map<String, String> desired,
      {List<CanvasControl>? replacement}) {
    releaseAll();
    if (!connected) {
      if (replacement != null) {
        setState(() {
          controls..clear()..addAll(replacement);
          nextControlId = _nextId();
        });
      }
      savedMappings..clear()..addAll(desired);
      _scheduleSave();
      return;
    }
    awaitingProfileApply = true;
    pendingMappings = Map.of(desired);
    pendingControls = replacement;
    send({'type': 'replace_mappings', 'mappings': desired});
  }

  void _createCategory(String name) {
    if (customCategories.any((e) => e.toLowerCase() == name.toLowerCase())) {
      setState(() => message = 'Category already exists');
      return;
    }
    setState(() => customCategories.add(name));
    _scheduleSave();
  }

  void _saveProfile(String category, String name) {
    final match = savedProfiles.where((p) => p.category == category &&
      p.name.toLowerCase() == name.toLowerCase()).firstOrNull;
    if (match != null) {
      // An existing user-owned preset can be updated explicitly.
      showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
        title: const Text('Update existing preset?'),
        content: Text('Replace the saved layout named $name?'), actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Update')),
        ])).then((confirmed) {
          if (confirmed != true || !mounted) return;
          setState(() {
            savedProfiles.remove(match);
            savedProfiles.add(GamepadProfile(id: match.id, category: category,
              name: name, controls: _cloneControls(controls),
              mappings: Map.of(savedMappings)));
          });
          _scheduleSave();
        });
      return;
    }
    setState(() => savedProfiles.add(GamepadProfile(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      category: category, name: name, controls: _cloneControls(controls),
      mappings: Map.of(savedMappings))));
    _scheduleSave();
  }

  Future<void> _saveFromEditor() async {
    final category = await showDialog<String>(context: context,
      builder: (ctx) => SimpleDialog(title: const Text('Save to category'),
        children: [for (final name in customCategories)
          SimpleDialogOption(onPressed: () => Navigator.pop(ctx, name),
            child: Text(name))]));
    if (category == null || !mounted) return;
    final name = await showInAppKeyboard(context, title: 'Preset name');
    if (name != null && name.isNotEmpty) _saveProfile(category, name);
  }

  Future<void> _applyCustomProfile(GamepadProfile profile) async {
    if (controls.isNotEmpty) {
      final okay = await showDialog<bool>(context: context, builder: (ctx) =>
        AlertDialog(title: const Text('Replace current layout?'),
          content: Text('Apply ${profile.name}? Existing controls will be replaced.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Apply')),
          ]));
      if (okay != true || !mounted) return;
    }
    releaseAll();
    setState(() {
      activePresetId = profile.id;
      selectedId = null;
      customProfilesOpen = false;
      libraryOpen = false;
    });
    _activateMappings(profile.mappings, replacement: _cloneControls(profile.controls));
  }

  void _renameProfile(GamepadProfile old, String name) {
    setState(() {
      savedProfiles.remove(old);
      savedProfiles.add(GamepadProfile(id: old.id, category: old.category,
        name: name, controls: old.controls, mappings: old.mappings));
    });
    _scheduleSave();
  }

  void _duplicateProfile(GamepadProfile old) {
    setState(() => savedProfiles.add(GamepadProfile(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      category: old.category, name: '${old.name} COPY',
      controls: _cloneControls(old.controls), mappings: Map.of(old.mappings))));
    _scheduleSave();
  }

  Future<void> _deleteProfile(GamepadProfile profile) async {
    final okay = await showDialog<bool>(context: context,
      builder: (ctx) => AlertDialog(title: const Text('Delete preset?'),
        content: Text(profile.name), actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ]));
    if (okay != true || !mounted) return;
    setState(() => savedProfiles.remove(profile));
    _scheduleSave();
  }

  void _exportProfile(GamepadProfile profile) {
    Clipboard.setData(ClipboardData(text: ProfileStore.exportProfile(profile)));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Profile JSON copied to clipboard')));
  }

  Future<void> _importProfile() async {
    final data = await Clipboard.getData('text/plain');
    if (!mounted) return;
    try {
      final source = ProfileStore.importProfile(data?.text ?? '');
      final copy = GamepadProfile(id: DateTime.now().microsecondsSinceEpoch.toString(),
        category: source.category, name: source.name,
        controls: _cloneControls(source.controls), mappings: Map.of(source.mappings));
      setState(() {
        if (!customCategories.contains(copy.category)) customCategories.add(copy.category);
        savedProfiles.add(copy);
      });
      _scheduleSave();
    } catch (error) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Profile import failed: $error')));
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      releaseAll();
      unawaited(_persist());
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
    setState(() { workspaceOpen = false; menuOpen = false; libraryOpen = false; customProfilesOpen = false; editMode = false; mappingMode = false; });
    _scanHosts();
  }

  Future<void> showConnectDialog({DiscoveredHost? host, String? savedIp}) async {
    final hostIp = host?.ip ?? savedIp;
    String targetIp = hostIp ?? ip.text;
    String enteredPin = '';
    String name = deviceName.text;
    final submitted = await showDialog<bool>(context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setDialogState) =>
      AlertDialog(
        title: Text(host?.name ?? knownHosts[savedIp] ?? 'Manual connection'),
        content: SizedBox(width: MediaQuery.sizeOf(ctx).width * .45,
          child: SingleChildScrollView(child: Column(
            mainAxisSize: MainAxisSize.min, children: [
              if (hostIp == null) ListTile(
                title: const Text('Windows PC IP address'),
                subtitle: Text(targetIp.isEmpty ? 'Tap to enter IP' : targetIp),
                trailing: const Icon(Icons.edit),
                onTap: () async {
                  // IP punctuation requires a dedicated simple address selector.
                  final result = await _ipAddressDialog(ctx, targetIp);
                  if (result != null) setDialogState(() => targetIp = result);
                },
              ),
              ListTile(title: const Text('PIN'),
                subtitle: Text(enteredPin.isEmpty ? 'Tap to enter PIN' : List.filled(enteredPin.length, '●').join()),
                trailing: const Icon(Icons.dialpad),
                onTap: () async {
                  final result = await showInAppKeyboard(ctx,
                    title: 'Pairing PIN', numeric: true, maxLength: 6);
                  if (result != null) setDialogState(() => enteredPin = result);
                }),
              ListTile(title: const Text('Display name'), subtitle: Text(name),
                trailing: const Icon(Icons.keyboard),
                onTap: () async {
                  final result = await showInAppKeyboard(ctx,
                    title: 'Display name', initialValue: name, maxLength: 32);
                  if (result != null) setDialogState(() => name = result);
                }),
            ],
          ))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: targetIp.trim().isEmpty || enteredPin.length != 6
              ? null : () => Navigator.pop(ctx, true), child: const Text('Connect')),
        ],
      )));
    if (submitted == true && mounted) {
      ip.text = targetIp.trim();
      pin.text = enteredPin;
      deviceName.text = name.trim().isEmpty ? 'Phone' : name.trim();
      connectedHostName = host?.name ?? knownHosts[targetIp] ?? targetIp;
      await connect();
    }
  }

  Future<String?> _ipAddressDialog(BuildContext parent, String initial) async {
    var current = initial;
    // IP uses a small numeric keypad with a dot, never the Android IME.
    return showDialog<String>(context: parent,
      builder: (ctx) => StatefulBuilder(builder: (ctx, refresh) => AlertDialog(
        title: const Text('Windows host address'),
        content: SizedBox(width: MediaQuery.sizeOf(ctx).width * .4,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(current.isEmpty ? '0.0.0.0' : current),
            for (final row in [['1','2','3'],['4','5','6'],['7','8','9'],['.','0','⌫']])
              Row(children: [for (final key in row) Expanded(child: Padding(
                padding: const EdgeInsets.all(2), child: OutlinedButton(
                  onPressed: () => refresh(() {
                    if (key == '⌫') {
                      if (current.isNotEmpty) current = current.substring(0, current.length - 1);
                    } else if (current.length < 15) { current += key; }
                  }), child: Text(key))))]),
          ])), actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: InternetAddress.tryParse(current)?.type ==
              InternetAddressType.IPv4 ? () => Navigator.pop(ctx, current) : null,
            child: const Text('Enter')),
        ],
      )));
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
                knownHosts[ip.text] = connectedHostName;
              });
              _startHeartbeat();
              _scheduleSave();
              _activateMappings(savedMappings);
              _enterControllerDisplay();
            case 'state':
              setState(() {
                mappings = Map<String, String>.from(event['mappings'] as Map);
                assignments = List<dynamic>.from(event['assignments'] as List);
              });
              if (!awaitingProfileApply) _refreshSavedMappings();
            case 'profile_applied':
              awaitingProfileApply = false;
              if (pendingMappings != null) {
                savedMappings..clear()..addAll(pendingMappings!);
                pendingMappings = null;
              }
              if (pendingControls != null) {
                setState(() {
                  controls..clear()..addAll(pendingControls!);
                  nextControlId = _nextId();
                });
                pendingControls = null;
              }
              _scheduleSave();
            case 'error':
              final profileError = awaitingProfileApply;
              if (profileError) {
                awaitingProfileApply = false;
                pendingMappings = null;
                pendingControls = null;
              }
              setState(() => message = event['message']?.toString() ?? 'Host error');
              if (profileError) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(message)));
              }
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
    awaitingProfileApply = false;
    pendingMappings = null;
    pendingControls = null;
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
        awaitingProfileApply = false;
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
    setState(() { menuOpen = false; libraryOpen = true; customProfilesOpen = false; });
  }

  void _closeLibrary() => setState(() { libraryOpen = false; customProfilesOpen = false; });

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
    _scheduleSave();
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
    if (selected == null) return;
    final label = await showInAppKeyboard(context, title: 'Control label',
      initialValue: selected.label, maxLength: 18);
    if (!mounted || label == null || label.isEmpty) return;
    setState(() => selected.label = label);
    _scheduleSave();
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
    _scheduleSave();
  }

  void rotateSelected() {
    final selected = controls.where((c) => c.id == selectedId).firstOrNull;
    if (selected == null) { return; }
    setState(() => selected.rotation += 0.2617993877991494); // 15 degrees
    _scheduleSave();
  }

  void deleteSelected() {
    final selected = controls.where((c) => c.id == selectedId).firstOrNull;
    if (selected == null) { return; }
    releaseAll();
    // Unassign first, allowing the host to free globally reserved keys.
    for (final id in selected.inputIds) {
      savedMappings.remove(id);
      if (mappings.containsKey(id)) {
        send({'type': 'assign', 'control': id, 'key': ''});
      }
    }
    setState(() {
      controls.remove(selected);
      selectedId = null;
    });
    _scheduleSave();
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
        ? (libraryOpen ? (customProfilesOpen ? _customScreen() : _libraryScreen()) : _controllerScreen())
        : _homeScreen(),
  );

  Widget _homeScreen() => SafeArea(child: Row(children: [
    Expanded(flex: 4, child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Text('AS Gamepad', style: Theme.of(context).textTheme.headlineMedium,
          textAlign: TextAlign.center),
        const SizedBox(height: 12),
        Expanded(child: Center(child: AspectRatio(aspectRatio: 1,
          child: FilledButton(onPressed: openWorkspace,
            style: FilledButton.styleFrom(shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20))),
            child: Column(mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.sports_esports, size: 42),
                Text('Gamepad', style: Theme.of(context).textTheme.titleLarge),
              ]),
          ),
        ))),
      ]),
    )),
    const VerticalDivider(width: 1),
    Expanded(flex: 6, child: Padding(padding: const EdgeInsets.all(10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text('Devices', style: Theme.of(context).textTheme.titleLarge)),
          IconButton(onPressed: scanning ? null : _scanHosts,
            icon: const Icon(Icons.refresh), tooltip: 'Scan again'),
          TextButton.icon(onPressed: () => showConnectDialog(),
            icon: const Icon(Icons.add_link), label: const Text('Manual')),
        ]),
        if (connected || knownHosts.isNotEmpty) ...[
          Text('Paired devices', style: Theme.of(context).textTheme.titleSmall),
          Flexible(child: ListView(shrinkWrap: true, children: [
            for (final entry in knownHosts.entries)
              ListTile(dense: true, leading: Icon(entry.key == ip.text && connected
                ? Icons.bluetooth_connected : Icons.computer),
                title: Text(entry.value),
                subtitle: Text(entry.key == ip.text && connected ? 'Connected' :
                  discovered.any((h) => h.ip == entry.key) ? 'Available' : 'Saved device'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => showConnectDialog(savedIp: entry.key)),
          ])),
        ],
        Row(children: [
          Expanded(child: Text(scanning ? 'Searching for devices…' :
            'Available devices', style: Theme.of(context).textTheme.titleSmall)),
          if (scanning) const SizedBox.square(dimension: 16,
            child: CircularProgressIndicator(strokeWidth: 2)),
        ]),
        Expanded(child: ListView(children: [
          for (final host in discovered.where((h) => !knownHosts.containsKey(h.ip)))
            ListTile(dense: true, leading: const Icon(Icons.computer),
              title: Text(host.name), subtitle: const Text('Online · Tap to pair'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => showConnectDialog(host: host)),
          if (discovered.isEmpty && !scanning)
            const Center(child: Text('No hosts found. Scan or connect manually.')),
        ])),
        if (message != 'Connected' && message != 'Not connected')
          Text(message, maxLines: 2, overflow: TextOverflow.ellipsis),
      ]),
    )),
  ]));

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
    onGeometryChanged: () { setState(() {}); _scheduleSave(); },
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
            _editorAction(Icons.save_outlined, 'Save Preset', _saveFromEditor),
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
    final replacement = preset.instantiate(() => 'custom_${nextControlId++}');
    setState(() {
      selectedId = null;
      libraryOpen = false;
      editMode = false;
      mappingMode = false;
      menuOpen = false;
    });
    _activateMappings({}, replacement: replacement);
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
    onOpenCustom: () => setState(() => customProfilesOpen = true),
  );

  Widget _customScreen() => CustomProfilesScreen(
    profiles: savedProfiles, categories: customCategories,
    onBack: () => setState(() => customProfilesOpen = false),
    onSave: _saveProfile,
    onApply: _applyCustomProfile,
    onRename: _renameProfile,
    onDuplicate: _duplicateProfile,
    onDelete: _deleteProfile,
    onCreateCategory: _createCategory,
    onExport: _exportProfile,
    onImport: _importProfile,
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
    saveTimer?.cancel();
    unawaited(_persist());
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
