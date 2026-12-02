# Pairing keyboard sizing

The pairing screen uses a stable details card and a keyboard panel whose width depends on its input type. Numeric input uses a compact 3-column layout; alphabetic input uses a wider QWERTY layout. Both panels remain side-by-side where the available landscape viewport permits.

Each key fills its allocated row and column space with a proportional gutter and corner radius. The layout does not force square keys, which previously produced thin key strips and unused vertical space.

The details card stays centered before a keyboard opens. When the keyboard opens, both panels are centered together. The details card retains its preferred width; the keyboard uses the remaining viewport width if space is constrained.

## Verification

Run `flutter analyze` and `flutter test` from `mobile/`. On an Android device, open a paired device and compare numeric PIN entry with Display Name entry. Confirm that numeric keys are substantial touch targets, QWERTY uses the additional horizontal room, text remains right-aligned in the details card, and both keyboard panels accept input without overflow. Repeat in landscape on a compact screen or with increased display scaling.
