// Dropdown header in the Filament style: a glyph (or an image mark, e.g.
// Agents' tool logo, falling back to the glyph until it loads) in a
// fixed-width slot,
// a bold title over an uppercase caption, and a trailing slot on the
// right content edge (audio puts its mute-all switch there).
import QtQuick
import qs.Commons

Item {
  id: header

  // Opt into proportional labels and quieter captions; legacy hosts retain their look.
  property bool refined: false
  // Overridable font for title and caption labels.
  property string labelFontFamily: refined ? Typography.uiFamily : Style.font.family

  // Leading glyph (a Nerd Font icon).
  property string glyph: ""
  // Optional image mark shown in the glyph slot instead of the glyph (an
  // SVG url); empty (the default) or an image that fails to load shows the
  // glyph as before.
  property string markSource: ""
  // Whether the image mark has loaded and replaces the glyph.
  readonly property bool markShown: header.markSource !== "" && markImage.status === Image.Ready
  // The glyph's colour; a host tints it by state (VPN's lit or failed
  // icon). The foreground leaves it as before.
  property color glyphColor: DesignTokens.foreground
  // Title, e.g. "Audio".
  property string title: ""
  // Caption under the title, shown uppercase.
  property string caption: ""
  // Opacity of the caption alone, for a host that fades it between values
  // (Bluetooth's rotating phrases). 1 leaves it as before.
  property real captionOpacity: 1
  // Trailing content, anchored to the right edge.
  default property alias trailing: trailingSlot.data
  // A Straylight surface label above the title row (e.g. "AUDIO // MIXER");
  // empty shows none.
  property string surfaceLabel: ""
  // Height of the title row: glyph, labels and the trailing slot.
  readonly property real bodyHeight: Math.max(header.refined ? Style.space(44) : 0, glyphText.implicitHeight, labels.implicitHeight, trailingSlot.childrenRect.height)
  // Room the surface label takes above the title row.
  readonly property real labelBand: surfaceText.visible ? surfaceText.implicitHeight + Style.space(8) : 0

  implicitHeight: header.labelBand + header.bodyHeight

  StraylightLabel {
    id: surfaceText
    objectName: "surfaceLabel"
    width: header.width
    visible: header.surfaceLabel !== ""
    text: header.surfaceLabel
  }

  // The title row, below the surface label.
  Item {
    y: header.labelBand
    width: header.width
    height: header.bodyHeight

    Rectangle {
      visible: header.refined
      width: glyphText.width
      height: width
      anchors.centerIn: glyphText
      color: Util.alpha(DesignTokens.accent, 0.08)
      radius: Style.space(6)
      border.width: 0
    }

    // Centred on its ink: icon glyphs overhang their advance width.
    InkText {
      id: glyphText
      textFormat: Text.PlainText
      objectName: "headerGlyph"
      width: Style.space(header.refined ? 40 : 28)
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      horizontalAlignment: Text.AlignHCenter
      text: header.glyph
      visible: !header.markShown
      color: header.glyphColor
      font.family: Typography.iconFamily
      font.pixelSize: Style.font.display
    }
    Image {
      id: markImage
      objectName: "headerMark"
      anchors.centerIn: glyphText
      width: Style.font.display
      height: Style.font.display
      source: header.markSource
      sourceSize.width: Style.font.display * 2
      sourceSize.height: Style.font.display * 2
      fillMode: Image.PreserveAspectFit
      visible: header.markShown
    }
    Column {
      id: labels
      anchors.left: glyphText.right
      anchors.leftMargin: Style.space(12)
      anchors.right: trailingSlot.left
      anchors.rightMargin: Style.space(12)
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.space(header.refined ? 4 : 2)
      Text {
        textFormat: Text.PlainText
        width: parent.width
        objectName: "headerTitle"
        text: header.title
        elide: Text.ElideRight
        color: DesignTokens.foreground
        font.family: header.labelFontFamily
        font.pixelSize: Style.font.title
        font.bold: true
      }
      Text {
        textFormat: Text.PlainText
        width: parent.width
        objectName: "headerCaption"
        text: header.refined ? header.caption : header.caption.toUpperCase()
        opacity: header.captionOpacity
        elide: Text.ElideRight
        color: Util.alpha(DesignTokens.foreground, header.refined ? DesignTokens.secondaryOpacity : 0.55)
        font.family: header.refined ? Typography.technicalFamily : header.labelFontFamily
        font.pixelSize: Style.font.bodySmall
        font.bold: !header.refined
        font.letterSpacing: header.refined ? 0.4 : 1.2
      }
    }
    Item {
      id: trailingSlot
      objectName: "headerTrailing"
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      width: childrenRect.width
      height: childrenRect.height
    }
  }
}
