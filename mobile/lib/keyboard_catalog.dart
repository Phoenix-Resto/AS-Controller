/// Canonical keyboard IDs shared with the Windows receiver.
/// No duplicate aliases: SHIFT/CTRL/ALT are the left-side keys.
class KeyboardKeyOption {
  const KeyboardKeyOption(this.id, this.label, this.group);
  final String id;
  final String label;
  final String group;
}

const keyboardGroups = <String>[
  'Gaming', 'Letters', 'Numbers', 'Function', 'Modifiers',
  'Navigation', 'Numpad', 'Symbols', 'System',
];

List<KeyboardKeyOption> buildKeyboardCatalog(Iterable<String> hostKeys) {
  final supported = hostKeys.toSet();
  final keys = <KeyboardKeyOption>[];
  void add(String id, String label, String group) {
    if (supported.contains(id) && !keys.any((k) => k.id == id && k.group == group)) {
      keys.add(KeyboardKeyOption(id, label, group));
    }
  }

  for (final id in <String>['W', 'A', 'S', 'D', 'UP', 'LEFT', 'DOWN', 'RIGHT',
    'SPACE', 'ENTER', 'ESC', 'TAB', 'SHIFT', 'CTRL', 'ALT', 'Q', 'E', 'R', 'F']) {
    add(id, keyboardLabel(id), 'Gaming');
  }
  for (final code in 'ABCDEFGHIJKLMNOPQRSTUVWXYZ'.split('')) {
    add(code, code, 'Letters');
  }
  for (var n = 0; n <= 9; n++) { add('$n', '$n', 'Numbers'); }
  for (var n = 1; n <= 24; n++) { add('F$n', 'F$n', 'Function'); }
  for (final id in ['SHIFT', 'RSHIFT', 'CTRL', 'RCTRL', 'ALT', 'RALT']) {
    add(id, keyboardLabel(id), 'Modifiers');
  }
  for (final id in ['UP', 'DOWN', 'LEFT', 'RIGHT', 'HOME', 'END',
    'PAGEUP', 'PAGEDOWN', 'INSERT', 'DELETE', 'BACKSPACE']) {
    add(id, keyboardLabel(id), 'Navigation');
  }
  for (var n = 0; n <= 9; n++) {
    add('NUM$n', 'Numpad $n', 'Numpad');
  }
  for (final id in ['NUMENTER', 'NUMDECIMAL', 'NUMADD', 'NUMSUBTRACT',
    'NUMMULTIPLY', 'NUMDIVIDE']) { add(id, keyboardLabel(id), 'Numpad'); }
  for (final id in ['MINUS', 'EQUALS', 'LBRACKET', 'RBRACKET', 'SEMICOLON',
    'APOSTROPHE', 'COMMA', 'PERIOD', 'SLASH', 'BACKSLASH', 'GRAVE']) {
    add(id, keyboardLabel(id), 'Symbols');
  }
  for (final id in ['ESC', 'TAB', 'ENTER', 'SPACE', 'CAPSLOCK', 'NUMLOCK',
    'SCROLLLOCK', 'PRINTSCREEN', 'PAUSE', 'LWIN', 'RWIN', 'APPS']) {
    add(id, keyboardLabel(id), 'System');
  }
  return keys;
}

String keyboardLabel(String id) => const <String, String>{
  'UP': 'Arrow Up', 'DOWN': 'Arrow Down',
  'LEFT': 'Arrow Left', 'RIGHT': 'Arrow Right',
  'SPACE': 'Space', 'ENTER': 'Enter', 'ESC': 'Escape',
  'TAB': 'Tab', 'SHIFT': 'Left Shift', 'RSHIFT': 'Right Shift',
  'CTRL': 'Left Ctrl', 'RCTRL': 'Right Ctrl',
  'ALT': 'Left Alt', 'RALT': 'Right Alt',
  'BACKSPACE': 'Backspace', 'HOME': 'Home', 'END': 'End',
  'PAGEUP': 'Page Up', 'PAGEDOWN': 'Page Down',
  'INSERT': 'Insert', 'DELETE': 'Delete',
  'NUMENTER': 'Numpad Enter', 'NUMDECIMAL': 'Numpad Decimal',
  'NUMADD': 'Numpad +', 'NUMSUBTRACT': 'Numpad −',
  'NUMMULTIPLY': 'Numpad ×', 'NUMDIVIDE': 'Numpad ÷',
  'MINUS': '-', 'EQUALS': '=', 'LBRACKET': '[',
  'RBRACKET': ']', 'SEMICOLON': ';', 'APOSTROPHE': "'",
  'COMMA': ',', 'PERIOD': '.', 'SLASH': '/',
  'BACKSLASH': '\\', 'GRAVE': '`', 'CAPSLOCK': 'Caps Lock',
  'NUMLOCK': 'Num Lock', 'SCROLLLOCK': 'Scroll Lock',
  'PRINTSCREEN': 'Print Screen', 'PAUSE': 'Pause',
  'LWIN': 'Left Windows', 'RWIN': 'Right Windows',
  'APPS': 'Application Menu',
}[id] ?? id;
