import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'app_surface.dart';

enum InAppKeyboardType { letters, numbers, address }

/// Embeddable keyboard panel: callers control the value and the surrounding layout.
/// It never focuses a TextField or invokes the Android IME.
class InAppKeyboardPanel extends StatelessWidget {
  const InAppKeyboardPanel({super.key, required this.value,
    required this.onChanged, required this.onEnter, this.onCancel,
    this.type = InAppKeyboardType.letters, this.maxLength = 32,
    this.includeDigits = false, this.title = '',
    this.showActions = true,
    this.keyPadding = const EdgeInsets.all(2), this.keyStyle});

  final String value;
  final ValueChanged<String> onChanged;
  final VoidCallback onEnter;
  final VoidCallback? onCancel;
  final InAppKeyboardType type;
  final int maxLength;
  final bool includeDigits;
  final String title;
  final bool showActions;
  final EdgeInsetsGeometry keyPadding;
  final ButtonStyle? keyStyle;

  List<List<String>> get rows => switch (type) {
    InAppKeyboardType.numbers => [
      ['1', '2', '3'], ['4', '5', '6'], ['7', '8', '9'],
      ['CLEAR', '0', 'DELETE'],
    ],
    InAppKeyboardType.address => [
      ['1', '2', '3'], ['4', '5', '6'], ['7', '8', '9'],
      ['.', '0', 'DELETE'], ['CLEAR'],
    ],
    InAppKeyboardType.letters => [
      'QWERTYUIOP'.split(''), 'ASDFGHJKL'.split(''),
      'ZXCVBNM'.split(''),
      if (includeDigits) '0123456789'.split(''),
      ['SPACE', 'DELETE', 'CLEAR'],
    ],
  };

  void _handle(String key) {
    if (key == 'DELETE') {
      if (value.isNotEmpty) onChanged(value.substring(0, value.length - 1));
    } else if (key == 'CLEAR') {
      onChanged('');
    } else if (value.length < maxLength) {
      onChanged(value + (key == 'SPACE' ? ' ' : key));
    }
  }

  /// Each row consumes the same share of the available keyboard height.
  /// A key consumes its share of the row width and the full row height,
  /// avoiding the thin horizontal strips produced by a square-key constraint.
  Widget _row(BuildContext context, List<String> values, int index) {
    final isLetters = type == InAppKeyboardType.letters;
    final inset = isLetters && index == 1 ? 0.5 :
        isLetters && index == 2 ? 1.5 : 0.0;
    // Padding is proportional to the allocated key cell, not to the screen.
    return Expanded(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (inset > 0) Spacer(flex: (inset * 2).round()),
        for (final symbol in values)
          Expanded(flex: 2, child: LayoutBuilder(builder: (ctx, cell) {
            final gutter = math.min(cell.maxWidth, cell.maxHeight) * .055;
            return Padding(
              padding: EdgeInsets.all(gutter),
              child: FilledButton(
                key: Key('keyboard-${symbol.toLowerCase()}'),
                onPressed: () => _handle(symbol),
                style: keyStyle ?? FilledButton.styleFrom(
                  minimumSize: Size.zero,
                  padding: EdgeInsets.zero,
                  backgroundColor:
                      Theme.of(context).colorScheme.surfaceContainerHigh,
                  foregroundColor: Theme.of(context).colorScheme.onSurface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(
                      math.min(cell.maxWidth, cell.maxHeight) * .11),
                  ),
                ),
                child: FittedBox(fit: BoxFit.scaleDown,
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: gutter),
                    child: Text(switch (symbol) {
                      'DELETE' => '⌫', 'CLEAR' => 'Clear',
                      'SPACE' => 'Space', _ => symbol,
                    }, style: Theme.of(context).textTheme.headlineSmall),
                  ),
                ),
              ),
            );
          })),
        if (inset > 0) Spacer(flex: (inset * 2).round()),
      ],
    ));
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, space) => AppSurface(
      padding: EdgeInsets.all(
          math.min(space.maxWidth, space.maxHeight) * .018),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showActions && title.isNotEmpty)
            Text(title, style: Theme.of(context).textTheme.titleSmall),
          Expanded(child: Column(children: [
            for (var i = 0; i < rows.length; i++)
              _row(context, rows[i], i),
          ])),
          if (showActions)
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              if (onCancel != null) TextButton(
                onPressed: onCancel, child: const Text('Cancel')),
              FilledButton(key: const Key('keyboard-enter'),
                onPressed: onEnter, child: const Text('Enter')),
            ]),
        ],
      ),
    ),
  );

}

/// Standalone use for preset names, control labels, and mapping search.
class InAppKeyboard extends StatefulWidget {
  const InAppKeyboard({super.key, required this.initialValue,
    required this.title, this.numeric = false,
    this.includeDigits = false, this.maxLength = 32});
  final String initialValue, title;
  final bool numeric, includeDigits;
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

  @override
  Widget build(BuildContext context) => Dialog(
    child: FractionallySizedBox(widthFactor: .82,
      child: Padding(padding: const EdgeInsets.all(12),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(widget.title, style: Theme.of(context).textTheme.titleLarge),
          Text(value.isEmpty ? ' ' : value, maxLines: 1,
            overflow: TextOverflow.ellipsis),
          SizedBox(height: MediaQuery.sizeOf(context).height * .62,
            child: InAppKeyboardPanel(
            value: value, maxLength: widget.maxLength,
            type: widget.numeric ? InAppKeyboardType.numbers :
              InAppKeyboardType.letters,
            includeDigits: widget.includeDigits,
            onChanged: (next) => setState(() => value = next),
            onCancel: () => Navigator.pop(context),
            onEnter: () => Navigator.pop(context, value.trim()),
          )),
        ]),
      ),
    ),
  );
}

Future<String?> showInAppKeyboard(BuildContext context, {
    required String title, String initialValue = '', bool numeric = false,
    int maxLength = 32, bool includeDigits = false}) =>
  showDialog<String>(context: context,
    builder: (_) => InAppKeyboard(title: title, initialValue: initialValue,
      numeric: numeric, maxLength: maxLength, includeDigits: includeDigits));
