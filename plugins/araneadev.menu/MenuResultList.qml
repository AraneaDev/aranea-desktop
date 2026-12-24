// Result list and fold affordances for the menu card.
//
// Two separate highlights. The keyboard cursor is the mint outline on
// selectedIndex, drawn while cursorActive (Menu.qml: whenever Enter has a
// target); hover never moves it. Hover draws the menu's
// selected fill on the row under the pointer, but only after a real
// pointer move (PointerMoveGate), and it clears when the rows change or
// scroll under the pointer. Clicks are keyed by the row's item id: a
// press records it and the release is refused when the row holds another
// item by then, or within 300 ms of the rows changing or scrolling under
// the pointer (layoutChangedAt, the list's own scroll stamp) unless the
// pointer has really moved onto the row since (ClickSettle).
// qmllint disable missing-property unqualified
import QtQuick
import QtQuick.Effects
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "../araneadev.shared" as Aranea
import "../araneadev.shared/ClickSettle.js" as ClickSettle
import "DesktopResultPresentation.js" as ResultPresentation

Item {
  id: results
  // Public contract member.
  property var model: null
  // Public contract member.
  property var appLibrary: null
  // Public contract member.
  property int selectedIndex: -1
  // Whether the keyboard outline shows on selectedIndex.
  property bool cursorActive: false
  // Public contract member.
  property string filterText: ""
  // Public contract member.
  property bool fullRootHeader: false
  // Public contract member.
  property color background: Commons.Color.menu.background
  // Whether the list sits on a Straylight glass slab: rows light with
  // StraylightSelection, and the rows themselves fade out at the scroll
  // edges (a painted fade would band over the glass).
  property bool straylight: false
  // Height of the top scroll fade.
  readonly property real topFadeHeight: Math.min(Style.space(28), height / 2)
  // Height of the bottom scroll fade: the lower half of the peeking row, so
  // the cut-off row itself, the fold affordance, stays readable.
  readonly property real bottomFadeHeight: Math.min(Math.round(foldPeek / 2), height / 2)
  // How far the top fade is in, 0..1: the list runs on above.
  readonly property real topFadeAmount: resultList.contentHeight > resultList.height && topFadeHeight > 0 ? Math.max(0, Math.min(1, (resultList.contentY - resultList.originY) / topFadeHeight)) : 0
  // How far the bottom fade is in, 0..1: the list runs on below.
  readonly property real bottomFadeAmount: resultList.contentHeight > resultList.height && bottomFadeHeight > 0 ? Math.max(0, Math.min(1, (resultList.originY + resultList.contentHeight - resultList.height - resultList.contentY) / bottomFadeHeight)) : 0
  // Public contract member.
  property color foreground: Commons.Color.menu.text
  // Public contract member.
  property color selectedBackground: Commons.Color.menu.selectedBackground
  // Public contract member.
  property color selectedText: Commons.Color.menu.selectedText
  // Public contract member.
  property string fontFamily: Aranea.Typography.uiFamily
  // Public contract member.
  property real menuFontScale: 1
  // Public contract member.
  property real menuLetterSpacing: 0
  // Public contract member.
  property int cornerRadius: Style.cornerRadius
  // Public contract member.
  property int rowSpacing: Style.spacing.xs
  // Public contract member.
  property int rowReservedBorderLeft: 0
  // Public contract member.
  property int rowReservedBorderRight: 0
  // Public contract member.
  property int dividerHeight: Style.spacing.md
  // Public contract member.
  property var rowHeightForDetail: null
  // Inner horizontal inset of row content (the highlight's bleed).
  property int rowInset: Style.spacing.rowPaddingX
  // Width of the icon column.
  property int iconSlot: Style.space(24)
  // Height of the peeking row at the fold (MenuStyle.rowPeek).
  property int foldPeek: Style.space(22)
  // When the menu's rows last changed under a still pointer (Menu.qml's
  // layoutChangedAt), 0 for never.
  property real layoutChangedAt: 0
  // When the list last scrolled (Date.now()), 0 for never: a scroll moves
  // the rows under a still pointer.
  property real scrolledAt: 0
  // The gate that tells real pointer moves from rows moving under a still
  // pointer; the window shares its own, else the list's.
  property var pointerGate: ownGate
  // The row the pointer really moved onto (hover fill), -1 for none.
  property int hoveredIndex: -1
  // The item id that row held when hovered; the fill shows only while the
  // row still holds it.
  property string hoveredKey: ""

  // Drops the hover fill: the rows moved or changed under the pointer.
  function clearHover(): void {
    results.hoveredIndex = -1
    results.hoveredKey = ""
  }

  onLayoutChangedAtChanged: results.clearHover()
  // Emitted for a settled left click on row INDEX that still holds KEY
  // (its item id) on release.
  signal rowActivated(int index, string key)
  // Emitted for a settled right click on an app row that still holds its
  // item id on release, with the row's APPID.
  signal appContextRequested(string appId)

  // Public contract member.
  readonly property var list: resultList

  ListView {
    id: resultList
    anchors.fill: parent
    model: results.model
    clip: true
    layer.enabled: results.straylight
    layer.effect: MultiEffect {
      maskEnabled: true
      maskSource: fadeMask
      maskSpreadAtMin: 1
    }
    spacing: parent.rowSpacing
    boundsBehavior: Flickable.StopAtBounds
    onContentYChanged: {
      results.scrolledAt = Date.now()
      results.clearHover()
    }
    section.property: "section"
    section.criteria: ViewSection.FullString

    section.delegate: Item {
      required property string section
      width: ListView.view.width
      height: section === "drilldown" ? results.dividerHeight : 0
      visible: section === "drilldown"
      Aranea.WebDivider {
        anchors.left: parent.left
        anchors.leftMargin: results.rowInset
        anchors.right: parent.right
        anchors.rightMargin: results.rowInset
        anchors.verticalCenter: parent.verticalCenter
      }
    }

    delegate: commandDelegate
  }

  Component {
    id: commandDelegate
    BorderSurface {
      id: row
      objectName: "menuRow"
      required property int index
      required property string itemId
      required property string kind
      required property string icon
      required property string iconFont
      required property string appIcon
      required property string appId
      required property string label
      required property var model
      // Optional desktop type role; ordinary menu and dmenu rows have no badge.
      readonly property string resultType: model.resultType || ""
      // Transient outcome is presentation context, never part of search matching.
      readonly property string actionStatus: model.actionStatus || ""
      // Safe owner-produced feedback, independent of labels and executable data.
      readonly property string actionMessage: model.actionMessage || ""
      // Current action outcome takes precedence over the ordinary detail line.
      readonly property string shownDetail: actionStatus === "pending" ? "Pending…" : actionStatus === "failed" ? actionMessage || "Could not complete action" : detail
      required property string detail
      required property int childCount
      readonly property bool hasCursor: results.cursorActive && index === results.selectedIndex
      // Whether the pointer really moved onto this row and it still holds
      // the same item (the hover fill).
      readonly property bool hovered: results.hoveredIndex === index && results.hoveredKey === itemId
      // Whether the row's text is lit (hovered or under the keyboard cursor).
      readonly property bool lit: hovered || hasCursor
      readonly property bool isApp: kind === "app"
      // Reserved menu icon token draws the canonical mark as a white silhouette.
      readonly property bool hasBrandIcon: !isApp && icon === "aranea-brand"
      readonly property bool hasIcon: icon.length > 0 || isApp
      // Typed results always align text after one consistent icon column.
      readonly property bool reserveIcon: !!row.resultType || row.hasIcon
      // When this row was built (Date.now()).
      property real createdAt: 0
      // When the gate last accepted a real pointer move onto this row.
      property real pointerMovedAt: 0
      // The item id under the last press, compared on release.
      property string pressedKey: ""

      // Whether a pointer click may act on this row (ClickSettle).
      function clickSettled(): bool {
        return ClickSettle.clickSettled({
          now: Date.now(),
          createdAt: row.createdAt,
          movedAt: row.pointerMovedAt,
          layoutChangedAt: Math.max(results.layoutChangedAt, results.scrolledAt)
        })
      }

      Component.onCompleted: row.createdAt = Date.now()

      width: resultList.width
      height: results.rowHeightForDetail ? results.rowHeightForDetail(detail) : Style.space(44)
      radius: results.cornerRadius
      // The hover fill only, as the pickers draw it: no border. On glass the
      // Straylight selection lights hover and cursor instead.
      color: hovered && !results.straylight ? results.selectedBackground : "transparent"

      Aranea.StraylightSelection {
        objectName: "straylightSelection"
        anchors.fill: parent
        visible: results.straylight
        hovered: row.hovered
        cursor: row.hasCursor
      }

      Aranea.FocusFrame {
        objectName: "cursorOutline"
        anchors.fill: parent
        focused: row.hasCursor
      }

      Aranea.InkText {
        id: iconText
        visible: row.hasIcon && (!row.isApp || !appIconImage.source || appIconImage.status === Image.Error) && !row.hasBrandIcon
        text: row.icon
        color: row.resultType ? results.foreground : row.lit ? results.selectedText : results.foreground
        font.family: row.iconFont.length > 0 ? row.iconFont : Aranea.Typography.iconFamily
        font.pixelSize: Style.font.iconLarge
        width: results.iconSlot
        horizontalAlignment: Text.AlignHCenter
        anchors.left: parent.left
        anchors.leftMargin: results.rowReservedBorderLeft + results.rowInset
        anchors.verticalCenter: parent.verticalCenter
      }

      Image {
        id: appIconImage
        visible: row.hasBrandIcon || row.isApp && !!source && status !== Image.Error
        width: Style.font.iconLarge
        height: Style.font.iconLarge
        fillMode: Image.PreserveAspectFit
        // Decode at physical pixels so desktop icons remain sharp on HiDPI.
        sourceSize.width: width * Screen.devicePixelRatio
        sourceSize.height: height * Screen.devicePixelRatio
        source: row.hasBrandIcon ? Aranea.RuntimePaths.brandUrl : row.isApp && results.appLibrary && results.appLibrary.iconSource ? results.appLibrary.iconSource(row.appIcon) : ""
        // Brightness preserves alpha while making every painted part monochrome white.
        layer.enabled: row.hasBrandIcon
        layer.effect: MultiEffect {
          brightness: 1
        }
        asynchronous: true
        anchors.left: parent.left
        anchors.leftMargin: results.rowReservedBorderLeft + results.rowInset + (results.iconSlot - width) / 2
        anchors.verticalCenter: parent.verticalCenter
      }

      Column {
        // One label column for every row with an icon, whatever the glyph's width.
        anchors.left: parent.left
        anchors.leftMargin: results.rowReservedBorderLeft + results.rowInset + (row.reserveIcon ? results.iconSlot + Style.space(10) : 0)
        anchors.right: parent.right
        anchors.rightMargin: results.rowReservedBorderRight + results.rowInset + (row.resultType ? typeBadge.width + Style.space(12) : Style.space(14))
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.space(4)
        Text {
          width: parent.width
          textFormat: Text.PlainText
          objectName: "rowLabel"
          text: row.label
          color: row.resultType ? results.foreground : row.lit ? results.selectedText : results.foreground
          font.family: results.fontFamily
          font.pixelSize: results.menuFontScale * Style.font.bodySmall
          font.letterSpacing: results.menuLetterSpacing
          elide: Text.ElideRight
        }
        Text {
          width: parent.width
          textFormat: Text.PlainText
          text: row.shownDetail
          visible: (results.fullRootHeader || results.filterText || row.kind === "dmenu") && row.shownDetail.length > 0
          color: row.actionStatus === "failed" ? Aranea.DesignTokens.urgent : row.resultType ? Util.alpha(results.foreground, Aranea.DesignTokens.secondaryOpacity) : row.lit ? results.selectedText : results.foreground
          opacity: row.resultType ? 1 : row.lit ? 0.7 : 0.52
          font.family: Aranea.Typography.technicalFamily
          font.pixelSize: results.menuFontScale * Style.font.bodySmall
          elide: Text.ElideRight
        }
      }

      Text {
        id: typeBadge
        objectName: "typeBadge"
        visible: !!row.resultType
        anchors.right: parent.right
        anchors.rightMargin: results.rowReservedBorderRight + results.rowInset
        anchors.verticalCenter: parent.verticalCenter
        textFormat: Text.PlainText
        text: ResultPresentation.typeLabel(row.resultType)
        color: Util.alpha(results.foreground, Aranea.DesignTokens.secondaryOpacity)
        font.family: results.fontFamily
        font.pixelSize: results.menuFontScale * Style.font.bodySmall
      }

      Aranea.InkText {
        anchors.right: parent.right
        anchors.rightMargin: results.rowReservedBorderRight + results.rowInset
        anchors.verticalCenter: parent.verticalCenter
        horizontalAlignment: Text.AlignRight
        text: !row.resultType && (row.kind === "menu" || row.kind === "link") ? "›" : ""
        color: row.lit ? results.selectedText : results.foreground
        opacity: 0.36
        font.family: results.fontFamily
        font.pixelSize: results.menuFontScale * Style.font.body
      }

      MouseArea {
        id: rowArea
        objectName: "rowArea"
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        // Hover fills the row and feeds the settle rule; it never moves
        // the keyboard cursor.
        onPositionChanged: function (mouse) {
          if (results.pointerGate && results.pointerGate.moved(rowArea, mouse)) {
            row.pointerMovedAt = Date.now()
            results.hoveredIndex = row.index
            results.hoveredKey = row.itemId
          }
        }
        onExited: if (results.hoveredIndex === row.index)
          results.clearHover()
        onPressed: row.pressedKey = row.itemId
        onClicked: function (mouse) {
          var key = row.pressedKey
          row.pressedKey = ""
          if (!key || key !== row.itemId || !row.clickSettled())
            return
          if (mouse.button === Qt.RightButton) {
            if (row.isApp)
              results.appContextRequested(row.appId)
            return
          }
          results.rowActivated(row.index, key)
        }
      }
    }
  }

  // The list's own gate, used when the window shares none (tests).
  PointerMoveGate {
    id: ownGate
    referenceItem: results
  }

  // On glass: the list's alpha, opaque but where it runs on past an edge.
  Item {
    id: fadeMask
    objectName: "fadeMask"
    anchors.fill: resultList
    visible: false
    layer.enabled: results.straylight
    Rectangle {
      id: topMask
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.top: parent.top
      height: results.topFadeHeight
      gradient: Gradient {
        GradientStop {
          position: 0
          color: Qt.rgba(0, 0, 0, 1 - results.topFadeAmount)
        }
        GradientStop {
          position: 1
          color: "black"
        }
      }
    }
    Rectangle {
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.top: topMask.bottom
      anchors.bottom: bottomMask.top
      color: "black"
    }
    Rectangle {
      id: bottomMask
      objectName: "bottomMask"
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.bottom: parent.bottom
      height: results.bottomFadeHeight
      gradient: Gradient {
        GradientStop {
          position: 0
          color: "black"
        }
        GradientStop {
          position: 1
          color: Qt.rgba(0, 0, 0, 1 - results.bottomFadeAmount)
        }
      }
    }
  }

  Rectangle {
    objectName: "topFade"
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.top: parent.top
    height: results.topFadeHeight
    visible: !results.straylight && opacity > 0
    opacity: results.topFadeAmount
    gradient: Gradient {
      GradientStop {
        position: 0
        color: results.background
      }
      GradientStop {
        position: 1
        color: Util.alpha(results.background, 0)
      }
    }
  }
  Rectangle {
    objectName: "bottomFade"
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.bottom: parent.bottom
    height: results.bottomFadeHeight
    visible: !results.straylight && opacity > 0
    opacity: results.bottomFadeAmount
    gradient: Gradient {
      GradientStop {
        position: 0
        color: Util.alpha(results.background, 0)
      }
      GradientStop {
        position: 1
        color: results.background
      }
    }
  }
}
