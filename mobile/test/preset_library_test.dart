import 'package:flutter_test/flutter_test.dart';
import 'package:as_controller/preset_library.dart';

void main() {
  test('every built-in preset has a unique family/name and controls', () {
    final identifiers = <String>{};
    for (final preset in builtInPresets) {
      expect(presetFamilies, contains(preset.family));
      expect(identifiers.add('${preset.family}/${preset.name}'), isTrue);
      expect(preset.controls, isNotEmpty);
    }
  });

  test('import produces independent unmapped normalized controls', () {
    final preset = presetsForFamily('PlayStation')
        .firstWhere((item) => item.name == 'PS2');
    var next = 0;
    final original = preset.instantiate(() => 'custom_${next++}');
    final imported = preset.instantiate(() => 'custom_${next++}');
    final firstIds = original.expand((control) => control.inputIds).toSet();
    final secondIds = imported.expand((control) => control.inputIds).toSet();
    expect(firstIds.intersection(secondIds), isEmpty);
    expect(original.length, greaterThan(4));
    original.first.label = 'Changed';
    expect(imported.first.label, isNot('Changed'));
    for (final control in imported) {
      expect(control.x, greaterThanOrEqualTo(0));
      expect(control.y, greaterThanOrEqualTo(0));
      expect(control.x + control.width, lessThanOrEqualTo(1));
      expect(control.y + control.height, lessThanOrEqualTo(1));
    }
  });
}
