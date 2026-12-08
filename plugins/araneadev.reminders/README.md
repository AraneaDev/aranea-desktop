# Aranea reminders

`araneadev.reminders` is a Straylight overlay clone of Omarchy's reminder setup
flow (`omarchy.reminders`).

## Responsibilities

- Capture a positive minute count in step 1 and an optional message in step 2.
- Support Backspace on an empty message input to step back to minutes.
- Dispatch `omarchy-reminder` and invalid-input notifications through Omarchy's
  own scripts.

`ReminderFlow.qml` owns state, validation, and process dispatch;
`ReminderWindow.qml` draws the `SurfaceCard` overlay when running on-screen.
Pure logic lives in `ReminderLogic.js`.
