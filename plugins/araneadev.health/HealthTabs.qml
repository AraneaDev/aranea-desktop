// Overview and Issues share the Health dropdown; the host owns the page.
import QtQuick
import QtQuick.Layouts
import qs.Commons
import "../araneadev.shared" as Aranea

RowLayout {
  id: tabs
  // Host-owned current page: "overview" or "issues".
  property string page: "overview"
  // Number of open issues, shown beside Issues.
  property int issueCount: 0
  // Colour of the Issues label while there are any.
  property color issueColor: Aranea.DesignTokens.attention
  // Requests a page change.
  signal pageRequested(string page)
  spacing: Style.space(8)
  Aranea.FilamentPill {
    objectName: "overviewTab"
    Layout.fillWidth: true
    Layout.preferredWidth: 1
    text: "Overview"
    selected: tabs.page === "overview"
    onClicked: tabs.pageRequested("overview")
  }
  Aranea.FilamentPill {
    id: issuesPill
    objectName: "issuesTab"
    Layout.fillWidth: true
    Layout.preferredWidth: 1
    text: "Issues" + (tabs.issueCount > 0 ? " · " + tabs.issueCount : "")
    labelColor: tabs.issueCount > 0 ? tabs.issueColor : Qt.alpha(Aranea.DesignTokens.foreground, issuesPill.selected ? 1 : Aranea.DesignTokens.secondaryOpacity)
    selected: tabs.page === "issues"
    onClicked: tabs.pageRequested("issues")
  }
}
