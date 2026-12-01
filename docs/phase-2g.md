# AS Gamepad — Home & Profile Persistence

## Home

The Home view is a landscape split: 40% for the rounded square **Gamepad** launch control and 60% for devices. The devices pane groups hosts previously connected to this installation above newly discovered hosts. Discovery repeats while Home is visible and may be initiated manually.

Pairing with a discovered or saved host requests only a six-digit PIN and a display name. A manual connection additionally requests the IPv4 address. Input uses application-owned number and letter keyboards and does not open Android's system IME. PINs are never stored. Saved host records contain only an IP address and display name; offline records remain visible and can be retried.

## Profiles

Workspace geometry, rotation, control labels, current keyboard assignments, user presets, custom categories and known hosts are saved locally using versioned JSON in `shared_preferences`. The last workspace is restored on application start. Built-in presets remain immutable.

**Editor → Save Preset** creates a named preset in a custom category. **Library → Presets → Custom** provides category creation, saving, applying, renaming, duplication, deletion, clipboard JSON export and clipboard JSON import. Saving an existing name in the same category prompts before updating it.

Exported JSON includes a format identifier and schema version. Invalid or duplicate key assignments in imported profiles are rejected. No PINs or pairing tokens are exported.

Applying a saved profile sends one `replace_mappings` request to the Windows host. The host validates uniqueness both within the requested profile and across all connected phones. The host either accepts all mappings or rejects the whole request without changing the previously active reservations. The Flutter canvas is updated only after host approval. Layouts remain usable without a connected host; assignments are revalidated when reconnecting.

## Verification

```powershell
# From repository root, using the Windows host virtual environment
.\windows-host\.venv\Scripts\python.exe -m unittest discover -s tests -v

cd mobile
flutter pub get
flutter analyze
flutter test
flutter run
```

Verify a discovered host connects with the in-app PIN board, and that a previously connected host stays in the Paired Devices section following an application restart. Test Save / Update / Rename / Duplicate / Export / Import / Delete in Custom Presets. Reconnect two phones and attempt to activate layouts with overlapping keys; the second profile should be rejected without partial reservation changes.

## Current constraints

- Host discovery is local-network UDP broadcast and depends on router and firewall configuration.
- Pairing PINs rotate when the host restarts and are intentionally not persisted on the phone.
- Clipboard profile interchange is the initial import/export mechanism; file picker and sharing integration can be added later.
- Local data storage is not encrypted. Only non-secret profiles and host display metadata are saved.
- Windows keyboard input remains keyboard emulation, not an Xbox or PlayStation HID controller.
