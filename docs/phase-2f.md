# Phase 2F — Play Mode Input Reliability

## Scope

Play Mode retains the fullscreen controller canvas, with the small top-center menu button as its only workspace navigation element. Visible controller-face labels remain on the controls; PC keyboard mapping labels and editor handles remain hidden. No long-press mapping behavior is enabled during gameplay.

Touch input is tracked per pointer. Each distinct logical control generates a single key-down transition when first held and a single key-up transition when its final pointer is released. A second finger on the same button does not repeat or prematurely release that key. Multiple independent controls may be held simultaneously.

Joystick and D-pad movement uses four digital directions. Moving into a diagonal holds two directions; changing direction sends only the necessary key transitions. Moving back into the joystick dead zone releases directional inputs. Pointer cancellation and leaving a button's touch area release its held input.

Input is released when the menu opens, the app leaves the foreground, the connection closes, or the workspace changes mode. Changing modes clears the canvas's local pointer ownership as well as the host-side held keys. On-screen editing is never active during Play Mode.

## Connection safety

The Android app sends a heartbeat to the Windows host every two seconds while connected. If the host receives no messages for eight seconds and the client still holds a keyboard key, it releases that key as a safety measure. Key reservations remain assigned until a client actually disconnects or unassigns them, preserving strict cross-device uniqueness.

The watchdog is a safety fallback, not a latency guarantee. Connection timeouts, Android background scheduling and Windows input privileges may affect actual release timing. A held key may be released after a prolonged stall even if the user is still touching the phone; this is intentional to avoid stuck input. The phone must be reconnected or the button released and pressed again in that case.

## Verification

From the repository root, using the Windows host virtual environment:

```powershell
.\windows-host\.venv\Scripts\python.exe -m unittest discover -s tests -v
```

Start the Windows host normally and reconnect the Android application. From the Flutter application directory:

```powershell
flutter analyze
flutter test
flutter run
```

Manual checks:

1. Hold a mapped action button for at least ten seconds. It should stay logically pressed without opening Mapping or Editor.
2. Press the same button with two fingers. Releasing one finger must not release the key; releasing the second must release it.
3. Hold two mapped controls on the same phone and verify simultaneous keyboard input.
4. Move a joystick from Up to Up+Right, then Right, then the center. Only the changed directions should be released or pressed.
5. Open the centered menu while pressing a control. All held inputs should release, and gameplay must stay disabled while the menu is open.
6. Leave the app for the Android Home screen while holding an input. The key must release.
7. Disconnect the Wi-Fi connection while a key is held. The host should release stale held keys when the watchdog times out.
8. Verify the existing Library, Editor, Mapping and strict cross-device assignment rejection still work.

## Deferred work

Persistent user profiles, save/load and custom categories are covered by Phase 2G. Actual analog output, virtual XInput devices and mouse control remain outside keyboard Play Mode.
