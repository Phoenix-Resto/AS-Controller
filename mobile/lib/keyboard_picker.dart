import 'package:flutter/material.dart';
import 'keyboard_catalog.dart';
import 'in_app_keyboard.dart';

/// One canonical key is reserved by only one control on the entire host.
/// The UI filters occupied keys; the host rechecks each assignment atomically.
class KeyboardPicker extends StatefulWidget {
  const KeyboardPicker({super.key, required this.controlLabel,
    required this.current, required this.supportedKeys,
    required this.assignments});

  final String controlLabel;
  final String? current;
  final List<String> supportedKeys;
  final List<dynamic> assignments;

  @override
  State<KeyboardPicker> createState() => _KeyboardPickerState();
}

class _KeyboardPickerState extends State<KeyboardPicker> {
  String group = 'Gaming';
  String query = '';

  @override
  Widget build(BuildContext context) {
    final options = buildKeyboardCatalog(widget.supportedKeys);
    final reserved = <String, Map>{};
    for (final item in widget.assignments.whereType<Map>()) {
      final id = item['key'];
      if (id is String) { reserved[id] = item; }
    }
    final filtered = options.where((entry) =>
      (query.trim().isNotEmpty
        ? entry.label.toLowerCase().contains(query.toLowerCase()) ||
          entry.id.toLowerCase().contains(query.toLowerCase())
        : entry.group == group)).toList();
    if (query.trim().isNotEmpty) {
      final seen = <String>{};
      filtered.removeWhere((entry) => !seen.add(entry.id));
    }
    return SafeArea(child: FractionallySizedBox(
      heightFactor: .9,
      child: Padding(padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text('Assign ${widget.controlLabel}',
              style: Theme.of(context).textTheme.titleMedium,
              overflow: TextOverflow.ellipsis)),
            IconButton(icon: const Icon(Icons.close), tooltip: 'Close',
              onPressed: () => Navigator.pop(context)),
          ]),
          ListTile(
            dense: true,
            leading: const Icon(Icons.search),
            title: Text(query.isEmpty ? 'Search keys using in-app keyboard' : query),
            trailing: query.isEmpty ? const Icon(Icons.keyboard) : IconButton(
              onPressed: () => setState(() => query = ''),
              icon: const Icon(Icons.clear)),
            onTap: () async {
              final result = await showInAppKeyboard(context,
                title: 'Search keyboard keys', initialValue: query, includeDigits: true);
              if (result != null && mounted) setState(() => query = result);
            },
          ),
          if (query.trim().isEmpty) SizedBox(
            height: MediaQuery.sizeOf(context).height * .11,
            child: ListView(scrollDirection: Axis.horizontal,
              children: keyboardGroups.map((name) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: ChoiceChip(label: Text(name), selected: group == name,
                  onSelected: (_) => setState(() => group = name)))).toList()),
          ),
          Expanded(child: ListView.builder(
            itemCount: filtered.length + 1,
            itemBuilder: (context, index) {
              if (index == 0) {
                return ListTile(leading: const Icon(Icons.link_off),
                  title: const Text('Unassign'),
                  selected: widget.current == null,
                  onTap: () => Navigator.pop(context, ''));
              }
              final entry = filtered[index - 1];
              final owner = reserved[entry.id];
              final taken = owner != null && widget.current != entry.id;
              return ListTile(
                dense: true,
                title: Text(entry.label),
                subtitle: taken ? Text('In use: ${owner['device']} / '
                    '${owner['control']}') : null,
                trailing: widget.current == entry.id
                  ? const Icon(Icons.check) : null,
                enabled: !taken,
                onTap: taken ? null : () => Navigator.pop(context, entry.id),
              );
            },
          )),
        ]),
      ),
    ));
  }
}
