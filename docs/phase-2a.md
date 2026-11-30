# Phase 2A — Editable landscape controller

## What changed

- On successful pairing, enter immersive landscape controller mode; restore normal orientation/UI after disconnect.
- Existing key mappings (`up/down/left/right/a/b/x/y/l1/r1/start/select`) are retained by the initial canvas, including mapping the four old directional IDs to the default digital joystick.
- Tap **Edit** to reposition controls by dragging, resize via the selected control's teal corner handle, add buttons/digital joysticks/D-pads or an A/B/X/Y cluster, rename controls, map their keys and delete controls. Tap **Done** to play.
- Multiple pointers can press different controls. The joystick and D-pad emit 4-way keyboard input, including diagonal combinations.
- The existing Windows receiver remains authoritative for uniqueness. The phone's assignment chooser disables occupied keys, and the host rejects races/duplicates from other devices.
- No additional Flutter packages or Windows host changes.

## Running

```powershell
cd E:\Project\Phoenix\AS-Controller\mobile
flutter pub get
flutter analyze
flutter test
flutter run
```

The Windows host must be running in a separate terminal as in Phase 1. Pair with the host's current LAN IP and PIN. The host's original `websockets` dependency should be installed in its own `.venv`.

## Testing manually

1. Connect. Confirm landscape mode. The default joystick should work with existing `W/A/S/D` mappings.
2. Switch to **Edit**. Drag a control around, select and resize it using the bottom-right handle. Add a second joystick. Verify it can be moved and resized independently.
3. Use the keyboard icon to assign each new joystick direction a different unused PC key; conflicts must be unavailable and rejected by the Windows host.
4. Switch to **Done**. Hold two buttons with separate fingers, test joystick diagonals, and verify the PC receives simultaneous key-down and key-up events.
5. Switch to Edit while a key is held; verify the key releases. Delete a mapped control and check its key becomes available again.
6. Disconnect. Verify the app leaves immersive landscape mode and returns to the pairing screen.

## Phase 2A limitations

- Layout edits are **in-memory only**; persistence, templates and file import/export are planned for 2C/2D.
- A visual A/B/X/Y cluster is four separate independently movable buttons.
- Existing key picker retains the original keyboard key vocabulary. The expanded mapping engine/searchable key picker comes in Phase 2B.
- No true analog output or virtual gamepad driver yet; joysticks emit digital keyboard directions.
- Long-lived host key ownership is session-scoped, as in Phase 1. Disconnect releases and unassigns all keys.
- The grid and controls use proportional positions/sizing. Small devices or aggressive text scaling may require moving buttons to avoid overlap; overlapping controls are not automatically resolved.
