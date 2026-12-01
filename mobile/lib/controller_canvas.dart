import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Positions and sizes are fractions of the available canvas (0..1).
enum ControlKind { button, joystick, dpad }

class CanvasControl {
  CanvasControl({required this.id, required this.label, required this.kind,
    required this.x, required this.y, required this.width, required this.height,
    this.rotation = 0});

  final String id;
  String label;
  final ControlKind kind;
  double x, y, width, height;
  double rotation;

  List<String> get inputIds {
    if (kind == ControlKind.button) return [id];
    final prefix = id == 'move' ? '' : '${id}_';
    return ['${prefix}up', '${prefix}down',
      '${prefix}left', '${prefix}right'];
  }

  void clampToCanvas() {
    width = width.clamp(0.08, 1.0).toDouble();
    height = height.clamp(0.12, 1.0).toDouble();
    x = x.clamp(0.0, 1.0 - width).toDouble();
    y = y.clamp(0.0, 1.0 - height).toDouble();
  }
}

/// Default canvas retains exactly the original Phase 1 control IDs.
List<CanvasControl> initialControls() => [
  CanvasControl(id: 'move', label: 'Movement', kind: ControlKind.joystick,
      x: 0.035, y: 0.27, width: 0.23, height: 0.53),
  CanvasControl(id: 'y', label: 'Y', kind: ControlKind.button,
      x: 0.79, y: 0.19, width: 0.085, height: 0.19),
  CanvasControl(id: 'x', label: 'X', kind: ControlKind.button,
      x: 0.68, y: 0.39, width: 0.085, height: 0.19),
  CanvasControl(id: 'b', label: 'B', kind: ControlKind.button,
      x: 0.90, y: 0.39, width: 0.085, height: 0.19),
  CanvasControl(id: 'a', label: 'A', kind: ControlKind.button,
      x: 0.79, y: 0.61, width: 0.085, height: 0.19),
  CanvasControl(id: 'l1', label: 'L1', kind: ControlKind.button,
      x: 0.035, y: 0.045, width: 0.115, height: 0.16),
  CanvasControl(id: 'r1', label: 'R1', kind: ControlKind.button,
      x: 0.845, y: 0.045, width: 0.115, height: 0.16),
  CanvasControl(id: 'select', label: 'Select', kind: ControlKind.button,
      x: 0.37, y: 0.76, width: 0.11, height: 0.16),
  CanvasControl(id: 'start', label: 'Start', kind: ControlKind.button,
      x: 0.52, y: 0.76, width: 0.11, height: 0.16),
];

/// A control's pointer history stays local: multiple buttons and joysticks
/// respond to separate fingers without Flutter gesture-arena competition.
class ControllerCanvas extends StatefulWidget {
  const ControllerCanvas({super.key, required this.controls,
    required this.editMode, this.mappingMode = false, this.onMapControl,
    required this.mappings, required this.held,
    required this.selectedId, required this.onSelect,
    required this.onGeometryChanged, required this.onDown,
    required this.onUp});

  final List<CanvasControl> controls;
  final bool editMode;
  final bool mappingMode;
  final ValueChanged<CanvasControl>? onMapControl;
  final Map<String, String> mappings;
  final Set<String> held;
  final String? selectedId;
  final ValueChanged<String> onSelect;
  final VoidCallback onGeometryChanged;
  final ValueChanged<String> onDown;
  final ValueChanged<String> onUp;

  @override
  State<ControllerCanvas> createState() => _ControllerCanvasState();
}

class _ControllerCanvasState extends State<ControllerCanvas> {
  final Map<String, Map<int, Set<String>>> activePointers = {};

  @override
  void didUpdateWidget(covariant ControllerCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((widget.editMode || widget.mappingMode) &&
        !(oldWidget.editMode || oldWidget.mappingMode)) {
      _releaseAllPointers();
    }
  }

  void _releaseAllPointers() {
    for (final entries in activePointers.values) {
      for (final pressed in entries.values) {
        for (final key in pressed) { widget.onUp(key); }
      }
    }
    activePointers.clear();
  }

  @override
  void dispose() {
    _releaseAllPointers();
    super.dispose();
  }

  String _directionId(CanvasControl control, String direction) =>
      control.id == 'move' ? direction : '${control.id}_$direction';

  Set<String> _directions(CanvasControl control, Offset local, Size size) {
    if (control.kind == ControlKind.button) return {control.id};
    final dx = (local.dx - size.width / 2) / (size.width / 2);
    final dy = (local.dy - size.height / 2) / (size.height / 2);
    if (math.sqrt(dx * dx + dy * dy) < 0.24) return {};
    final direction = <String>{};
    // Digital 8-way output: pressing a diagonal holds two keyboard keys.
    if (dy < -0.36) direction.add(_directionId(control, 'up'));
    if (dy > 0.36) direction.add(_directionId(control, 'down'));
    if (dx < -0.36) direction.add(_directionId(control, 'left'));
    if (dx > 0.36) direction.add(_directionId(control, 'right'));
    if (direction.isEmpty) {
      if (dx.abs() > dy.abs()) {
        direction.add(_directionId(control, dx < 0 ? 'left' : 'right'));
      } else {
        direction.add(_directionId(control, dy < 0 ? 'up' : 'down'));
      }
    }
    return direction;
  }

  void _pointer(CanvasControl control, int pointer, Offset local, Size size) {
    final byPointer = activePointers.putIfAbsent(control.id, () => {});
    final before = byPointer[pointer] ?? <String>{};
    final after = _directions(control, local, size);
    for (final key in before.difference(after)) {
      if (!byPointer.entries.any((e) => e.key != pointer && e.value.contains(key))) {
        widget.onUp(key);
      }
    }
    for (final key in after.difference(before)) {
      if (!byPointer.entries.any((e) => e.key != pointer && e.value.contains(key))) {
        widget.onDown(key);
      }
    }
    byPointer[pointer] = after;
  }

  void _endPointer(CanvasControl control, int pointer) {
    final before = activePointers[control.id]?.remove(pointer) ?? {};
    for (final key in before) {
      if (!(activePointers[control.id]?.values.any((keys) => keys.contains(key)) ?? false)) {
        widget.onUp(key);
      }
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final area = Size(constraints.maxWidth, constraints.maxHeight);
      return SizedBox.expand(
        child: ClipRect(
          child: Stack(children: [
            if (widget.editMode) ...[
              Positioned.fill(child: IgnorePointer(child: CustomPaint(
                painter: _GridPainter(),
              ))),
            ],
            for (final control in widget.controls)
              Positioned(
                key: ValueKey(control.id),
                left: control.x * area.width,
                top: control.y * area.height,
                width: control.width * area.width,
                height: control.height * area.height,
                child: _controlWidget(control, area),
              ),
          ]),
        ),
      );
    },
  );

  Widget _directionLabel(CanvasControl control, String direction,
      String symbol, Alignment alignment) {
    final id = _directionId(control, direction);
    final showKey = widget.mappingMode || widget.editMode;
    return Align(alignment: alignment, child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(symbol, style: const TextStyle(fontWeight: FontWeight.bold)),
        if (showKey) Text(widget.mappings[id] ?? '—',
          style: const TextStyle(fontSize: 11, color: Colors.amberAccent)),
      ]),
    ));
  }

  Widget _controlWidget(CanvasControl control, Size area) {
    final chosen = widget.editMode && widget.selectedId == control.id;
    final mappedCount = control.inputIds.where(widget.mappings.containsKey).length;
    final isHeld = control.inputIds.any(widget.held.contains);
    final content = Container(
      decoration: BoxDecoration(
        shape: control.kind == ControlKind.joystick
            ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: control.kind == ControlKind.joystick
            ? null : BorderRadius.circular(16),
        color: isHeld ? const Color(0xFF2764C5) : const Color(0xFF283C57),
        border: Border.all(
          width: chosen ? 2.5 : 1.5,
          color: chosen ? Colors.tealAccent : mappedCount == 0
              ? Colors.orangeAccent : const Color(0xFF8097B6),
        ),
      ),
      child: Stack(fit: StackFit.expand, children: [
        if (control.kind == ControlKind.joystick)
          Center(child: FractionallySizedBox(widthFactor: 0.43,
            heightFactor: 0.43,
            child: DecoratedBox(decoration: BoxDecoration(
              color: const Color(0xFF526F96), shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFFC2D3EA)),
            )),
          )),
        if (control.kind != ControlKind.button)
          ...[
            _directionLabel(control, 'up', '↑', Alignment.topCenter),
            _directionLabel(control, 'down', '↓', Alignment.bottomCenter),
            _directionLabel(control, 'left', '←', Alignment.centerLeft),
            _directionLabel(control, 'right', '→', Alignment.centerRight),
          ]
        else
          Padding(padding: const EdgeInsets.all(3),
            child: FittedBox(fit: BoxFit.scaleDown,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(control.label, style: const TextStyle(
                  fontSize: 24, fontWeight: FontWeight.w700)),
                if (widget.editMode || widget.mappingMode)
                  Text(widget.mappings[control.id] ?? 'Unmapped',
                    style: const TextStyle(fontSize: 12)),
              ]),
            ),
          ),
      ]),
    );

    if (widget.mappingMode) {
      // In Mapping Mode, taps and long-presses select a control; no key
      // events are sent to Windows, even on a long hold.
      return Transform.rotate(angle: control.rotation, child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => widget.onMapControl?.call(control),
        onLongPress: () => widget.onMapControl?.call(control),
        child: content,
      ));
    }
    if (!widget.editMode) {
      return Transform.rotate(angle: control.rotation, child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (event) => _pointer(control, event.pointer,
          event.localPosition, Size(control.width * area.width,
            control.height * area.height)),
        onPointerMove: (event) => _pointer(control, event.pointer,
          event.localPosition, Size(control.width * area.width,
            control.height * area.height)),
        onPointerUp: (event) => _endPointer(control, event.pointer),
        onPointerCancel: (event) => _endPointer(control, event.pointer),
        child: content,
      ));
    }
    return Transform.rotate(angle: control.rotation, child: Stack(children: [
      Positioned.fill(child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => widget.onSelect(control.id),
        onPanStart: (_) => widget.onSelect(control.id),
        onPanUpdate: (details) {
          control.x += details.delta.dx / area.width;
          control.y += details.delta.dy / area.height;
          control.clampToCanvas();
          widget.onGeometryChanged();
        },
        child: content,
      )),
      if (chosen) Align(alignment: Alignment.bottomRight,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanUpdate: (details) {
            control.width += details.delta.dx / area.width;
            control.height += details.delta.dy / area.height;
            control.clampToCanvas();
            widget.onGeometryChanged();
          },
          child: Container(
            decoration: const BoxDecoration(color: Colors.teal,
              borderRadius: BorderRadius.all(Radius.circular(6))),
            padding: const EdgeInsets.all(5),
            child: const Icon(Icons.open_in_full, size: 18),
          ),
        ),
      ),
    ]));
  }
}

class _GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.white.withValues(alpha: 0.07)
      ..strokeWidth = 0.6;
    for (var n = 1; n < 10; n++) {
      final x = size.width * n / 10;
      final y = size.height * n / 10;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
