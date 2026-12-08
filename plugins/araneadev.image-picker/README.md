# Aranea image picker

`araneadev.image-picker` is a Straylight overlay clone of Omarchy's image
carousel selector (`omarchy.image-picker`) used for themes, wallpapers, and
image directories.

## Responsibilities

- Preserve Omarchy's `open`, `close`, `preloadRows`, theme/background refresh,
  pointer scrub, and removable extra-theme confirmation contracts.
- Frame the mode badge, active label, filter readout, keyboard hints, and
  delete confirmation in Straylight slabs with `OverlayRevealGate`.

Pure parsing, filtering, windowing, and scrub math live in `ImagePickerModel.js`.
