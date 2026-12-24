// The dropdown's one keyboard cursor: which section and row it is on, which
// row the user deliberately chose, and how it moves and follows that row as
// lists change. It decides where Enter would act and never acts itself.
import QtQuick
import "NetworkLogic.js" as NetworkLogic
import "../araneadev.shared/CursorLogic.js" as CursorLogic

Item {
  id: root
  visible: false

  // The networks in range and the passphrase prompt, which pins its row.
  required property NetworkWifi wifi
  // The bands to choose from and the one pinned.
  required property NetworkDnsBand bands
  // The shown header actions as {key}, in display order.
  property var headerRows: []
  // The Saved rows, keyed by uuid.
  property var savedRows: []
  // The DNS providers, in display order.
  property var dnsProviders: []
  // Whether the band section shows.
  property bool canSelectBand: false
  // Whether its pills show too, not just the Automatic switch.
  property bool bandPillsVisible: false

  // Whether keyboard/mouse navigation has placed a cursor anywhere yet.
  property bool cursorActive: false
  // True while the keyboard drives the cursor; any pointer action clears it.
  // The view outlines the cursor only then, so the mouse never shows one.
  property bool keyboardCursor: false
  // Keyboard focus zone for the panel. j/k crosses row boundaries:
  // header actions ⇄ band ⇄ DNS row ⇄ Wi-Fi networks. h/l move
  // within header actions, band pills, or DNS providers.
  property string focusSection: "dns"  // "header" | "band" | "dns" | "wifi" | "saved"
  // The section the user last deliberately put the cursor in (a move,
  // click, a keyboard reveal, or "wifi" from open's row-0 placement; never
  // a hover). An automatic move (a section emptying or hiding under the
  // cursor) changes focusSection but not this, so keyboard actions there
  // refuse until the user picks a row.
  property string cursorChosenSection: ""
  // Index into the header action row (QR / speed test / Wi-Fi toggle) for keyboard nav.
  property int headerIndex: 0
  // The header action ("qr", "speed" or "toggle") the cursor was put on, so
  // an action appearing or vanishing never slides another under it.
  property string headerCursorKey: ""
  // Index into bandAvailable for keyboard nav within the band pills.
  property int bandIndex: 0
  // The band section has up to two cursor rows: the Automatic switch on the
  // header line, then the pills. Same shape as wifiActionFocused.
  property bool bandAutoFocused: true
  // The band control the cursor was put on: a pill's band, or "auto" for
  // the Automatic switch (see headerCursorKey).
  property string bandCursorKey: ""
  // Index into dnsProviders for keyboard nav.
  property int dnsIndex: 0
  // Index into the networks for keyboard navigation. -1 = no selection.
  property int selectedIndex: -1
  // Whether the forget/action affordance on the selected row has keyboard focus.
  property bool wifiActionFocused: false
  // The SSID of the Wi-Fi row the cursor was deliberately put on (a move,
  // click, open or keyboard reveal; never a hover), so the cursor follows that
  // network when a scan re-sorts the list. Never adopted from a clamp: when
  // the network is gone it's "" and keyboard actions refuse until the user
  // picks a row (CursorLogic.followCursor).
  property string wifiCursorSsid: ""
  // The cursor's row in the Saved section.
  property int savedIndex: 0
  // Whether the cursor sits on the Saved row's forget button.
  property bool savedActionFocused: false
  // The uuid of the Saved row the cursor was put on (see wifiCursorSsid).
  property string savedCursorKey: ""

  // The header cursor stays on the action it was put on.
  onHeaderRowsChanged: {
    clampHeaderIndex()
    followHeaderCursor()
  }

  // A band section hiding under the cursor sends it to DNS; the outline
  // hides until the next key.
  onCanSelectBandChanged: {
    if (canSelectBand)
      return
    if (focusSection === "band") {
      focusSection = "dns"
      bandAutoFocused = true
    }
    if (cursorChosenSection === "band")
      keyboardCursor = false
  }

  // Collapsing the pills out from under the cursor would leave it pointing at
  // nothing, so send it up to the switch that is still on screen.
  onBandPillsVisibleChanged: {
    if (!bandPillsVisible)
      bandAutoFocused = true
  }

  // A cursor in Saved follows its profile. When Saved empties under it, it
  // moves on its own, so the outline hides until the next key.
  onSavedRowsChanged: {
    var next = CursorLogic.followShown(savedRows, savedCursorKey, savedIndex, keyboardCursor)
    savedIndex = Math.max(0, next.index)
    savedCursorKey = next.key
    if (!next.confirmed)
      savedActionFocused = false
    if (focusSection !== "saved")
      return
    keyboardCursor = next.keyboard
    if (savedRows.length > 0)
      return
    let fallback = NetworkLogic.savedEmptyFallback(wifi.networks.length)
    keyboardCursor = false
    focusSection = fallback.section
    if (fallback.section === "wifi") {
      selectedIndex = fallback.index
      wifiCursorSsid = fallback.key
      wifiActionFocused = false
    }
  }

  Connections {
    target: root.wifi
    function onNetworksChanged() {
      root.settleWifiIndex()
      root.followWifiCursor()
    }
  }

  Connections {
    target: root.bands
    function onBandAvailableChanged() {
      root.followBandCursor()
    }
  }

  // Places the cursor for a fresh open, hidden until the first key: the
  // host calls it after refreshing the lists. The first network is a
  // deliberate placement, so it is chosen (NetworkLogic.openChoice); with no
  // Wi-Fi rows nothing is until the user moves, clicks or reveals the
  // outline (which chooses what it shows). Saved starts on its first row
  // too, followed until the user picks; the header and band take theirs on
  // a move or click.
  function open() {
    selectedIndex = wifi.networks.length > 0 ? 0 : -1
    wifiActionFocused = false
    focusSection = wifi.networks.length > 0 ? "wifi" : "dns"
    dnsIndex = Math.max(0, dnsProviders.indexOf(bands.dnsProvider))
    syncBandIndex()
    cursorActive = false
    hide()
    var choice = NetworkLogic.openChoice(wifiKeyRows())
    cursorChosenSection = choice.chosen
    wifiCursorSsid = choice.key
    savedIndex = 0
    savedCursorKey = savedRows.length > 0 ? savedRows[0].key : ""
    bandCursorKey = ""
    headerCursorKey = ""
  }

  // Hides the outline and leaves Saved's forget button.
  function hide() {
    keyboardCursor = false
    savedActionFocused = false
  }

  // Puts the cursor on Wi-Fi row INDEX, for a click on it.
  function placeOnWifi(index) {
    cursorActive = true
    focusSection = "wifi"
    selectedIndex = index
    wifiActionFocused = false
    chooseCursorRow("wifi")
  }

  // Moves the cursor for an arrow key. The first key after opening or after
  // mouse use only reveals the cursor where it is; stock lets an upward
  // first press move as well.
  function navigate(dx, dy) {
    var revealing = !cursorActive || !keyboardCursor
    if (revealing)
      revealCursor()
    if (revealing && dy >= 0)
      return
    if (dy !== 0)
      moveVerticalBy(dy)
    if (dx !== 0)
      moveHorizontalBy(dx)
  }

  // Whether Enter or x may act where the cursor is. On a hidden cursor (a
  // fresh open, or after pointer use) it only reveals it, as arrows do, and
  // the revealed row is the next press's target. A row that changed under a
  // shown outline is refused (NetworkLogic.pressOutcome).
  function press() {
    var outcome = NetworkLogic.pressOutcome(cursorTarget(focusSection), cursorActive, keyboardCursor)
    if (outcome !== "act" && outcome !== "refuse")
      revealCursor()
    return outcome === "act"
  }

  // Keeps the Wi-Fi index on a row as scans refresh the list, before
  // followWifiCursor puts it back on its network. An emptied list (station
  // gone, e.g. Wi-Fi off) bounces the cursor to DNS, so the panel never ends
  // up without one; an open prompt pins its own row. Forget focus drops when
  // the row now under the old index has nothing to forget.
  function settleWifiIndex() {
    var rows = wifi.networks
    if (rows.length === 0) {
      selectedIndex = -1
      if (focusSection === "wifi")
        focusSection = "dns"
    } else if (wifi.passwordSsid !== "") {
      let passwordIndex = wifi.indexForSsid(wifi.passwordSsid)
      if (passwordIndex >= 0) {
        selectedIndex = passwordIndex
        focusSection = "wifi"
      }
    } else if (selectedIndex >= rows.length) {
      selectedIndex = rows.length - 1
    } else if (selectedIndex < 0 && wifi.active) {
      selectedIndex = 0
    }
    if (!canForgetAt(selectedIndex))
      wifiActionFocused = false
  }

  // Follows the network, or the prompt's, that the cursor was put on
  // (CursorLogic.followShown): a lost row under the outline hides it. A lost
  // row, or one that can no longer be forgotten, drops the forget focus, so
  // Enter can't turn into a disconnect.
  function followWifiCursor() {
    if (wifi.networks.length === 0) {
      if (cursorChosenSection === "wifi")
        keyboardCursor = false
      wifiCursorSsid = ""
      return
    }
    var key = wifi.passwordSsid !== "" ? wifi.passwordSsid : wifiCursorSsid
    var next = CursorLogic.followShown(wifiKeyRows(), key, selectedIndex, keyboardCursor)
    selectedIndex = next.index
    wifiCursorSsid = next.key
    if (focusSection === "wifi")
      keyboardCursor = next.keyboard
    if (!next.confirmed || !canForgetAt(next.index))
      wifiActionFocused = false
  }

  // Keeps the band cursor on the band it was put on as scans change which
  // bands there are.
  function followBandCursor() {
    var count = bands.bandAvailable.length
    if (bandIndex > count - 1)
      bandIndex = Math.max(0, count - 1)
    if (bandCursorKey === "auto")
      return
    var next = CursorLogic.followShown(bandKeyRows(), bandCursorKey, bandIndex, keyboardCursor)
    if (next.index >= 0)
      bandIndex = next.index
    bandCursorKey = next.key
    if (focusSection === "band")
      keyboardCursor = next.keyboard
  }

  // Whether Wi-Fi row INDEX exists and has a forget button.
  function canForgetAt(index) {
    return index >= 0 && index < wifi.networks.length && wifi.canForgetNetwork(wifi.networks[index])
  }

  // Keeps headerIndex within [0, headerRows.length - 1].
  function clampHeaderIndex() {
    var max = Math.max(0, headerRows.length - 1)
    if (headerIndex > max)
      headerIndex = max
    if (headerIndex < 0)
      headerIndex = 0
  }

  // Moves the header cursor by delta, clamped to the available actions.
  function selectHeaderByDelta(delta) {
    headerIndex = Math.max(0, Math.min(headerRows.length - 1, headerIndex + delta))
  }

  // Moves the keyboard cursor to a header action, from a mouse hover.
  function setHeaderCursor(index) {
    cursorActive = true
    focusSection = "header"
    headerIndex = index
  }

  // Moves the DNS provider cursor by delta, clamped to dnsProviders.
  function selectDnsByDelta(delta) {
    dnsIndex = Math.max(0, Math.min(dnsProviders.length - 1, dnsIndex + delta))
  }

  // Moves the band pill cursor by delta, clamped to bandAvailable.
  function selectBandByDelta(delta) {
    bandIndex = Math.max(0, Math.min(bands.bandAvailable.length - 1, bandIndex + delta))
  }

  // Park the cursor on the pinned band, so opening the panel highlights the
  // pill the user would expect. Under Automatic there are no pills, so the
  // cursor belongs on the switch.
  function syncBandIndex() {
    var idx = bands.bandAvailable.indexOf(bands.bandSelected)
    bandIndex = idx >= 0 ? idx : 0
    bandAutoFocused = !bandPillsVisible
  }

  // Moves focus onto/off of the selected row's forget action.
  function selectWifiActionByDelta(delta) {
    if (selectedIndex < 0 || selectedIndex >= wifi.networks.length)
      return
    if (!wifi.canForgetNetwork(wifi.networks[selectedIndex])) {
      wifiActionFocused = false
      return
    }
    if (delta > 0)
      wifiActionFocused = true
    else if (delta < 0)
      wifiActionFocused = false
  }

  // Wi-Fi rows as {key} for the NetworkLogic cursor rules.
  function wifiKeyRows() {
    return wifi.networks.map(function (n) {
      return {
        key: n ? n.ssid : ""
      }
    })
  }

  // The band pills as {key}, in bandIndex order.
  function bandKeyRows() {
    return bands.bandAvailable.map(function (b) {
      return {
        key: b
      }
    })
  }

  // SECTION's rows as {key}, or [] for a section without keyed rows.
  function sectionKeyRows(section) {
    if (section === "header")
      return headerRows
    if (section === "band")
      return bandKeyRows()
    if (section === "wifi")
      return wifiKeyRows()
    if (section === "saved")
      return savedRows
    return []
  }

  // The key SECTION's cursor was put on.
  function sectionKey(section) {
    if (section === "header")
      return headerCursorKey
    if (section === "band")
      return bandCursorKey
    if (section === "wifi")
      return wifiCursorSsid
    if (section === "saved")
      return savedCursorKey
    return ""
  }

  // Records KEY as the row SECTION's cursor was put on.
  function setSectionKey(section, key) {
    if (section === "header")
      headerCursorKey = key
    else if (section === "band")
      bandCursorKey = key
    else if (section === "wifi")
      wifiCursorSsid = key
    else if (section === "saved")
      savedCursorKey = key
  }

  // Puts SECTION's cursor key on whatever row (or band control) it now
  // shows and records SECTION as chosen: only for deliberate placements (a
  // move or click).
  function chooseCursorRow(section) {
    cursorChosenSection = section
    if (section === "band" && bandAutoFocused) {
      bandCursorKey = "auto"
      return
    }
    var row = sectionKeyRows(section)[cursorIndexIn(section)]
    setSectionKey(section, row && typeof row.key === "string" ? row.key : "")
  }

  // Shows the keyboard cursor where it is and makes that its choice: the
  // outline marks Enter's target, so the revealed section and row
  // (NetworkLogic.revealTarget) are what the next Enter acts on. Nothing
  // else changes.
  function revealCursor() {
    cursorActive = true
    keyboardCursor = true
    var next = NetworkLogic.revealTarget(cursorTarget(focusSection))
    cursorChosenSection = next.chosen
    if (!next.fixed)
      setSectionKey(focusSection, next.key)
  }

  // Whether the keyboard may act on the cursor in SECTION: it's the section
  // the user chose, and the cursor still sits on the row (or band control)
  // they chose and can see (NetworkLogic.keyTargetConfirmed). DNS's pills
  // never move. Keyboard actions refuse otherwise, so a re-sort, a vanished
  // row or an automatic move never retargets a key press.
  function cursorRowConfirmed(section) {
    return NetworkLogic.keyTargetConfirmed(cursorTarget(section))
  }

  // The cursor's target in SECTION for NetworkLogic.keyTargetConfirmed and
  // pressOutcome: the section, the one last chosen, whether its controls
  // never move (DNS), and its rows, key and index.
  function cursorTarget(section) {
    var auto = section === "band" && bandAutoFocused
    return {
      section: section,
      chosen: cursorChosenSection,
      fixed: section === "dns",
      rows: auto ? [
        {
          key: "auto"
        }
      ] : sectionKeyRows(section),
      key: sectionKey(section),
      index: auto ? 0 : cursorIndexIn(section)
    }
  }

  // The cursor's index within its section.
  function cursorIndexIn(section) {
    if (section === "header")
      return headerIndex
    if (section === "band")
      return bandIndex
    if (section === "dns")
      return dnsIndex
    if (section === "wifi")
      return selectedIndex
    if (section === "saved")
      return savedIndex
    return -1
  }

  // Moves the cursor one row up (DY < 0) or down through header, band,
  // DNS, Wi-Fi and Saved, skipping whatever isn't on screen.
  function moveVerticalBy(dy) {
    var next = NetworkLogic.moveVertical({
      section: focusSection,
      index: cursorIndexIn(focusSection),
      bandAuto: bandAutoFocused
    }, dy, {
      header: headerRows.length,
      band: canSelectBand,
      bandPills: bandPillsVisible,
      wifi: wifi.networks.length,
      saved: savedRows.length
    })
    if (next.section === "header" && focusSection !== "header")
      headerIndex = 0
    else if (next.section === "wifi")
      selectedIndex = next.index
    else if (next.section === "saved")
      savedIndex = next.index
    bandAutoFocused = next.bandAuto
    wifiActionFocused = false
    savedActionFocused = false
    focusSection = next.section
    // A keyboard move is a deliberate choice of the row it lands on.
    chooseCursorRow(next.section)
  }

  // Moves the cursor sideways within its section, with stock's helpers. A
  // pick in the header, band pills or DNS is a deliberate choice of what it
  // lands on (NetworkLogic.sidewaysChooses).
  function moveHorizontalBy(dx) {
    var section = focusSection
    var bandAuto = bandAutoFocused
    if (section === "header")
      selectHeaderByDelta(dx)
    else if (section === "band") {
      if (!bandAuto)
        selectBandByDelta(dx)
    } else if (section === "dns")
      selectDnsByDelta(dx)
    else if (section === "wifi")
      selectWifiActionByDelta(dx)
    else if (section === "saved" && savedIndex < savedRows.length)
      savedActionFocused = dx > 0
    if (NetworkLogic.sidewaysChooses(section, bandAuto))
      chooseCursorRow(section)
  }

  // Keeps the header cursor on the action it was put on as actions appear
  // and vanish (stock only clamps the index); a lost action under the
  // outline hides it (CursorLogic.followShown).
  function followHeaderCursor() {
    var next = CursorLogic.followShown(headerRows, headerCursorKey, headerIndex, keyboardCursor)
    if (next.index >= 0)
      headerIndex = next.index
    headerCursorKey = next.key
    if (focusSection === "header")
      keyboardCursor = next.keyboard
  }
}
