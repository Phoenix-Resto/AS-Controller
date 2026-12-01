import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:as_controller/in_app_keyboard.dart';

void main() {
  testWidgets('PIN keyboard uses buttons rather than TextFields', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Builder(
      builder: (context) => ElevatedButton(
        onPressed: () => showInAppKeyboard(context,
          title: 'PIN', numeric: true, maxLength: 6),
        child: const Text('Open'))))));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(find.text('PIN'), findsOneWidget);
    await tester.tap(find.text('1'));
    await tester.pump();
    expect(find.text('1'), findsWidgets);
  });
}
