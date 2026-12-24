# Aranea Wi-Fi sharing

`araneadev.wifiqr` replaces Omarchy's Wi-Fi sharing card (`omarchy.wifiqr`). The
Network dropdown's QR button and Omarchy's **QR Code** menu entry both open it.

## Behaviour

- The code comes from `omarchy-network-qr`. Company networks that need a user
  name cannot be shared; the card says so.
- The password is read only when you ask for it. `Enter` shows or hides it and
  `C` copies it, marked secret so clipboard history skips it.
- Hiding the password or closing the card forgets it.

## Files

- `WifiQr.qml`: state, keys and helpers.
- `WifiQrWindow.qml`, `WifiQrCard.qml`: window and card.
- `QrLogic.js`: parsing, code drawing and wording.
