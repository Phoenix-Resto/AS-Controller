# Pairing UI and connection lifecycle

## Pairing dialog

The pairing details panel is compact and centered when no field is being edited. Selecting a field expands the dialog into adjacent details and keyboard panels, with a configurable gap and relative panel proportions. Details remain accessible while editing.

The PIN keypad uses the complete panel for a four-row, three-column keypad. Its last row contains Clear, 0, and Delete. No separate keypad header, Cancel, or Enter buttons are displayed during PIN entry. Entry closes the keypad when the configured PIN length is reached; the details panel keeps its Cancel and Connect actions. Tapping the PIN field again reopens the keypad for corrections.

Display-name and manual IP editing continue to use the in-app keyboard. Each embedded keyboard exposes configurable input length, key styles, and action visibility.

## Connection lifecycle

The Android application releases held keyboard inputs when backgrounded, preventing stuck keys. If an established connection is lost while the app remains in memory, returning to the foreground triggers a best-effort reconnection using its current in-memory connection information. Explicitly choosing Disconnect disables this retry.

Terminating or force-stopping the Android process necessarily closes its WebSocket. An Android foreground service would be needed to request sustained background operation, and even that cannot guarantee a connection after force-stop. No PIN is stored persistently by this update.

## Verification

Run `flutter analyze` and `flutter test` from `mobile`. On a landscape device, open pairing, enter a full PIN using the inline keypad, and confirm that the details card still performs the connection. Reopen the PIN field and test Delete and Clear. Check appearance at multiple landscape resolutions. While connected, background the app briefly and return; confirm a usable connection and no stuck keys. Finally, explicitly disconnect and confirm that returning to the app does not reconnect automatically.
