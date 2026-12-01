import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:as_controller/profile_store.dart';
import 'package:as_controller/controller_canvas.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('workspace and custom presets persist', () async {
    SharedPreferences.setMockInitialValues({});
    final control = CanvasControl(id: 'test_a', label: 'A',
      kind: ControlKind.button, x: .1, y: .2, width: .1, height: .2);
    final saved = GamepadProfile(id: '1', category: 'RACING',
      name: 'PLAYER ONE', controls: [control], mappings: {'test_a':'SPACE'});
    await ProfileStore.save(GamepadData(controls: [control],
      mappings: {'test_a':'SPACE'}, profiles: [saved],
      knownHosts: {'192.168.1.2':'MY PC'}, categories: ['Custom','RACING']));
    final restored = await ProfileStore.load();
    expect(restored.controls.single.label, 'A');
    expect(restored.mappings['test_a'], 'SPACE');
    expect(restored.profiles.single.name, 'PLAYER ONE');
    expect(restored.knownHosts['192.168.1.2'], 'MY PC');
    expect(restored.categories, contains('RACING'));
  });

  test('export and import preserve mapping and reject duplicate keys', () {
    final first = CanvasControl(id: 'a', label: 'A', kind: ControlKind.button,
      x: 0, y: 0, width: .1, height: .2);
    final second = CanvasControl(id: 'b', label: 'B', kind: ControlKind.button,
      x: .2, y: 0, width: .1, height: .2);
    final profile = GamepadProfile(id: '1', category: 'Custom', name: 'TEST',
      controls: [first, second], mappings: {'a': 'W'});
    final restored = ProfileStore.importProfile(ProfileStore.exportProfile(profile));
    expect(restored.controls.length, 2);
    expect(restored.mappings['a'], 'W');
    final invalid = GamepadProfile(id: 'bad', category: 'Custom', name: 'BAD',
      controls: [first, second], mappings: {'a':'W', 'b':'W'});
    expect(() => ProfileStore.importProfile(ProfileStore.exportProfile(invalid)),
      throwsFormatException);
  });
}
