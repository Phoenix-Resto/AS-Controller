# AS Gamepad — Center Menu and Canvas Editor

## Scope

AS Gamepad provides a fullscreen landscape controller workspace with a centered menu and an integrated 70/30 layout editor. The existing Windows host remains the authority for keyboard assignments and connection state.

### Main menu

- The menu floats at the top center of the controller canvas and presents Library, Editor, Mapping, Play Mode and Connected Device / Connect to Device.
- The menu releases held keys when opened. The controller layout stays in memory while navigating.
- Library opens as a fullscreen page with a return action. Its browsing and import features are reserved for the Library phase.
- Editor remains available without a connection. Mapping and Play Mode require an active connection from the menu.
- Mapping currently opens the editor's key-mapping action; dedicated mapping mode is a separate implementation phase.
- Device management shows the connected Windows host name and IP and supports Home, Close and Disconnect. When offline, it opens the manual connection dialog.

### Editor

- The left 70% of the screen is the editable controller canvas; the right 30% is a vertically scrollable tools panel.
- Select a control by tapping, drag to move it, and drag its resize handle to change its dimensions.
- Use All controls, Movement or Action to add a single button, digital joystick, D-pad or a four-button A/B/X/Y cluster. Shoulders, Menu controls, Mouse and Advanced are visible but disabled until their control implementations are available.
- Rename, duplicate, rotate clockwise in 15° increments or delete the selected control.
- Duplicating a control creates a new unique control identifier and intentionally **does not copy its keyboard assignment**.
- Removing a mapped control sends unassign commands to the host to release reserved keys.
- Done editing returns to the original fullscreen controller, with the tools panel hidden.
- The layout uses normalized coordinates. Rotation is visual and does not change each control's keyboard event identifiers.

## Running

From the project root, run the Windows host as usual:

```powershell
cd windows-host
.\.venv\Scripts\Activate.ps1
python host.py
```

In a second terminal:

```powershell
cd mobile
flutter pub get
flutter analyze
flutter test
flutter run
```

## Verification checklist

1. From Home, open Gamepad without connecting, open the centered menu, then enter Editor.
2. Add a button, move it, resize it, rename it, rotate it and duplicate it.
3. Verify duplicated controls start unmapped; assign an unused key after connecting.
4. Switch between Editor, Library and the fullscreen controller. Existing controls should retain their geometry and labels during the session.
5. While connected, test a held key, then open the menu; the key must be released on the Windows host.
6. Verify the 2×2 menu options and connected-device details, including Disconnect and Home.
7. Check the editor on compact landscape screens and larger Android screens; the tools panel should scroll rather than overflow.

## Current boundaries

- Layouts remain session-only. Persistent profile save/load comes later.
- Library has a fullscreen navigation shell; built-in controller preset families and preview/import are not included yet.
- Mapping uses the existing key picker; the full standalone Mapping screen is not included yet.
- Only the earlier keyboard-supported control types are provided here. Mouse controls, analog gamepads and macros are future features.
- Connection discovery and keyboard input continue to use the local-network host. No cloud services or account sign-in are required.
