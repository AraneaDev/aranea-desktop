# Aranea fingerprint setup

`araneadev.fingerprint` replaces Omarchy's fingerprint panel
(`omarchy.fingerprint`). Omarchy's security setup opens it to register the next
free finger. Omarchy's own helper still does all privileged work, behind one
authorization prompt.

## Behaviour

- The card appears once the authorization is given. Every accepted touch lights
  the print from its core outward and closes the thread around it.
- `Esc` cancels. After a failure `Enter` tries again. A click beside the card
  does nothing while a finger is being registered.
- A registered finger closes the card by itself.

To look at it without touching the reader or anything privileged:

```bash
omarchy-shell shell summon omarchy.fingerprint '{"demo": true}'
omarchy-shell shell summon omarchy.fingerprint '{"demo": "fail"}'
```

## Files

- `Fingerprint.qml`: opening, closing and keys. `Enrollment.qml`: one
  registration and Omarchy's helper.
- `FingerprintWindow.qml`, `PrintCard.qml`, `PrintWeb.qml`: window, card, print.
- `PrintLogic.js`: helper events, wording and web geometry.
