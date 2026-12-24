// The tooltip inside a panel: Omarchy's, on a cut plate and in the interface
// font. Declare it inside the hovered item and bind `visible`.
import QtQuick
import qs.Ui

PanelToolTip {
  id: hint
  fontFamily: Typography.uiFamily
  background: CutPlate {
    cut: Math.min(Straylight.smallCut, height / 4)
    color: hint.panelBackground
    borderColor: hint.panelBorder
  }
}
