# AS Gamepad — Fullscreen Library and Presets

## Library

Library is a fullscreen landscape destination accessible from the centered workspace menu. It keeps the live controller workspace in memory. Returning from Library without applying a preset leaves all controls and assignments unchanged.

The Presets catalog groups built-in layouts into PlayStation (PS1–PS5), Xbox (Classic, 360, One, Series), Nintendo (NES, SNES, N64, GameCube, Switch Pro) and PC (WASD, Two Players, Arcade). Built-in layouts are immutable templates. Custom is available as an Editor entry point; saving user-created presets is implemented in the profile-persistence phase.

Selecting a preset shows a read-only canvas preview, a description and a control count. Cancel closes the preview. Apply requests confirmation if a controller layout already exists. Confirming replaces the active layout with independent, editable controls using fresh identifiers. PC keyboard assignments are never imported automatically; previous assignments belonging to replaced controls are released on the host. A disconnected device can browse and apply layouts offline.

The Movement and Action categories can add supported controls to the active canvas without replacing it. Other categories are listed for future input types.

## Local-network discovery lifecycle

Each UDP discovery scan now owns its socket and timeout timer. Disposing the Home widget cancels the scan and timer immediately, so widget tests do not leave a pending three-second timer. The periodic discovery timer is canceled on app disposal.

## Verification

```powershell
cd mobile
flutter analyze
flutter test
flutter run
```

1. Start the app and verify discovery can be started, repeated and interrupted by closing Home without pending test timers.
2. Open Gamepad, then Library. Inspect PS2, Xbox 360, Switch Pro and the PC Two Players preset previews.
3. Cancel a preview and verify the existing canvas remains unchanged.
4. Apply a preset and confirm replacement. Verify its controls remain editable and have no assigned keyboard keys.
5. Add a D-pad from Movement. Check that it merges with the imported layout rather than replacing it.
6. Connect to Windows and verify that previously reserved keys are freed after replacing controls, while other connected phones retain their assignments.
7. Return to the fullscreen workspace and verify Edit and Play still use the existing host connection.

## Current boundaries

Preset positions are normalized to the controller canvas. Built-in presets only contain supported keyboard-oriented control types; they are not console emulation. Persistent custom preset saving, export/import, and dedicated mapping/play refinements are separate phases. No internet access or account sign-in is required for the Library.
