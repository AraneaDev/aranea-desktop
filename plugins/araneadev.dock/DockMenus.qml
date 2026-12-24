// The dock's right-click menus: an app's, and the apps button's with where the
// dock sits, the layout, when the dock is out and its background. Each of those
// opens its choices in a submenu beside the menu, on hover or on a click.
// Host Style.font exposes dynamic QObject tokens.
// qmllint disable missing-property
pragma ComponentBehavior: Bound
import QtQuick
import qs.Commons
import qs.Commons as Commons
import "../araneadev.shared" as Aranea

Item {
  id: menus

  // The dock's surface (DockSurface.qml).
  required property var surface
  // The dock's state (Dock.qml).
  readonly property var dock: menus.surface.dock
  // The app the menu is for, or null.
  property var item: null
  // Whether the apps button's menu is open.
  property bool settings: false
  // The slot the menu is centred on.
  property Item slot: null
  // The settings row whose submenu is open, or empty.
  property string section: ""
  // Whether a menu is open.
  readonly property bool open: menus.item !== null || menus.settings
  // The menu and its submenu, for the window's input mask.
  readonly property alias menu: menuCard
  // The submenu's card.
  readonly property alias submenu: submenuCard
  // Whether the submenu opens before the menu, for the rows' marks to point
  // that way.
  readonly property bool submenuBefore: submenuCard.x < menuCard.x
  // Narrowest a card is.
  readonly property int minimumWidth: Style.space(148)
  // Room between the dock and its menus.
  readonly property int gap: menus.surface.gap
  // Room inward of the dock for the menus: the tallest has four rows.
  readonly property int room: menuCard.rowHeight * 4 + menuCard.padding * 2 + menus.gap * 2
  // The same for a dock down a side: a menu and a submenu next to each other,
  // wide enough for any choice, so the window does not resize as one opens.
  readonly property int sideRoom: menus.widthFor(menus.allLabels()) * 2 + menus.gap * 2

  // The choices of each settings row, as value and label. The bar's edge is no
  // place for the dock, so it is not offered.
  readonly property var choices: ({
      position: [["top", "dock.positionTop"], ["bottom", "dock.positionBottom"], ["left", "dock.positionLeft"], ["right", "dock.positionRight"]].filter(function (choice) {
        return choice[0] !== menus.dock.barEdge
      }),
      layout: [["dwindle", "dock.layoutTiling"], ["floating", "dock.layoutFloating"], ["scrolling", "dock.layoutScrolling"]],
      visibility: [["always", "dock.visibilityAlways"], ["first-app", "dock.visibilityFirstApp"], ["hidden", "dock.visibilityHidden"]],
      background: [["auto", "dock.backgroundAuto"], ["glassy", "dock.backgroundGlassy"], ["none", "dock.backgroundClear"]]
    })
  // The choice in effect for each settings row. The layout is that of the
  // workspace being looked at.
  readonly property var current: ({
      position: menus.surface.position,
      layout: menus.dock.layouts.modes[menus.surface.workspaceId] || "dwindle",
      visibility: menus.dock.config.visibility,
      background: menus.dock.config.background
    })
  // The menu's rows.
  readonly property var rows: menus.settings ? ["position", "layout", "visibility", "background"].map(function (section) {
    return {
      label: Commons.I18n.t("dock." + section),
      section: section
    }
  }) : menus.rowsFor(menus.item)

  // The rows of an app's menu.
  function rowsFor(item): var {
    if (!item)
      return []
    var hasEntry = !!menus.dock.apps.entryFor(item)
    var running = item.windows.length > 0
    var list = []
    if (hasEntry && running)
      list.push({
        label: Commons.I18n.t("dock.newWindow"),
        action: "launch"
      })
    if (hasEntry)
      list.push({
        label: Commons.I18n.t(item.pinned ? "dock.removeFromDock" : "dock.keepInDock"),
        action: "pin"
      })
    if (running)
      list.push({
        label: Commons.I18n.t("dock.quit"),
        action: "quit",
        destructive: true
      })
    return list
  }

  // Every label a menu or submenu for the dock's settings can show.
  function allLabels(): var {
    var labels = []
    for (let section in menus.choices) {
      labels.push(Commons.I18n.t("dock." + section))
      menus.choices[section].forEach(function (choice) {
        labels.push(Commons.I18n.t(choice[1]))
      })
    }
    return labels
  }

  // Width of a card that shows some labels, with room for a mark after them.
  function widthFor(labels): int {
    var widest = labels.reduce(function (width, label) {
      return Math.max(width, metrics.advanceWidth(label))
    }, 0)
    return Math.max(menus.minimumWidth, Math.ceil(widest) + Style.space(64))
  }

  // Opens an app's menu at its slot.
  function openFor(item, slot): void {
    menus.settings = false
    menus.section = ""
    menus.item = item
    menus.slot = slot
  }

  // Opens the dock's settings at the apps button.
  function openSettings(slot): void {
    menus.item = null
    menus.section = ""
    menus.settings = true
    menus.slot = slot
  }

  // Closes whichever menu is open.
  function close(): void {
    menus.item = null
    menus.settings = false
    menus.section = ""
    menus.slot = null
  }

  // Carries out a row of an app's menu.
  function trigger(action: string): void {
    var item = menus.item
    menus.close()
    if (!item)
      return
    if (action === "launch")
      menus.dock.launch(item)
    else if (action === "pin")
      menus.dock.apps.setPinned(item.key, !item.pinned)
    else if (action === "quit")
      menus.dock.quit(item)
  }

  // Saves a choice of a submenu.
  function choose(section: string, value: string): void {
    menus.close()
    if (section === "layout")
      menus.setLayout(value)
    else if (section !== "position")
      menus.dock.run("omarchy-dock " + section + " " + value)
    else if (value !== menus.surface.position)
      menus.surface.mover.moveTo(value)
  }

  // A layout goes to the workspace the dock is on and becomes the default, as
  // under Appearance > Workspace Layout; other workspaces with windows keep
  // theirs. The layout commands act on the focused workspace, so a choice on
  // another monitor's dock focuses that one first. The default is saved only
  // when it changes, as saving it reloads Hyprland.
  function setLayout(mode: string): void {
    var command = "omarchy-hyprland-workspace-layout-toggle " + mode + " && if [[ $(omarchy-hyprland-workspace-layout-default) != \"" + mode + "\" ]]; then omarchy-hyprland-workspace-layout-default " + mode + "; fi"
    if (menus.surface.monitorName && !menus.surface.monitorFocused)
      command = "hyprctl dispatch " + Util.shellQuote("hl.dsp.focus({ monitor = \"" + menus.surface.monitorName + "\" })") + " >/dev/null && { " + command + "; }"
    menus.dock.run(command)
  }

  // Keeps a card between two limits.
  function within(value: real, low: real, high: real): real {
    return Math.max(low, Math.min(high, value))
  }

  // Where a card goes inward of the dock, centred on the slot.
  function menuPlace(card): point {
    if (!menus.slot)
      return Qt.point(0, 0)
    var body = menus.surface.body
    var centre = menus.slot.mapToItem(menus, menus.slot.width / 2, menus.slot.height / 2)
    if (!menus.surface.vertical) {
      let x = menus.within(centre.x - card.width / 2, menus.gap, menus.width - card.width - menus.gap)
      return Qt.point(x, menus.surface.position === "top" ? body.y + body.height + menus.gap : body.y - menus.gap - card.height)
    }
    var y = menus.within(centre.y - card.height / 2, menus.gap, menus.height - card.height - menus.gap)
    return Qt.point(menus.surface.position === "left" ? body.x + body.width + menus.gap : body.x - menus.gap - card.width, y)
  }

  // Where the submenu goes: beside the menu, away from the dock, sharing its
  // border, with its first row level with the row that opened it as far as the
  // room allows.
  function submenuPlace(card, row): point {
    if (!row)
      return Qt.point(0, 0)
    var after = menuCard.x + menuCard.width - 1
    var before = menuCard.x - card.width + 1
    var fits = after + card.width <= menus.width - menus.gap
    var x = menus.surface.position === "left" ? after : menus.surface.position === "right" ? before : Commons.I18n.rightToLeft ? (before >= menus.gap ? before : after) : (fits ? after : before)
    var body = menus.surface.body
    var low = menus.surface.position === "top" ? body.y + body.height + menus.gap : menus.gap
    var high = (menus.surface.position === "bottom" ? body.y : menus.height) - menus.gap - card.height
    return Qt.point(x, Math.max(low, Math.min(high, menuCard.y + row.y)))
  }

  FontMetrics {
    id: metrics
    font.family: Aranea.Typography.uiFamily
    font.pixelSize: Style.font.bodySmall
  }

  DockMenuCard {
    id: menuCard
    objectName: "dockMenu"

    // Where it goes.
    readonly property point place: menus.menuPlace(menuCard)

    visible: menus.surface.contentShown && menus.open
    width: menus.widthFor(menus.rows.map(function (row) {
      return row.label
    }))
    x: menuCard.place.x
    y: menuCard.place.y

    Repeater {
      id: rowRepeater
      model: menus.rows

      DockMenuRow {
        id: row
        required property var modelData
        height: menuCard.rowHeight
        text: row.modelData.label
        destructive: row.modelData.destructive === true
        submenu: !!row.modelData.section
        submenuBefore: menus.submenuBefore
        highlighted: row.submenu && menus.section === row.modelData.section
        onHoveredChanged: if (row.hovered && row.submenu)
          menus.section = row.modelData.section
        onTriggered: {
          if (row.submenu)
            menus.section = row.modelData.section
          else
            menus.trigger(row.modelData.action)
        }
      }
    }
  }

  DockMenuCard {
    id: submenuCard
    objectName: "dockSubmenu"

    // The settings row it belongs to.
    readonly property Item row: menus.settings && menus.section ? rowRepeater.itemAt(Object.keys(menus.choices).indexOf(menus.section)) : null
    // Its choices.
    readonly property var options: menus.choices[menus.section] || []
    // Where it goes.
    readonly property point place: menus.submenuPlace(submenuCard, submenuCard.row)

    visible: menuCard.visible && submenuCard.row !== null
    width: menus.widthFor(submenuCard.options.map(function (choice) {
      return Commons.I18n.t(choice[1])
    }))
    x: submenuCard.place.x
    y: submenuCard.place.y

    Repeater {
      model: submenuCard.options

      DockMenuRow {
        id: option
        required property var modelData
        height: submenuCard.rowHeight
        text: Commons.I18n.t(option.modelData[1])
        checked: menus.current[menus.section] === option.modelData[0]
        onTriggered: menus.choose(menus.section, option.modelData[0])
      }
    }
  }
}
