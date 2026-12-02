import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:as_controller/main.dart';
import 'package:as_controller/controller_canvas.dart';

void main() {
  testWidgets('home gamepad entry opens the controller workspace', (tester) async {
    await tester.pumpWidget(const AsGamepadApp());
    await tester.pump();
    await tester.tap(find.byKey(const Key('gamepad-entry')));
    await tester.pump();
    expect(find.byType(ControllerCanvas), findsOneWidget);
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

  test('rotated control still uses normalized geometry and same input identifiers', () {
    final control = CanvasControl(id: 'direction2', label: 'D-pad',
    kind: ControlKind.dpad, x: 0.65, y: 0.55,
    width: 0.25, height: 0.35, rotation: 0.2617993877991494);
    control.clampToCanvas();
    expect(control.inputIds, [
    'direction2_up', 'direction2_down',
    'direction2_left', 'direction2_right',
  ]);
    expect(control.rotation, greaterThan(0));
    expect(control.x + control.width, lessThanOrEqualTo(1));
  });
}
