# Aranea speed test

`araneadev.speedtest` replaces Omarchy's internet speed test
(`omarchy.speedtest`) with one card for the internet and the disk. The Network
dropdown's speed test button and Omarchy's **Network Speed Test** menu entry
both open it. `araneadev.disk-speedtest` opens the same card on the disk.

## Behaviour

- Opening the internet test starts it. The disk test writes temporary files, so
  it waits for **Run**.
- `Enter` runs or stops the test, `Tab` changes test, `Esc` closes the card.
  Changing test or closing stops the traffic at once.
- The outer thread of the web is the download or read speed, the inner one the
  upload or write speed. The scale grows with the highest figure of the run.

## Files

- `SpeedTest.qml`: state and keys. `SpeedRun.qml`: one test and its helper
  (`omarchy-network-speedtest` or `omarchy-disk-speedtest`).
- `SpeedTestWindow.qml`, `SpeedCard.qml`, `WebDial.qml`: window, card and dial.
- `SpeedLogic.js`: parsing, scale, wording and web geometry.
