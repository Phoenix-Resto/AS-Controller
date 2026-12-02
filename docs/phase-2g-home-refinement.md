# Home screen and pairing UI

## Layout

The landscape Home screen has one full-width application heading. The content area below uses a 40:60 flex allocation, without a full-height divider or an oversized primary control. A compact Gamepad card sits centered in the left region. The right region contains the device list with paired devices above newly discovered hosts.

Paired devices remain visible between launches. Discovered devices already present in the paired list are filtered out of the new-device section. The scan button triggers local discovery, and manual pairing remains available.

## Connection dialog

The device pairing dialog opens centered, showing the host name, PIN, device display name, and actions for Cancel and Connect. Manual pairing additionally provides an IPv4 address field.

Selecting a field reveals a second panel **beside** the details panel on the same dialog route. The panels share the available landscape width. The PIN uses a numeric 0–9 keypad with Clear and Delete in the bottom row; display names use uppercase letters, Space, Delete and Clear. The address keypad also supports a decimal point. All keypads use Flutter buttons without requesting the Android software keyboard.

The keypad's Enter action dismisses only the keypad; the connection dialog stays open. Cancel and Connect remain attached to the details panel. Pairing is enabled when the IPv4 address and six-digit PIN are valid and the display name is nonempty.

## Components

- `AppSurface`: configurable padding, border, radius, color, margin and optional interaction.
- `GamepadHomeScreen`: configurable title, card dimensions, flex proportions, device models and navigation callbacks.
- `DevicePairingDialog`: reusable pairing dialog and field-dependent inline keyboard presentation.
- `InAppKeyboardPanel`: controlled, embeddable letter/number/address keyboard.

The existing connection service, keyboard mapping protocol, profile data and Windows host remain unchanged.

## Verification

```powershell
cd mobile
flutter analyze
flutter test
flutter run
```

Check the Home layout in landscape, saved/discovered-device separation, PIN/name/address keypad interactions, dialog repositioning, and keyboard mapping search. Validate the real connection flow against the Windows host.
