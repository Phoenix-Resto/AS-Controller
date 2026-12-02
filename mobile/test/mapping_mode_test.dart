import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:as_controller/controller_canvas.dart';
import 'package:as_controller/keyboard_catalog.dart';

void main() {
  test('catalog includes categorized keys supported by the receiver', () {
    final options = buildKeyboardCatalog([
      'W', 'SPACE', 'SHIFT', 'RSHIFT', 'NUMENTER', 'F13',
    ]);
    expect(options.where((k) => k.id == 'W' && k.group == 'Letters'),
      isNotEmpty);
    expect(options.where((k) => k.id == 'W' && k.group == 'Gaming'),
      isNotEmpty);
    expect(options.where((k) => k.id == 'NUMENTER'), isNotEmpty);
    expect(keyboardLabel('RSHIFT'), 'Right Shift');
    expect(options.where((k) => k.id == 'NOT_SUPPORTED'), isEmpty);
  });

  testWidgets('mapping tap never sends keyboard input', (tester) async {
    var downs = 0;
    var ups = 0;
    String? selected;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body:
      ControllerCanvas(
        controls: [CanvasControl(id: 'cross', label: '×',
          kind: ControlKind.button, x: .15, y: .15,
          width: .45, height: .55)],
        editMode: false,
        mappingMode: true,
        onMapControl: (control) => selected = control.id,
        mappings: const {}, held: const {}, selectedId: null,
        onSelect: (_) {}, onGeometryChanged: () {},
        onDown: (_) => downs++, onUp: (_) => ups++,
      ),
    )));
    await tester.tap(find.byKey(const ValueKey('cross')));
    await tester.pump();
    expect(selected, 'cross');
    expect(downs, 0);
    expect(ups, 0);
  });
}
