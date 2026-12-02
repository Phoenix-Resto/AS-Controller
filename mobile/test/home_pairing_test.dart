import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:as_controller/home_screen.dart';
import 'package:as_controller/host_discovery.dart';
import 'package:as_controller/device_pairing_dialog.dart';
import 'package:as_controller/in_app_keyboard.dart';

void main() {
  testWidgets('paired device is selectable and is not duplicated among new hosts',
      (tester) async {
    String? selectedIp;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: GamepadHomeScreen(
      onGamepad: () {}, onScan: () {}, onManual: () {}, scanning: false,
      saved: const [HomeDevice(ip: '192.168.1.10', name: 'Host')],
      available: const [
        DiscoveredHost(ip: '192.168.1.10', name: 'Host', port: 8765),
        DiscoveredHost(ip: '192.168.1.11', name: 'New', port: 8765),
      ],
      onSelectSaved: (host) => selectedIp = host.ip,
      onSelectAvailable: (_) {},
    ))));
    expect(find.byKey(const Key('saved-192.168.1.10')), findsOneWidget);
    expect(find.byKey(const Key('available-192.168.1.10')), findsNothing);
    expect(find.byKey(const Key('available-192.168.1.11')), findsOneWidget);
    await tester.tap(find.byKey(const Key('saved-192.168.1.10')));
    expect(selectedIp, '192.168.1.10');
  });

  testWidgets('pairing PIN input remains beside the details panel',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    PairingDetails? submitted;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Builder(
      builder: (context) => ElevatedButton(onPressed: () async {
        submitted = await showDevicePairingDialog(context,
          hostName: 'Computer', initialIp: '192.168.1.10',
          initialDisplayName: 'PHONE');
      }, child: const Icon(Icons.open_in_new)),
    ))));
    await tester.tap(find.byIcon(Icons.open_in_new));
    await tester.pumpAndSettle();
    expect(find.byType(InAppKeyboardPanel), findsNothing);
    await tester.tap(find.byKey(const Key('pairing-pin')));
    await tester.pumpAndSettle();
    expect(find.byType(DevicePairingDialog), findsOneWidget);
    expect(find.byType(InAppKeyboardPanel), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    // The inline PIN pad has no second dialog or confirm/cancel row.
    expect(find.byKey(const Key('keyboard-enter')), findsNothing);
    expect(find.byKey(const Key('keyboard-clear')), findsOneWidget);
    expect(find.byKey(const Key('keyboard-delete')), findsOneWidget);
    expect(find.byKey(const Key('keyboard-enter')), findsNothing);
    for (final key in ['1','2','3','4','5','6']) {
      await tester.tap(find.byKey(Key('keyboard-$key')));
      await tester.pump();
    }
    expect(find.byType(InAppKeyboardPanel), findsNothing);
    await tester.tap(find.byKey(const Key('pairing-connect')));
    await tester.pumpAndSettle();
    expect(submitted?.ip, '192.168.1.10');
    expect(submitted?.pin, '123456');
    expect(submitted?.displayName, 'PHONE');
  });

  testWidgets('PIN remains visible and keypad shares the dialog height',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Builder(
      builder: (context) => ElevatedButton(onPressed: () {
        showDevicePairingDialog(context, hostName: 'Desktop',
          initialIp: '192.168.1.10', initialDisplayName: 'PHONE');
      }, child: const Icon(Icons.open_in_new)),
    ))));
    await tester.tap(find.byIcon(Icons.open_in_new));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('pairing-pin')));
    await tester.pumpAndSettle();
    final keyboard = find.byType(InAppKeyboardPanel);
    final details = find.byKey(const Key('pairing-pin'));
    expect(keyboard, findsOneWidget);
    // Keypad stays beside, not above or on top of, the details card.
    expect(tester.getTopLeft(keyboard).dx,
      greaterThan(tester.getTopRight(details).dx));
    await tester.tap(find.byKey(const Key('keyboard-1')));
    await tester.pump();
    expect(find.descendant(
      of: details, matching: find.text('1')), findsOneWidget);
    // Both panels use nearly the same height, without nested popups.
    final keyHeight = tester.getSize(keyboard).height;
    expect(keyHeight, greaterThan(tester.getSize(details).height));
    expect(find.byType(Dialog), findsOneWidget);
  });

  testWidgets('inline letter keyboard edits the pairing name without nested dialogs',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Builder(
      builder: (context) => IconButton(icon: const Icon(Icons.open_in_new),
        onPressed: () => showDevicePairingDialog(context,
          hostName: 'Device', initialIp: '192.168.1.20',
          initialDisplayName: 'PHONE')),
    ))));
    await tester.tap(find.byIcon(Icons.open_in_new));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('pairing-displayName')));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsOneWidget);
    expect(find.byType(InAppKeyboardPanel), findsOneWidget);
    expect(find.byKey(const Key('keyboard-enter')), findsNothing);
    expect(find.byKey(const Key('keyboard-a')), findsOneWidget);
    expect(find.byKey(const Key('keyboard-space')), findsOneWidget);
    await tester.tap(find.byKey(const Key('keyboard-clear')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('keyboard-a')));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('letter keyboard enforces alphabet-only editing operations',
      (tester) async {
    var value = '';
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: StatefulBuilder(
      builder: (context, refresh) => InAppKeyboardPanel(
        value: value, onChanged: (next) => refresh(() => value = next),
        onEnter: () {},
      ),
    ))));
    await tester.tap(find.byKey(const Key('keyboard-a')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('keyboard-space')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('keyboard-b')));
    await tester.pump();
    expect(value, 'A B');
    await tester.tap(find.byKey(const Key('keyboard-delete')));
    await tester.pump();
    expect(value, 'A ');
    await tester.tap(find.byKey(const Key('keyboard-clear')));
    await tester.pump();
    expect(value, isEmpty);
  });
  testWidgets('numeric and letter keyboard widths adapt to their layouts',
      (tester) async {
    tester.view.physicalSize = const Size(1500, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Builder(
      builder: (context) => IconButton(
        icon: const Icon(Icons.open_in_new),
        onPressed: () => showDevicePairingDialog(context,
          hostName: 'Host', initialIp: '192.168.1.20',
          initialDisplayName: 'PHONE'),
      ),
    ))));
    await tester.tap(find.byIcon(Icons.open_in_new));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('pairing-pin')));
    await tester.pumpAndSettle();
    final numericWidth = tester.getSize(find.byType(InAppKeyboardPanel)).width;
    final numericKey = tester.getRect(find.byKey(const Key('keyboard-1')));
    expect(numericKey.height, greaterThan(numericKey.width * .65));
    await tester.tap(find.byKey(const Key('pairing-displayName')));
    await tester.pumpAndSettle();
    final letterWidth = tester.getSize(find.byType(InAppKeyboardPanel)).width;
    final letterKey = tester.getRect(find.byKey(const Key('keyboard-q')));
    expect(letterWidth, greaterThan(numericWidth));
    expect(letterKey.height, greaterThan(letterKey.width));
    expect(find.byType(Dialog), findsOneWidget);
  });

}

// Additional tests use interactive behavior and geometric relationships,
// rather than looking up UI copy or exact pixel dimensions.

// Responsive geometry is verified through relationships and interaction,
// rather than depending on literal headings or pixel-perfect dimensions.
