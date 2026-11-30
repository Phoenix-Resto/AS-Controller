import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:as_controller/main.dart';
import 'package:as_controller/controller_canvas.dart';

void main() {
  testWidgets('pairing screen displays connection fields', (tester) async {
    await tester.pumpWidget(const AsGamepadApp());
    expect(find.text('AS Gamepad'), findsOneWidget);
    expect(find.text('Gamepad'), findsOneWidget);
    expect(find.text('Available Devices'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  test('default canvas preserves Phase 1 directional IDs', () {
    final defaults = initialControls();
    final inputs = defaults.expand((c) => c.inputIds).toSet();
    for (final id in ['up', 'down', 'left', 'right',
      'a', 'b', 'x', 'y', 'l1', 'r1', 'start', 'select']) {
      expect(inputs, contains(id));
    }
  });

  test('control geometry stays inside normalized canvas', () {
    final control = CanvasControl(id: 'new', label: 'New',
      kind: ControlKind.button, x: 0.95, y: -0.5,
      width: 0.3, height: 0.3);
    control.clampToCanvas();
    expect(control.x + control.width, lessThanOrEqualTo(1));
    expect(control.y, greaterThanOrEqualTo(0));
  });
}
