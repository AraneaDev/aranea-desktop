"""Native Wayland wlr-layer-shell host for local WebGL screensaver scenes."""

import argparse
import os
import re
import signal
import socket
import sys
import time


def parse_args(argv=None):
    """Validate bounded CLI arguments before initializing Qt or Wayland."""
    parser = argparse.ArgumentParser(
        description="Render a local Aranea screensaver scene on a wlr-layer-shell overlay."
    )
    parser.add_argument("--screen", required=True)
    parser.add_argument("--namespace", required=True)
    parser.add_argument("--url", required=True)
    args = parser.parse_args(argv)
    if not re.fullmatch(r"[A-Za-z0-9_.:-]{1,128}", args.screen):
        raise ValueError("Invalid monitor name")
    if not re.fullmatch(r"[A-Za-z0-9_.:-]{1,128}", args.namespace):
        raise ValueError("Invalid layer namespace")
    if not args.url.startswith("http://127.0.0.1:") or len(args.url) > 2048:
        raise ValueError("Layer screensaver only accepts loopback HTTP URLs")
    return args


QML_SOURCE = """\
import QtQuick
import QtQuick.Window
import QtWebEngine
import org.kde.layershell as LayerShell

Window {
  id: overlay
  visible: false
  color: "#000000"
  LayerShell.Window.wantsToBeOnActiveScreen: false
  LayerShell.Window.layer: LayerShell.Window.LayerOverlay
  LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorBottom | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
  LayerShell.Window.exclusionZone: -1
  LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityExclusive
  LayerShell.Window.scope: layerNamespace

  property bool reloadedOnce: false

  WebEngineView {
    id: view
    anchors.fill: parent
    backgroundColor: "#000000"
    url: sceneUrl
    settings.javascriptEnabled: true
    settings.webGLEnabled: true
    settings.accelerated2dCanvasEnabled: true
    settings.localContentCanAccessRemoteUrls: false
    settings.pluginsEnabled: false
    settings.playbackRequiresUserGesture: false
    onWindowCloseRequested: Qt.quit()
    onRenderProcessTerminated: function(status, code) {
      if (!overlay.reloadedOnce && status !== WebEngineView.NormalTerminationStatus) {
        overlay.reloadedOnce = true
        view.reload()
        return
      }
      Qt.exit(1)
    }
  }
}
"""


def main(argv=None):
    args = parse_args(argv)
    os.environ["QT_WAYLAND_SHELL_INTEGRATION"] = "layer-shell"
    os.environ["QT_QPA_PLATFORM"] = "wayland"

    from PySide6.QtCore import QEvent, QObject, QSocketNotifier, QUrl
    from PySide6.QtGui import QGuiApplication
    from PySide6.QtQml import QQmlApplicationEngine
    from PySide6.QtWebEngineQuick import QtWebEngineQuick

    QtWebEngineQuick.initialize()
    app = QGuiApplication([sys.argv[0]])

    target_screen = next(
        (screen for screen in app.screens() if screen.name() == args.screen), None
    )
    if target_screen is None:
        print(f"Screen not found: {args.screen}", file=sys.stderr)
        return 1

    # Wake the Qt event loop immediately on SIGTERM/SIGINT.
    sig_read, sig_write = socket.socketpair(socket.AF_UNIX, socket.SOCK_STREAM)
    sig_read.setblocking(False)
    sig_write.setblocking(False)
    signal.set_wakeup_fd(sig_write.fileno(), warn_on_full_buffer=False)
    signal.signal(signal.SIGTERM, lambda *_: None)
    signal.signal(signal.SIGINT, lambda *_: None)

    notifier = QSocketNotifier(sig_read.fileno(), QSocketNotifier.Type.Read)

    def on_signal():
        try:
            sig_read.recv(64)
        except OSError:
            pass
        app.quit()

    notifier.activated.connect(on_signal)

    # Dismiss on direct key/click even before the web scene finishes loading.
    class DismissFilter(QObject):
        def __init__(self):
            super().__init__()
            self.armed_at = time.monotonic() + 0.15

        def eventFilter(self, _watched, event):
            event_type = event.type()
            if (
                event_type in (QEvent.Type.KeyPress, QEvent.Type.MouseButtonPress)
                and time.monotonic() >= self.armed_at
            ):
                app.quit()
                return True
            return False

    dismiss_filter = DismissFilter()

    engine = QQmlApplicationEngine()
    context = engine.rootContext()
    context.setContextProperty("layerNamespace", args.namespace)
    context.setContextProperty("sceneUrl", QUrl(args.url))
    engine.loadData(QML_SOURCE.encode("utf-8"))
    if not engine.rootObjects():
        return 2

    window = engine.rootObjects()[0]
    window.setScreen(target_screen)
    window.installEventFilter(dismiss_filter)
    window.setVisible(True)

    try:
        return app.exec()
    finally:
        signal.set_wakeup_fd(-1)
        sig_read.close()
        sig_write.close()


if __name__ == "__main__":
    raise SystemExit(main())
