import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'controller_canvas.dart';

/// Local, versioned profile storage. No pairing tokens or PINs are saved.
class GamepadProfile {
  GamepadProfile({required this.id, required this.category, required this.name,
    required this.controls, required this.mappings});
  final String id, category, name;
  final List<CanvasControl> controls;
  final Map<String, String> mappings;

  Map<String, dynamic> toJson() => {
    'id': id, 'category': category, 'name': name,
    'controls': controls.map(controlToJson).toList(), 'mappings': mappings,
  };

  factory GamepadProfile.fromJson(Map<String, dynamic> json) {
    final controls = (json['controls'] as List).map((entry) =>
      controlFromJson(Map<String, dynamic>.from(entry as Map))).toList();
    final validIds = controls.expand((control) => control.inputIds).toSet();
    final mappings = Map<String, String>.from(json['mappings'] as Map);
    mappings.removeWhere((id, key) => !validIds.contains(id));
    if (mappings.values.toSet().length != mappings.length) {
      throw const FormatException('Profile has duplicate PC key assignments');
    }
    return GamepadProfile(id: json['id'] as String,
      category: json['category'] as String, name: json['name'] as String,
      controls: controls, mappings: mappings);
  }
}

Map<String, dynamic> controlToJson(CanvasControl item) => {
  'id': item.id, 'label': item.label, 'kind': item.kind.name,
  'x': item.x, 'y': item.y, 'width': item.width, 'height': item.height,
  'rotation': item.rotation,
};

CanvasControl controlFromJson(Map<String, dynamic> json) {
  final kind = ControlKind.values.byName(json['kind'] as String);
  final result = CanvasControl(
    id: json['id'] as String, label: json['label'] as String,
    kind: kind, x: (json['x'] as num).toDouble(),
    y: (json['y'] as num).toDouble(),
    width: (json['width'] as num).toDouble(),
    height: (json['height'] as num).toDouble(),
    rotation: (json['rotation'] as num?)?.toDouble() ?? 0,
  );
  result.clampToCanvas();
  return result;
}

class GamepadData {
  GamepadData({required this.controls, required this.mappings,
    required this.profiles, required this.knownHosts,
    required this.categories, this.phoneName = 'Phone'});
  List<CanvasControl> controls;
  Map<String, String> mappings;
  List<GamepadProfile> profiles;
  Map<String, String> knownHosts; // IP -> public host name; no PIN.
  List<String> categories;
  String phoneName;
}

class ProfileStore {
  static const _key = 'as_gamepad_data_v1';

  static Future<GamepadData> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) {
      return GamepadData(controls: initialControls(), mappings: {},
        profiles: [], knownHosts: {}, categories: ['Custom']);
    }
    try {
      final json = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      if (json['version'] != 1) throw const FormatException('Unsupported data version');
      return GamepadData(
        controls: (json['controls'] as List).map((e) =>
          controlFromJson(Map<String, dynamic>.from(e as Map))).toList(),
        mappings: Map<String, String>.from(json['mappings'] as Map),
        profiles: (json['profiles'] as List).map((e) =>
          GamepadProfile.fromJson(Map<String, dynamic>.from(e as Map))).toList(),
        knownHosts: Map<String, String>.from(json['knownHosts'] as Map? ?? {}),
        categories: List<String>.from(json['categories'] as List? ?? ['Custom']),
        phoneName: (json['phoneName'] as String?) ?? 'Phone',
      );
    } catch (_) {
      // Preserve corrupt data in storage for later investigation.
      return GamepadData(controls: initialControls(), mappings: {},
        profiles: [], knownHosts: {}, categories: ['Custom']);
    }
  }

  static Future<void> save(GamepadData state) async {
    final json = {
      'version': 1,
      'controls': state.controls.map(controlToJson).toList(),
      'mappings': state.mappings,
      'profiles': state.profiles.map((e) => e.toJson()).toList(),
      'knownHosts': state.knownHosts,
      'categories': state.categories,
      'phoneName': state.phoneName,
    };
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(json));
  }

  static String exportProfile(GamepadProfile profile) => jsonEncode({
    'format': 'AS_GAMEPAD_PROFILE', 'version': 1,
    'profile': profile.toJson(),
  });

  static GamepadProfile importProfile(String raw) {
    final json = Map<String, dynamic>.from(jsonDecode(raw) as Map);
    if (json['format'] != 'AS_GAMEPAD_PROFILE' || json['version'] != 1) {
      throw const FormatException('Not an AS Gamepad profile');
    }
    return GamepadProfile.fromJson(
      Map<String, dynamic>.from(json['profile'] as Map));
  }
}
