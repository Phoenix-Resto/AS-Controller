# AS Gamepad — Rebuild Phase 2A (+ initial menu shell)

## Included behavior

- Android display name and Flutter title: **AS Gamepad** (Dart package/application ID remain `as_controller` to preserve project imports and installations).
- All screens open in landscape with immersive system UI. Home shows the title, **Gamepad**, scanning/discovered hosts and **Manual** pairing.
- **Gamepad** opens the canvas even offline. Wi-Fi discovery is a UDP broadcast to port **8766**, replies contain the Windows computer name and WebSocket port (8765), never PINs.
- Automatic discovery host selection asks for the PIN (plus a pre-filled, read-only IP and device name). Manual pairing asks IP/PIN/device name. Pairing still uses the original WebSocket messages.
- Canvas fills the entire workspace, with **no outer rounded card/margins**; one centered overlay menu button.
- Menu shell: Library (placeholder for later), Editor (existing 2A editor), Mapping (temporary editor mapping, connected only), Play Mode (connected only), and Connect/Connected Device. Opening the menu releases held keys.
- No control is reconstructed when moving between Home, Edit and Play states; existing mapping IDs and host assignments are preserved during a connection.
- From the connected-device dialog, **Home** navigates to discovery without disconnecting. In the offline connect dialog, Home returns to discovery. When disconnected, the canvas remains visible offline until the user returns Home.

## Run

From the repository root, in the existing Windows-host virtual environment:

```powershell
cd windows-host
.\.venv\Scripts\Activate.ps1
python host.py
```

If Windows Firewall prompts, allow Python on **Private** networks for TCP 8765 **and UDP 8766**. Do not port-forward these ports; the pairing PIN is only basic local-network authentication and traffic is unencrypted.

In a second terminal:

```powershell
cd mobile
flutter pub get
flutter analyze
flutter test
flutter run
```

Test: Open Home offline; tap Gamepad; open center menu; connect by IP/PIN. Return Home via Connected Device > Home. Verify discovery lists the host. Select it and pair. Use Editor and existing key mappings to verify input still reaches Notepad. Try a second phone and confirm duplicate PC keys remain rejected.

## Discovery troubleshooting

- PC and phone need to be on the same LAN without wireless client isolation; disable VPNs during diagnosis.
- Some routers block UDP broadcast. Manual IP/PIN remains the supported fallback.
- Discovery is the only new network port: **UDP 8766**. Existing controls still run over **TCP 8765**.
- On app restart, layouts remain in-memory only in this stage; saving and presets arrive in subsequent phases.
- The app's Android app-ID stays unchanged; the launcher **display name** changes to AS Gamepad. This does not rename the Android package or Dart imports.
