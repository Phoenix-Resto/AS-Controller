import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:as_controller/in_app_keyboard.dart';

void main() {
  testWidgets('PIN keyboard uses buttons rather than TextFields', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Builder(
      builder: (context) => ElevatedButton(
        onPressed: () => showInAppKeyboard(context,
          title: 'PIN', numeric: true, maxLength: 6),
        child: const Icon(Icons.keyboard))))));
    await tester.tap(find.byIcon(Icons.keyboard));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(find.byType(InAppKeyboardPanel), findsOneWidget);
    await tester.tap(find.byKey(const Key('keyboard-1')));
    await tester.pump();
    expect(find.byKey(const Key('keyboard-1')), findsWidgets);
  });
}
