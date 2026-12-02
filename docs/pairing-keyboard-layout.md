# Responsive pairing keyboards

## Layout

The connection dialog presents a details card centered in the available landscape viewport. Editing a field reveals an adjacent keyboard within the same dialog route. Panel width, panel spacing, and height are derived from available constraints; the component exposes proportional layout parameters for reuse.

Details rows keep labels on the leading edge and current values plus edit icons on the trailing edge. Text scales down when necessary rather than truncating into ellipses. The pairing PIN is displayed as entered.

Both numeric and alphabetic keyboards share the same adaptable key-grid implementation. The numeric pad provides digits, Clear, and Delete. The alphabetic pad provides uppercase letters, Space, Delete, and Clear. Inline pairing keyboards contain no additional headings or Cancel/Enter actions; the pairing card retains its primary actions. Individual keys are sized from the available width and height and keep compact spacing on different landscape displays.

## Verification

```powershell
cd mobile
flutter analyze
flutter test
flutter run
```

Check both the initial centered card and the side-by-side card/keyboard states. Verify that the PIN and display-name text remain right-aligned, tapping keys updates the correct field, no system keyboard appears, and all controls remain usable at smaller landscape widths and enlarged text scaling.
