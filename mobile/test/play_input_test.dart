import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:as_controller/digital_input_tracker.dart';
import 'package:as_controller/controller_canvas.dart';

void main() {
  test('multiple fingers on the same button emit one press and release', () {
    final tracker = DigitalInputTracker();
    final events = <String>[];
    void down(String id) => events.add('down:$id');
    void up(String id) => events.add('up:$id');
    tracker.update(1, {'A'}, onDown: down, onUp: up);
    tracker.update(2, {'A'}, onDown: down, onUp: up);
    tracker.end(1, onUp: up);
    expect(events, ['down:A']);
    tracker.end(2, onUp: up);
    expect(events, ['down:A', 'up:A']);
  });

  test('diagonals and joystick direction transitions never stick', () {
    final tracker = DigitalInputTracker();
    final events = <String>[];
    void down(String id) => events.add('down:$id');
    void up(String id) => events.add('up:$id');
    tracker.update(1, {'up', 'right'}, onDown: down, onUp: up);
    tracker.update(1, {'right', 'down'}, onDown: down, onUp: up);
    expect(tracker.active, {'right', 'down'});
    tracker.clear(onUp: up);
    expect(tracker.isEmpty, isTrue);
    expect(events.where((e) => e == 'down:right').length, 1);
    expect(events.where((e) => e == 'up:right').length, 1);
    expect(events.where((e) => e == 'up:up').length, 1);
    expect(events.where((e) => e == 'up:down').length, 1);
  });

  testWidgets('play mode long hold stays pressed; disable releases it', (tester) async {
    final events = <String>[];
    var enabled = true;
    late StateSetter rebuild;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: StatefulBuilder(
      builder: (context, setState) {
        rebuild = setState;
        return ControllerCanvas(
          controls: [CanvasControl(id: 'cross', label: '×',
            kind: ControlKind.button, x: .2, y: .2,
            width: .5, height: .5)],
          editMode: false,
          inputEnabled: enabled,
          mappings: const {'cross': 'SPACE'},
          held: const {}, selectedId: null,
          onSelect: (_) {}, onGeometryChanged: () {},
          onDown: (key) => events.add('down:$key'),
          onUp: (key) => events.add('up:$key'),
        );
      },
    ))));
    final finger = await tester.startGesture(tester.getCenter(find.byKey(const ValueKey('cross'))));
    await tester.pump(const Duration(seconds: 3));
    expect(events, ['down:cross']);
    rebuild(() => enabled = false);
    await tester.pump();
    expect(events, ['down:cross', 'up:cross']);
    await finger.up();
    await tester.pump();
    expect(events.length, 2);
  });

  testWidgets('simultaneous independent touches release independently', (tester) async {
    final events = <String>[];
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: ControllerCanvas(
      controls: [
        CanvasControl(id: 'first', label: 'A', kind: ControlKind.button,
          x: .05, y: .2, width: .35, height: .5),
        CanvasControl(id: 'second', label: 'B', kind: ControlKind.button,
          x: .6, y: .2, width: .35, height: .5),
      ],
      editMode: false,
      mappings: const {'first':'W', 'second':'D'},
      held: const {}, selectedId: null,
      onSelect: (_) {}, onGeometryChanged: () {},
      onDown: (key) => events.add('down:$key'),
      onUp: (key) => events.add('up:$key'),
    ))));
    final first = await tester.startGesture(tester.getCenter(find.byKey(const ValueKey('first'))),
      pointer: 10);
    final second = await tester.startGesture(tester.getCenter(find.byKey(const ValueKey('second'))),
      pointer: 11);
    expect(events, containsAll(['down:first', 'down:second']));
    await first.up();
    expect(events, contains('up:first'));
    expect(events, isNot(contains('up:second')));
    await second.up();
    expect(events.last, 'up:second');
  });
}
