# Tower Inspect

One app for Medesa's CSA S37-24 tower inspection reports (Guyed, Self-support, Monopole, Rooftop).
The same code builds the Android tablet app (field) and the Windows app (office).

## What it does
- New report: pick the tower type; fields, checklist items, photo frames and measurement tables adapt.
- Checklist (Appendix 2, 107 items, 14 categories). Marking an item Insat opens a deficiency.
- Deficiencies with priority S/R/A/B/C/D, wording library, photos. Numbering (2.2.1, 2.2.2) and photo numbers are automatic.
- Site photos in fixed frames per tower type.
- Verticality, twist and guy tension checks against CSA S37-24, flagged in red.
- Generates a fixed-layout PDF (Letter, 4 photos per page, same frame size every time).
- "Send to OneDrive / share" packs the report and its photos into one `.tower` file. On the PC, "Open report file" imports it.

## Build
- `flutter test` runs the calculation, numbering, PDF and screen tests.
- `flutter build apk --release` (Android) and `flutter build windows --release` (Windows).
- `.github/workflows/build.yml` builds both on GitHub Actions.

## Code map
- `lib/models` report data and tower-type rules
- `lib/data` checklist, fields, photo frames, wording library
- `lib/services` calculations, numbering, storage and `.tower` files, PDF
- `lib/ui` screens
