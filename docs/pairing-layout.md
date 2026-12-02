# Device pairing layout

## Details panel

The pairing dialog uses a single centered route. Without an active editing field, the details card occupies a compact share of the landscape viewport. PIN and Display Name are laid out as label/value rows: labels stay on the left, while values and edit icons stay on the right. The pairing PIN is displayed as entered to make it easy to verify on a shared screen; it is not hidden with bullets.

The details panel has a taller, responsive layout with Cancel and Connect controls in the lower-right corner. Editing a field expands the route into adjacent panels without opening a second dialog.

## Number keypad

The embedded number keypad is close to the height of the details card. Numeric keys use a three-column, four-row grid with narrow gaps and modest rounded corners. Clear, zero and Delete occupy the last row. The inline keypad does not have a separate heading or secondary action bar. After a complete PIN is entered, it closes automatically; it can be reopened to edit the value.

The dialog panel widths, height ratio and spacing remain configurable through `DevicePairingDialog` properties. No device name, PIN or screen resolution is embedded in the component.

## Verification

Run `flutter analyze` and `flutter test` from the `mobile` project. Check the dialog on small and large landscape displays. Confirm that both pairing rows maintain right-aligned values, the keypad appears beside rather than over the details panel, PIN digits are readable, and Clear/Delete operate normally. Confirm that the existing Connect action still submits the selected IP, PIN and display name.
