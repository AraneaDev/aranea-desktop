// The Aranea Network dropdown's view: the header, a VPN status line under
// it (pointer-only; hidden with nothing up), then the pinned Link,
// Interfaces, Band and DNS sections, then the Wi-Fi list and the Saved
// profiles scrolling together in a Flickable (objectName "wifiScroll")
// capped at maxScrollHeight, the empty text and a key-hint line. Drawn from
// one plain view object (Panel.networkView) plus a few fast-changing
// properties kept out of it, and reporting every user action through a
// single action signal. No NetworkManager objects here, so tests drive it
// with fixtures.
//
// Anything that moves rows or controls under a still pointer without
// rebuilding them (the VPN status line showing or hiding, a section
// growing, the prompt opening, a scroll) stamps layoutChangedAt, which the
// Wi-Fi and Saved rows, their forget buttons, the band and DNS pills and
// the band's Automatic switch read through pointerGate: a click within
// 300 ms of it is ignored unless the pointer has really moved there since.
import QtQuick
import qs.Commons
import qs.Ui
import "../araneadev.shared" as Aranea
import "NetworkLogic.js" as NetworkLogic

Column {
  id: dropdown

  // View state built by Panel.networkView: {header, interfaces, vpnLine,
  // band, dns, wifi, saved, cursor, emptyText}. Rebuilt only when rows
  // change; vpnLine is the VPN status line's text, "" when hidden.
  // band.options/dns.options carry no selected flag (stable regardless of
  // which is picked); band.selectedBand and dns.selectedProvider say which
  // pill is chosen, and dns.pendingProvider (a pick not yet confirmed by
  // actionProc exiting, "" for none) pulses that pill busy.
  property var view: ({})
  // Cap on the Wi-Fi/Saved scroll area's height, so a busy neighbourhood
  // doesn't grow the popup past the screen.
  property real maxScrollHeight: Style.space(280)
  // The header caption's opacity, animated by Panel between phrases.
  property real captionOpacity: 1
  // The Link stats, already formatted (NetworkLinkSection's shape).
  property var stats: ({})
  // Rate samples for the graph, oldest first: [{rx, tx}].
  property var graph: []
  // Per-SSID Wi-Fi action status: {ssid: {text, failed, busy}}.
  property var wifiStatus: ({})
  // Per-uuid Saved action state: {uuid: {busy, failed, text}}.
  property var savedStatus: ({})
  // The passphrase prompt: {ssid, enterprise, busy, failed, passphrase,
  // identity}; ssid "" while closed.
  property var prompt: ({
      ssid: "",
      enterprise: false,
      busy: false,
      failed: false,
      passphrase: "",
      identity: ""
    })
  // Cursor object from the view, or a neutral one.
  readonly property var cursor: view && view.cursor ? view.cursor : ({
      active: false,
      section: "",
      index: -1,
      action: false,
      bandAuto: false
    })
  // The view's Wi-Fi part, or an empty one.
  readonly property var wifi: view && view.wifi ? view.wifi : ({
      available: false,
      scanning: false,
      disabled: false,
      rows: []
    })
  // The view's band part, or a hidden one.
  readonly property var band: view && view.band ? view.band : ({
      visible: false
    })
  // Filters synthetic hover from rows and controls moving under a still
  // pointer (e.g. the Wi-Fi list changing underneath the cursor), and
  // carries layoutChangedAt to the controls that settle clicks.
  readonly property alias pointerGate: gate
  // When the layout last shifted under the pointer (Date.now()), 0 for
  // never; see noteLayoutChange.
  property real layoutChangedAt: 0

  // Emitted for every user action, NAME with its ARG:
  //   qr, speed, toggleWifi (null): the header's actions;
  //   copy ({value}): a copyable Link value was clicked;
  //   openVpn (null): the VPN status line was clicked (pointer-only; no
  //     cursor, no keyboard path);
  //   bandAuto (null): the band's Automatic switch;
  //   band ({key}), dns ({key}): a band or DNS pill;
  //   wifiPrimary ({index, key}), wifiForget ({index, key}): a Wi-Fi row,
  //     its forget;
  //   promptSubmit, promptCancel (null): Enter and Esc in the prompt;
  //   promptConnect (null): the prompt's connect button (a pointer action);
  //   passphraseEdited ({text}), identityEdited ({text}): prompt typing;
  //   savedForget ({index, key}): a Saved row's forget;
  // Row actions carry the row's key as the view saw it, so the host can
  // refuse one whose row changed underneath the click.
  //   hover ({section, index, action}): the pointer moved onto something
  //     (through the gate) in "header", "band" (adds auto: true for the
  //     Automatic switch, index 0), "dns", "wifi" or "saved"; action is
  //     true on a forget button. Leaving a forget button adds leave: true,
  //     so the host only drops the action focus there.
  signal action(string name, var arg)

  // Stamps layoutChangedAt: something moved rows without rebuilding them.
  function noteLayoutChange() {
    dropdown.layoutChangedAt = Date.now()
  }

  // Resets the pointer gate; called after every keyboard-driven move so a
  // stale pointer sample never steals the cursor back.
  function disarmPointer() {
    gate.reset()
  }

  // The cursor's index in SECTION, or -1 when the cursor isn't active there.
  function cursorIn(section) {
    return cursor.active && cursor.section === section ? cursor.index : -1
  }

  // ROWS[INDEX]'s key, or "" when there's no such row.
  function keyAt(rows, index) {
    var row = rows ? rows[index] : null
    return row && typeof row.key === "string" ? row.key : ""
  }

  // Reports row action NAME for INDEX in ROWS, with the row's key.
  function rowAction(name, rows, index) {
    dropdown.action(name, {
      index: index,
      key: dropdown.keyAt(rows, index)
    })
  }

  // Reports a hover on SECTION's INDEX (ACTION on its forget button).
  function hover(section, index, action) {
    dropdown.action("hover", {
      section: section,
      index: index,
      action: action
    })
  }

  // Reports the pointer leaving SECTION's INDEX's forget button.
  function leaveAction(section, index) {
    dropdown.action("hover", {
      section: section,
      index: index,
      action: false,
      leave: true
    })
  }

  // Scrolls SECTION's ("wifi" or "saved") INDEX row into view inside the
  // scroll area; a section's first row brings its caption (and the
  // hairline above it) along. No-op for
  // pinned sections or an out-of-range row. Panel calls it for keyboard
  // moves only, so the pointer never scrolls the list.
  function ensureVisible(section, index) {
    if (section !== "wifi" && section !== "saved")
      return
    var row = section === "wifi" ? wifiSection.rowWrapperAt(index) : savedSection.rowWrapperAt(index)
    if (!row)
      return
    var sep = section === "wifi" ? wifiSeparator : savedSeparator
    var top = index === 0 ? sep.y : row.mapToItem(scrollColumn, 0, 0).y
    var bottom = row.mapToItem(scrollColumn, 0, 0).y + row.height
    if (top < wifiScroll.contentY)
      wifiScroll.contentY = top
    else if (bottom > wifiScroll.contentY + wifiScroll.height)
      wifiScroll.contentY = bottom - wifiScroll.height
  }

  spacing: Style.space(14)

  // A web-thread divider above a section, shown with it.
  component Separator: Aranea.WebDivider {
    objectName: "separator"
    width: parent ? parent.width : 0
  }

  NetworkHeader {
    width: parent.width
    glyph: dropdown.view.header ? dropdown.view.header.glyph || "" : ""
    title: dropdown.view.header ? dropdown.view.header.title || "" : ""
    caption: dropdown.view.header ? dropdown.view.header.caption || "" : ""
    uplink: dropdown.view.header ? dropdown.view.header.uplink || "" : ""
    captionOpacity: dropdown.captionOpacity
    canPortal: !!(dropdown.view.header && dropdown.view.header.canPortal)
    canQr: !!(dropdown.view.header && dropdown.view.header.canQr)
    canSpeed: !!(dropdown.view.header && dropdown.view.header.canSpeed)
    canToggle: !!(dropdown.view.header && dropdown.view.header.canToggle)
    wifiOn: !!(dropdown.view.header && dropdown.view.header.wifiOn)
    toggleHint: dropdown.view.header ? dropdown.view.header.toggleHint || "" : ""
    scanning: !!(dropdown.view.header && dropdown.view.header.scanning)
    cursorIndex: dropdown.cursorIn("header")
    pointerGate: dropdown.pointerGate
    onPortal: dropdown.action("portal", null)
    onQr: dropdown.action("qr", null)
    onSpeed: dropdown.action("speed", null)
    onToggleWifi: dropdown.action("toggleWifi", null)
    onHoverAction: function (index) {
      dropdown.hover("header", index, false)
    }
  }
  Text {
    id: vpnLine
    objectName: "vpnLine"
    width: parent.width
    visible: (dropdown.view.vpnLine || "") !== ""
    text: dropdown.view.vpnLine || ""
    color: Util.alpha(Aranea.DesignTokens.foreground, Aranea.DesignTokens.secondaryOpacity)
    font.family: Aranea.Typography.uiFamily
    font.pixelSize: Style.font.caption
    elide: Text.ElideRight

    Aranea.HoverTint {
      z: -1
      pointerGate: dropdown.pointerGate
    }
    // Pointer only: opening the VPN dropdown isn't part of the keyboard
    // chain, so this draws no cursor outline and takes no keyboard focus.
    MouseArea {
      anchors.fill: parent
      cursorShape: Qt.PointingHandCursor
      onClicked: dropdown.action("openVpn", null)
    }
  }
  Separator {
    visible: linkSection.visible
  }
  NetworkLinkSection {
    id: linkSection
    width: parent.width
    onYChanged: dropdown.noteLayoutChange()
    onHeightChanged: dropdown.noteLayoutChange()
    stats: dropdown.stats
    samples: dropdown.graph
    pointerGate: dropdown.pointerGate
    onCopy: function (value) {
      dropdown.action("copy", {
        value: value
      })
    }
  }
  Separator {
    visible: interfacesSection.visible
  }
  NetworkInterfacesSection {
    id: interfacesSection
    width: parent.width
    onYChanged: dropdown.noteLayoutChange()
    onHeightChanged: dropdown.noteLayoutChange()
    rows: dropdown.view.interfaces || []
  }
  Separator {
    visible: bandSection.visible
  }
  NetworkBandSection {
    id: bandSection
    width: parent.width
    onYChanged: dropdown.noteLayoutChange()
    onHeightChanged: dropdown.noteLayoutChange()
    visible: !!dropdown.band.visible
    title: dropdown.band.title || ""
    auto: dropdown.band.auto !== false
    currentLabel: dropdown.band.currentLabel || ""
    pillsVisible: !!dropdown.band.pillsVisible
    options: dropdown.band.options || []
    selectedBand: typeof dropdown.band.selectedBand === "string" ? dropdown.band.selectedBand : ""
    busy: !!dropdown.band.busy
    cursorAuto: dropdown.cursor.active && dropdown.cursor.section === "band" && !!dropdown.cursor.bandAuto
    cursorIndex: dropdown.cursor.active && dropdown.cursor.section === "band" && !dropdown.cursor.bandAuto ? dropdown.cursor.index : -1
    pointerGate: dropdown.pointerGate
    onToggleAuto: dropdown.action("bandAuto", null)
    onPick: function (key) {
      dropdown.action("band", {
        key: key
      })
    }
    onPillHovered: function (auto, index) {
      dropdown.action("hover", {
        section: "band",
        index: auto ? 0 : index,
        action: false,
        auto: auto
      })
    }
  }
  Separator {
    visible: dnsSection.visible
  }
  NetworkDnsSection {
    id: dnsSection
    width: parent.width
    onYChanged: dropdown.noteLayoutChange()
    onHeightChanged: dropdown.noteLayoutChange()
    visible: options.length > 0
    options: dropdown.view.dns && dropdown.view.dns.options ? dropdown.view.dns.options : []
    selectedProvider: dropdown.view.dns && typeof dropdown.view.dns.selectedProvider === "string" ? dropdown.view.dns.selectedProvider : ""
    pendingProvider: dropdown.view.dns && typeof dropdown.view.dns.pendingProvider === "string" ? dropdown.view.dns.pendingProvider : ""
    cursorIndex: dropdown.cursorIn("dns")
    pointerGate: dropdown.pointerGate
    onPick: function (key) {
      dropdown.action("dns", {
        key: key
      })
    }
    onPillHovered: function (index) {
      dropdown.hover("dns", index, false)
    }
  }
  Flickable {
    id: wifiScroll
    objectName: "wifiScroll"
    width: parent.width
    height: Math.min(scrollColumn.implicitHeight, dropdown.maxScrollHeight)
    // From the inputs, not the sections' own visible: a child reads
    // invisible while its parent is, so that would latch hidden for good.
    visible: !!dropdown.wifi.available || (dropdown.view.saved || []).length > 0
    contentWidth: width
    contentHeight: scrollColumn.implicitHeight
    clip: true
    interactive: contentHeight > height
    boundsBehavior: Flickable.StopAtBounds
    onYChanged: dropdown.noteLayoutChange()
    onHeightChanged: dropdown.noteLayoutChange()
    onContentYChanged: dropdown.noteLayoutChange()

    Column {
      id: scrollColumn
      width: wifiScroll.width
      spacing: Style.space(14)
      onHeightChanged: dropdown.noteLayoutChange()

      Separator {
        id: wifiSeparator
        visible: wifiSection.visible
      }
      NetworkWifiSection {
        id: wifiSection
        width: parent.width
        rows: dropdown.wifi.rows || []
        status: dropdown.wifiStatus
        prompt: dropdown.prompt
        scanning: !!dropdown.wifi.scanning
        available: !!dropdown.wifi.available
        disabled: !!dropdown.wifi.disabled
        cursorIndex: dropdown.cursorIn("wifi")
        cursorAction: !!dropdown.cursor.action
        pointerGate: dropdown.pointerGate
        onLayoutShifted: dropdown.noteLayoutChange()
        onPrimary: function (index) {
          dropdown.rowAction("wifiPrimary", dropdown.wifi.rows, index)
        }
        onForget: function (index) {
          dropdown.rowAction("wifiForget", dropdown.wifi.rows, index)
        }
        onHovered: function (index, action) {
          dropdown.hover("wifi", index, action)
        }
        onActionLeft: function (index) {
          dropdown.leaveAction("wifi", index)
        }
        onPromptSubmit: dropdown.action("promptSubmit", null)
        onPromptConnect: dropdown.action("promptConnect", null)
        onPromptCancel: dropdown.action("promptCancel", null)
        onPassphraseEdited: function (text) {
          dropdown.action("passphraseEdited", {
            text: text
          })
        }
        onIdentityEdited: function (text) {
          dropdown.action("identityEdited", {
            text: text
          })
        }
      }
      Separator {
        id: savedSeparator
        visible: savedSection.visible
      }
      NetworkSavedSection {
        id: savedSection
        width: parent.width
        rows: dropdown.view.saved || []
        status: dropdown.savedStatus
        cursorIndex: dropdown.cursorIn("saved")
        cursorAction: !!dropdown.cursor.action
        pointerGate: dropdown.pointerGate
        onYChanged: dropdown.noteLayoutChange()
        onForget: function (index) {
          dropdown.rowAction("savedForget", dropdown.view.saved, index)
        }
        onHovered: function (index, action) {
          dropdown.hover("saved", index, action)
        }
        onActionLeft: function (index) {
          dropdown.leaveAction("saved", index)
        }
      }
    }
  }
  Text {
    objectName: "emptyText"
    width: parent.width
    visible: (dropdown.view.emptyText || "") !== "" && (dropdown.wifi.rows || []).length === 0 && (dropdown.view.saved || []).length === 0 && !dropdown.wifi.available
    text: dropdown.view.emptyText || ""
    color: Util.alpha(Aranea.DesignTokens.foreground, Aranea.DesignTokens.secondaryOpacity)
    font.family: Aranea.Typography.uiFamily
    font.pixelSize: Style.font.body
    wrapMode: Text.WordWrap
  }
  Aranea.StraylightLabel {
    objectName: "keyHint"
    width: parent.width
    tracked: false
    // Secondary foreground, not violet: violet falls below 3:1 when the
    // dropdown opens over a white window.
    color: Util.alpha(Aranea.DesignTokens.foreground, Aranea.DesignTokens.secondaryOpacity)
    // What Enter does where the keyboard cursor is.
    text: NetworkLogic.keyHint(dropdown.cursor.active ? dropdown.cursor.section : "")
    elide: Text.ElideRight
  }

  PointerMoveGate {
    id: gate
    // The dropdown's last layout shift, for the controls' clickSettled().
    property real layoutChangedAt: dropdown.layoutChangedAt

    referenceItem: dropdown
  }
}
