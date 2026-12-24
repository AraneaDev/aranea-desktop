// An app's icon. A theme switch redraws Omarchy's app icons: the one on screen
// stays until its successor has loaded, rather than blanking while it loads,
// and the new one fades in over it like the bar's palette.
import QtQuick
import qs.Commons

Item {
  id: icon

  // The icon to show.
  property url source

  // Fades the new icon in once it has loaded.
  function reveal(): void {
    if (current.status !== Image.Loading && previous.source.toString() !== "")
      fadeIn.restart()
  }

  onSourceChanged: {
    fadeIn.stop()
    // Set while the current image still holds it, so it comes from the cache.
    // One still loading leaves the icon on screen where it is.
    if (current.status === Image.Ready)
      previous.source = current.source
    current.opacity = previous.source.toString() !== "" ? 0 : 1
    current.source = icon.source
    icon.reveal()
  }
  Component.onCompleted: current.source = icon.source

  Image {
    id: previous
    anchors.fill: parent
    sourceSize: current.sourceSize
    fillMode: Image.PreserveAspectFit
    asynchronous: true
    smooth: true
    mipmap: true
  }

  Image {
    id: current
    anchors.fill: parent
    sourceSize: Qt.size(icon.width * 2, icon.height * 2)
    fillMode: Image.PreserveAspectFit
    asynchronous: true
    smooth: true
    mipmap: true
    onStatusChanged: icon.reveal()
  }

  NumberAnimation {
    id: fadeIn
    target: current
    property: "opacity"
    to: 1
    duration: Style.duration(250)
    easing.type: Easing.OutCubic
    onFinished: previous.source = ""
  }
}
