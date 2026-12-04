// The connections hub symbol, drawn as vectors independent of font glyphs.
import QtQuick
import QtQuick.Shapes

Item {
  id: icon
  // Follow the owning button's semantic foreground.
  property color ink: DesignTokens.foreground
  Shape {
    anchors.centerIn: parent
    width: 24
    height: 24
    scale: Math.min(icon.width, icon.height) / 24
    antialiasing: true
    ShapePath {
      strokeColor: icon.ink
      strokeWidth: 1.8
      capStyle: ShapePath.RoundCap
      joinStyle: ShapePath.RoundJoin
      fillColor: "transparent"
      PathSvg {
        path: "M12 7V12 M5 17V12H19V17 M12 12V17 M10 2H14V7H10Z M3 17H7V22H3Z M10 17H14V22H10Z M17 17H21V22H17Z"
      }
    }
  }
}
