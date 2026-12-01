/// Tracks logical keyboard inputs across all active touchscreen pointers.
/// Two fingers holding the same control produce one key-down and one key-up.
/// The tracker does not send network messages; its callbacks do that.
class DigitalInputTracker {
  final Map<int, Set<String>> _byPointer = {};

  Set<String> get active => {
    for (final inputs in _byPointer.values) ...inputs,
  };

  bool get isEmpty => _byPointer.isEmpty;

  void update(int pointer, Set<String> inputs, {
    required void Function(String) onDown,
    required void Function(String) onUp,
  }) {
    final oldActive = active;
    if (inputs.isEmpty) {
      _byPointer.remove(pointer);
    } else {
      _byPointer[pointer] = Set.of(inputs);
    }
    final newActive = active;
    for (final id in oldActive.difference(newActive)) {
      onUp(id);
    }
    for (final id in newActive.difference(oldActive)) {
      onDown(id);
    }
  }

  void end(int pointer, {
    required void Function(String) onUp,
  }) {
    update(pointer, const <String>{}, onDown: (_) {}, onUp: onUp);
  }

  void clear({required void Function(String) onUp}) {
    final previous = active;
    _byPointer.clear();
    for (final id in previous) {
      onUp(id);
    }
  }
}
