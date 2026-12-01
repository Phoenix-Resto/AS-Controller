import 'package:flutter/material.dart';

/// Compact input board. It intentionally never requests the platform IME.
class InAppKeyboard extends StatefulWidget {
  const InAppKeyboard({super.key, required this.initialValue, required this.title,
    this.numeric = false, this.includeDigits = false, this.maxLength = 32});
  final String initialValue;
  final String title;
  final bool numeric;
  final bool includeDigits;
  final int maxLength;

  @override
  State<InAppKeyboard> createState() => _InAppKeyboardState();
}

class _InAppKeyboardState extends State<InAppKeyboard> {
  late String value;
  @override
  void initState() {
    super.initState();
    value = widget.initialValue.toUpperCase();
  }

  void key(String character) {
    setState(() {
      if (character == '⌫') {
        if (value.isNotEmpty) { value = value.substring(0, value.length - 1); }
      } else if (character == 'CLEAR') {
        value = '';
      } else if (value.length < widget.maxLength) {
        value += character;
      }
    });
  }

  Widget keyButton(String character, {String? label}) => Expanded(
    child: Padding(padding: const EdgeInsets.all(2), child: OutlinedButton(
      onPressed: () => key(character),
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 2)),
      child: FittedBox(child: Text(label ?? character)),
    )),
  );

  @override
  Widget build(BuildContext context) {
    final rows = widget.numeric
        ? <List<String>>[['1','2','3'],['4','5','6'],['7','8','9'],['CLEAR','0','⌫']]
        : <List<String>>[
            ['Q','W','E','R','T','Y','U','I','O','P'],
            ['A','S','D','F','G','H','J','K','L'],
            ['Z','X','C','V','B','N','M'],
            if (widget.includeDigits) ['0','1','2','3','4','5','6','7','8','9'],
            ['SPACE','⌫','CLEAR'],
          ];
    return AlertDialog(
      title: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      content: SizedBox(width: MediaQuery.sizeOf(context).width * .55,
        child: SingleChildScrollView(child: Column(
          mainAxisSize: MainAxisSize.min, children: [
            Container(width: double.infinity, padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(8)),
              child: Text(value.isEmpty ? ' ' : value,
                textAlign: TextAlign.center, maxLines: 1,
                overflow: TextOverflow.ellipsis)),
            const SizedBox(height: 8),
            for (final row in rows) Row(children: [
              for (final item in row) keyButton(item == 'SPACE' ? ' ' : item,
                label: item == 'SPACE' ? 'SPACE' : item),
            ]),
          ],
        ))),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, value.trim()),
          child: const Text('Enter')),
      ],
    );
  }
}

Future<String?> showInAppKeyboard(BuildContext context, {
    required String title, String initialValue = '', bool numeric = false,
    int maxLength = 32, bool includeDigits = false}) => showDialog<String>(context: context,
  builder: (_) => Align(alignment: Alignment.centerRight,
    child: SafeArea(child: InAppKeyboard(title: title, initialValue: initialValue,
      numeric: numeric, includeDigits: includeDigits, maxLength: maxLength))));
