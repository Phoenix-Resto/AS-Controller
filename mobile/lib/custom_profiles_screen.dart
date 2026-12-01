import 'package:flutter/material.dart';
import 'profile_store.dart';
import 'in_app_keyboard.dart';

/// User-created layouts; built-in controller templates are never edited here.
class CustomProfilesScreen extends StatefulWidget {
  const CustomProfilesScreen({super.key, required this.profiles,
    required this.categories, required this.onBack, required this.onSave,
    required this.onApply, required this.onRename, required this.onDuplicate,
    required this.onDelete, required this.onCreateCategory,
    required this.onExport, required this.onImport});
  final List<GamepadProfile> profiles;
  final List<String> categories;
  final VoidCallback onBack;
  final void Function(String, String) onSave;
  final void Function(GamepadProfile) onApply;
  final void Function(GamepadProfile, String) onRename;
  final void Function(GamepadProfile) onDuplicate;
  final void Function(GamepadProfile) onDelete;
  final void Function(GamepadProfile) onExport;
  final Future<void> Function() onImport;
  final void Function(String) onCreateCategory;

  @override
  State<CustomProfilesScreen> createState() => _CustomProfilesScreenState();
}

class _CustomProfilesScreenState extends State<CustomProfilesScreen> {
  String category = 'Custom';

  Future<void> save() async {
    final name = await showInAppKeyboard(context, title: 'Preset name');
    if (name == null || name.isEmpty || !mounted) return;
    widget.onSave(category, name);
  }

  Future<void> createCategory() async {
    final name = await showInAppKeyboard(context, title: 'New category');
    if (name == null || name.isEmpty || !mounted) return;
    widget.onCreateCategory(name);
    setState(() => category = name);
  }

  @override
  Widget build(BuildContext context) => SafeArea(child: Column(children: [
    Row(children: [
      IconButton(onPressed: widget.onBack, icon: const Icon(Icons.arrow_back)),
      Expanded(child: Text('Custom Presets',
        style: Theme.of(context).textTheme.titleLarge)),
      TextButton.icon(onPressed: createCategory,
        icon: const Icon(Icons.create_new_folder_outlined),
        label: const Text('New Category')),
      TextButton.icon(onPressed: widget.onImport,
        icon: const Icon(Icons.content_paste), label: const Text('Import')),
      FilledButton.icon(onPressed: save,
        icon: const Icon(Icons.save), label: const Text('Save Current')),
    ]),
    Expanded(child: Row(children: [
      Expanded(flex: 2, child: ListView(children: [
        for (final name in widget.categories)
          ListTile(title: Text(name, overflow: TextOverflow.ellipsis),
            selected: category == name,
            onTap: () => setState(() => category = name)),
      ])),
      const VerticalDivider(width: 1),
      Expanded(flex: 8, child: ListView(children: [
        for (final item in widget.profiles.where((p) => p.category == category))
          Card(child: ListTile(
            title: Text(item.name),
            subtitle: Text('${item.controls.length} controls · ${item.mappings.length} keys'),
            leading: const Icon(Icons.gamepad),
            onTap: () => widget.onApply(item),
            trailing: PopupMenuButton<String>(
              tooltip: 'Preset actions',
              onSelected: (action) async {
                if (action == 'apply') widget.onApply(item);
                if (action == 'duplicate') widget.onDuplicate(item);
                if (action == 'export') widget.onExport(item);
                if (action == 'delete') widget.onDelete(item);
                if (action == 'rename') {
                  final name = await showInAppKeyboard(context,
                    title: 'Rename preset', initialValue: item.name);
                  if (name != null && name.isNotEmpty) widget.onRename(item, name);
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'apply', child: Text('Apply')),
                PopupMenuItem(value: 'rename', child: Text('Rename')),
                PopupMenuItem(value: 'duplicate', child: Text('Duplicate')),
                PopupMenuItem(value: 'export', child: Text('Copy export JSON')),
                PopupMenuItem(value: 'delete', child: Text('Delete')),
              ],
            ),
          )),
        if (!widget.profiles.any((p) => p.category == category))
          const Center(child: Padding(padding: EdgeInsets.all(12),
            child: Text('No saved presets in this category'))),
      ])),
    ])),
  ]));
}
