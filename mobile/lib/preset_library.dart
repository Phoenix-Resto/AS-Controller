import 'controller_canvas.dart';

/// Immutable built-in controller blueprints. Their mappings are always empty.
class ControllerPreset {
  const ControllerPreset(this.family, this.name, this.description, this.controls);
  final String family;
  final String name;
  final String description;
  final List<ControlTemplate> controls;

  /// Instantiate independent controls with fresh IDs for each import.
  List<CanvasControl> instantiate(String Function() createId) => controls.map((item) {
    final control = CanvasControl(
      id: createId(), label: item.label, kind: item.kind,
      x: item.x, y: item.y, width: item.width, height: item.height,
    );
    control.clampToCanvas();
    return control;
  }).toList();
}

class ControlTemplate {
  const ControlTemplate(this.label, this.kind, this.x, this.y,
      this.width, this.height);
  final String label;
  final ControlKind kind;
  final double x, y, width, height;
}

const presetFamilies = ['PlayStation', 'Xbox', 'Nintendo', 'PC', 'Custom'];

ControlTemplate _button(String name, double x, double y,
    [double width = .085, double height = .19]) =>
    ControlTemplate(name, ControlKind.button, x, y, width, height);
ControlTemplate _stick(double x, double y, [String label = 'Stick']) =>
    ControlTemplate(label, ControlKind.joystick, x, y, .20, .43);
ControlTemplate _pad(double x, double y) =>
    ControlTemplate('D-pad', ControlKind.dpad, x, y, .19, .39);

List<ControlTemplate> _face(List<String> names) => [
  _button(names[0], .78, .18),
  _button(names[1], .67, .38),
  _button(names[2], .89, .38),
  _button(names[3], .78, .58),
];
List<ControlTemplate> _shoulders({bool triggers = true}) => [
  _button('L1', .03, .03, .11, .14),
  _button('R1', .86, .03, .11, .14),
  if (triggers) _button('L2', .16, .03, .10, .14),
  if (triggers) _button('R2', .74, .03, .10, .14),
];
List<ControlTemplate> _menus([String left = 'Select', String right = 'Start']) => [
  _button(left, .37, .77, .11, .14),
  _button(right, .52, .77, .11, .14),
];
List<ControlTemplate> _ps({bool dualStick = false, bool home = false,
    bool touch = false}) => [
  _pad(.04, .36),
  if (dualStick) _stick(.25, .47, 'Left Stick'),
  if (dualStick) _stick(.54, .47, 'Right Stick'),
  ..._face(['△', '□', '○', '×']),
  ..._shoulders(),
  ..._menus(home ? 'Share' : 'Select', home ? 'Options' : 'Start'),
  if (home) _button('PS', .46, .88, .08, .11),
  if (touch) _button('Touchpad', .39, .22, .22, .15),
];
List<ControlTemplate> _xbox({bool classic = false}) => [
  _stick(.05, .37, 'Left Stick'), _pad(.29, .52),
  ..._face(['Y', 'X', 'B', 'A']),
  _stick(.55, .52, 'Right Stick'),
  ..._shoulders(triggers: !classic),
  ..._menus('View', 'Menu'),
  if (!classic) _button('Guide', .46, .13, .09, .14),
];
List<ControlTemplate> _nintendo(String type) => [
  if (type != 'N64') _pad(.06, .32),
  if (type == 'N64') _stick(.08, .35),
  ..._face(type == 'NES' ? ['B', 'A', 'B2', 'A2'] : ['X', 'Y', 'A', 'B']),
  if (type != 'NES') ..._shoulders(triggers: type == 'Switch Pro'),
  ..._menus(type == 'Switch Pro' ? '−' : 'Select',
      type == 'Switch Pro' ? '+' : 'Start'),
  if (type == 'N64') ...[
    _button('C↑', .58, .22), _button('C↓', .58, .46),
    _button('C←', .48, .34), _button('C→', .68, .34),
    _button('Z', .31, .04),
  ],
  if (type == 'GameCube' || type == 'Switch Pro')
    _stick(.43, .45, 'Right Stick'),
];

final List<ControllerPreset> builtInPresets = [
  ControllerPreset('PlayStation', 'PS1', 'Classic PlayStation layout', _ps()),
  ControllerPreset('PlayStation', 'PS2', 'Dual analog sticks and face buttons', _ps(dualStick: true)),
  ControllerPreset('PlayStation', 'PS3', 'Dual analog and PS button', _ps(dualStick: true, home: true)),
  ControllerPreset('PlayStation', 'PS4', 'Options, Share and touchpad', _ps(dualStick: true, home: true, touch: true)),
  ControllerPreset('PlayStation', 'PS5', 'Dual sticks, Create and touchpad', _ps(dualStick: true, home: true, touch: true)),
  ControllerPreset('Xbox', 'Xbox Classic', 'Original Xbox-inspired layout', _xbox(classic: true)),
  ControllerPreset('Xbox', 'Xbox 360', 'Dual-stick Xbox layout', _xbox()),
  ControllerPreset('Xbox', 'Xbox One', 'Xbox One-style controls', _xbox()),
  ControllerPreset('Xbox', 'Xbox Series', 'Current Xbox-style controls', _xbox()),
  ControllerPreset('Nintendo', 'NES', 'Classic two-button console layout', [
    _pad(.08, .30), _button('B', .72, .43, .10, .21),
    _button('A', .85, .32, .10, .21), ..._menus(),
  ]),
  ControllerPreset('Nintendo', 'SNES', 'Four face buttons and shoulders', _nintendo('SNES')),
  ControllerPreset('Nintendo', 'N64', 'Analog stick and C-buttons', _nintendo('N64')),
  ControllerPreset('Nintendo', 'GameCube', 'Main stick and C-stick', _nintendo('GameCube')),
  ControllerPreset('Nintendo', 'Switch Pro', 'Modern dual-stick Nintendo layout', _nintendo('Switch Pro')),
  ControllerPreset('PC', 'WASD + Mouse Buttons', 'Keyboard-inspired layout without automatic mappings', [
    _pad(.07, .31), _button('Space', .74, .57, .14, .21),
    _button('Shift', .74, .30, .14, .20),
    _button('Ctrl', .59, .51, .12, .19), ..._menus('Tab', 'Esc'),
  ]),
  ControllerPreset('PC', 'Two Players', 'Two independent directional controllers', [
    _stick(.06, .35, 'Player 1'), _stick(.73, .35, 'Player 2'),
    _button('Action 1', .33, .48, .13, .21),
    _button('Action 2', .53, .48, .13, .21),
    ..._menus(),
  ]),
  ControllerPreset('PC', 'Arcade', 'Arcade-style stick and action cluster', [
    _stick(.07, .29),
    _button('1', .54, .21), _button('2', .66, .21), _button('3', .78, .21),
    _button('4', .54, .52), _button('5', .66, .52), _button('6', .78, .52),
    ..._menus(),
  ]),
];

List<ControllerPreset> presetsForFamily(String family) =>
    builtInPresets.where((item) => item.family == family).toList();
