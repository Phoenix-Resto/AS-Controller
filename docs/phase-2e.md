# Phase 2E — Keyboard Mapping

## Scope

The controller workspace now has a dedicated Mapping Mode. It shares the same active canvas as Editor and Play Mode, without moving or resetting controls when changing modes.

Mapping Mode requires an active Windows host connection. It displays the PC key assigned to each button or movement direction. Unmapped inputs are identified by an em dash or an **Unmapped** label.

Tapping or long-pressing a button opens the keyboard picker. Tapping or long-pressing a directional control opens the direction selector followed by the keyboard picker. Mapping gestures never generate a key-down event on Windows.

The key picker supports searching and the following categories: Gaming, Letters, Numbers, Function, Modifiers, Navigation, Numpad, Symbols and System. It only offers keys supported by the connected host. Reserved keys are visible but cannot be selected.

The Windows host provides the authoritative global key reservations across connected phones. Each key has exactly one owner. The UI's availability filter improves usability; the host performs the final validation to prevent cross-device races.

## Keyboard compatibility

The existing `SHIFT`, `CTRL` and `ALT` identifiers represent the **left** physical modifier keys. Their right-side counterparts are `RSHIFT`, `RCTRL` and `RALT`.

Numpad Enter and the main Enter key remain separate; similarly, numpad operators are distinct from the main symbol keys. Scancode injection distinguishes supported left and right modifiers and extended navigation keys.

Some system keys, including Windows, Print Screen and Pause, can be intercepted by Windows or individual games. Keyboard injection remains subject to application privilege levels and individual game input systems.

## Testing

From the project root, with the Windows host virtual environment active:

```powershell
python -m unittest discover -s tests -v
```

From the Flutter application directory:

```powershell
flutter analyze
flutter test
flutter run
```

Start the Windows host with `python host.py` and reconnect the Android app. Verify the following behavior:

1. Opening Mapping from the centered menu displays key labels without activating the editor.
2. Long-pressing a button opens the key picker without sending a PC key press.
3. Tapping a joystick and choosing a direction opens that direction's key picker.
4. Letter, function, modifier, navigation, numpad and symbol categories show only supported keys.
5. A reserved key on the first phone is unavailable on the second phone.
6. Unassigning a mapping frees the key for other controls and devices.
7. Switching to Play Mode hides PC key labels while preserving visible control faces.
8. Pressing and holding a control in Play Mode continues to send keyboard input normally.
9. Disconnecting while in Mapping Mode does not leave the app able to edit host mappings.

## Deferred work

Profile persistence and saved custom mappings are planned for Phase 2G. Analog controller and mouse input remain outside the keyboard mapping scope.
