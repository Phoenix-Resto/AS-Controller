import 'package:flutter/material.dart';
import 'controller_canvas.dart';
import 'preset_library.dart';

/// Fullscreen catalog. Preview is read-only and never changes the live canvas.
class PresetLibraryScreen extends StatefulWidget {
  const PresetLibraryScreen({super.key, required this.onBack,
    required this.onApplyPreset, required this.onAddControl,
    required this.onOpenEditor, required this.onOpenCustom});
  final VoidCallback onBack;
  final Future<void> Function(ControllerPreset) onApplyPreset;
  final void Function(String) onAddControl;
  final VoidCallback onOpenEditor;
  final VoidCallback onOpenCustom;

  @override
  State<PresetLibraryScreen> createState() => _PresetLibraryScreenState();
}

class _PresetLibraryScreenState extends State<PresetLibraryScreen> {
  String category = 'Presets';
  String family = 'PlayStation';
  ControllerPreset? preview;

  static const catalog = <String, List<String>>{
    'Movement': ['Digital joystick', 'D-pad'],
    'Action': ['Single button', 'A / B / X / Y cluster'],
    'Shoulders': [],
    'Menu': [],
    'Mouse': [],
    'Advanced': [],
  };

  Widget _item(String title, VoidCallback? action, {bool active = false,
      String? detail}) => Card(
    color: active ? Theme.of(context).colorScheme.primaryContainer : null,
    child: ListTile(
      dense: true,
      title: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: detail == null ? null : Text(detail,
          maxLines: 2, overflow: TextOverflow.ellipsis),
      trailing: action == null ? null : const Icon(Icons.chevron_right),
      onTap: action,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final isPreset = category == 'Presets';
    final presets = presetsForFamily(family);
    return SafeArea(child: Column(children: [
      Row(children: [
        IconButton(tooltip: 'Back to Gamepad', onPressed: widget.onBack,
          icon: const Icon(Icons.arrow_back)),
        Expanded(child: Text('Library',
          style: Theme.of(context).textTheme.titleLarge)),
        const Padding(padding: EdgeInsets.symmetric(horizontal: 12),
          child: Text('Choose a layout or add controls')),
      ]),
      Expanded(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(flex: 2, child: ListView(children: [
            for (final entry in ['Presets', ...catalog.keys])
              _item(entry, () => setState(() {
                category = entry;
                preview = null;
              }), active: category == entry),
          ])),
          const VerticalDivider(width: 1),
          Expanded(flex: 3, child: isPreset
            ? Column(children: [
                SingleChildScrollView(scrollDirection: Axis.horizontal,
                  child: Row(children: [
                    for (final item in presetFamilies)
                      Padding(padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: ChoiceChip(label: Text(item),
                          selected: family == item,
                          onSelected: (_) => setState(() {
                            family = item; preview = null;
                          }))),
                  ])),
                Expanded(child: family == 'Custom'
                  ? Center(child: Column(mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('Manage saved layouts and categories.'),
                      TextButton.icon(onPressed: widget.onOpenCustom,
                        icon: const Icon(Icons.folder_open),
                        label: const Text('Open Custom Presets')),
                      TextButton.icon(onPressed: widget.onOpenEditor,
                        icon: const Icon(Icons.edit),
                        label: const Text('Open Editor')),
                    ]))
                  : ListView(children: [
                    for (final item in presets)
                      _item(item.name, () => setState(() => preview = item),
                          active: identical(preview, item),
                          detail: item.description),
                  ])),
              ])
            : ListView(children: [
                if (catalog[category]!.isEmpty)
                  const Padding(padding: EdgeInsets.all(16),
                    child: Text('Controls in this category are planned for a later phase.')),
                for (final item in catalog[category]!)
                  _item(item, () => widget.onAddControl(item),
                    detail: 'Add to the current controller'),
              ])),
          const VerticalDivider(width: 1),
          Expanded(flex: 5, child: !isPreset
            ? Center(child: Text(category,
                style: Theme.of(context).textTheme.headlineSmall))
            : preview == null
              ? const Center(child: Text('Select a controller preset to preview'))
              : _previewPane(preview!)),
        ],
      )),
    ]));
  }

  Widget _previewPane(ControllerPreset preset) {
    final previewControls = preset.instantiate(() =>
      'preview_${_previewCounter++}');
    _previewCounter = 0;
    return Padding(padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(preset.name, style: Theme.of(context).textTheme.titleLarge),
        Text(preset.description),
        const SizedBox(height: 8),
        Expanded(child: IgnorePointer(child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: ColoredBox(color: const Color(0xFF14243A),
            child: ControllerCanvas(
              controls: previewControls,
              editMode: false,
              mappings: const {}, held: const {}, selectedId: null,
              onSelect: (_) {}, onGeometryChanged: () {},
              onDown: (_) {}, onUp: (_) {},
            ),
          ),
        ))),
        const SizedBox(height: 8),
        Text('${previewControls.length} controls · No keyboard keys assigned'),
        Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          TextButton(onPressed: () => setState(() => preview = null),
            child: const Text('Cancel')),
          const SizedBox(width: 8),
          FilledButton.icon(onPressed: () => widget.onApplyPreset(preset),
            icon: const Icon(Icons.download), label: const Text('Apply')),
        ]),
      ]),
    );
  }

  int _previewCounter = 0;
}
