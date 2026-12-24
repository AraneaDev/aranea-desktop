// Shared font roles: watched user preferences, technical values and icon glyphs.
// qmllint disable missing-property
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons

Item {
  id: typography
  // Valid font preferences, with empty families retaining the role defaults.
  property var preferences: ({})
  // Bundled role defaults remain consistent with the Settings previews.
  readonly property string defaultUiFamily: "Inter"
  // Technical text uses the original JetBrains face, independently of icons.
  readonly property string defaultTechnicalFamily: "JetBrains Mono"
  // Interface text follows the user's choice, then the bundled theme default.
  readonly property string uiFamily: preferences.uiFamily || defaultUiFamily
  // Technical values use the user's monospace choice, then the theme default.
  readonly property string technicalFamily: preferences.technicalFamily || defaultTechnicalFamily
  // Tracking of a section caption ("OUTPUT"): mono capitals, a step below the
  // spaced surface label.
  readonly property real captionTracking: 1
  // Icon glyphs always retain the host's dedicated Nerd Font alias.
  readonly property string iconFamily: Style.font.family
  // Reject malformed file contents without disrupting text rendering.
  function readPreferences(contents) {
    try {
      let parsed = JSON.parse(contents)
      preferences = parsed && typeof parsed.uiFamily === "string" && typeof parsed.technicalFamily === "string" ? parsed : ({})
    } catch (error) {
      preferences = ({})
    }
  }
  // Explicit owner readback also covers creation of a previously absent file.
  function refresh() {
    fontFile.reload()
  }
  DesktopFontSync {
    id: desktopFonts
    // Separate preview/test shells must never mutate the real desktop.
    enabled: Quickshell.shellDir === (RuntimePaths.omarchyPath || '/usr/share/omarchy') + '/shell'
    family: typography.uiFamily
    bodyPixels: Style.font.body
  }
  Process {
    running: desktopFonts.enabled
    command: ['gsettings', 'monitor', 'org.gnome.desktop.interface', 'text-scaling-factor']
    stdout: SplitParser {
      onRead: desktopFonts.invalidate()
    }
  }
  FileView {
    id: fontFile
    path: RuntimePaths.fontsConfigPath
    watchChanges: true
    printErrors: false
    onLoaded: typography.readPreferences(text())
    onLoadFailed: typography.preferences = ({})
    onFileChanged: reload()
  }
}
