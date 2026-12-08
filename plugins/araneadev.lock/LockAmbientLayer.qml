// Subtle animated Straylight ambient backdrop for the lock screen. Draws
// low-opacity mint and violet orbital filaments behind the auth card,
// pausing cleanly into a static frame when reduced motion is active.

import QtQuick
import qs.Commons
import "../araneadev.shared" as Aranea

Item {
  id: root

  // Whether continuous slow drift animation is enabled; false renders a static frame.
  property bool animated: true
  // Normalized phase angle in radians driving gentle silk drift.
  property real phase: 0

  enabled: false

  NumberAnimation on phase {
    from: 0
    to: Math.PI * 2
    duration: 28000
    loops: Animation.Infinite
    running: root.animated && root.visible && root.width > 0 && root.height > 0
  }

  onPhaseChanged: canvas.requestPaint()
  onWidthChanged: canvas.requestPaint()
  onHeightChanged: canvas.requestPaint()
  onAnimatedChanged: canvas.requestPaint()

  Canvas {
    id: canvas
    anchors.fill: parent
    renderStrategy: Canvas.Cooperative

    onPaint: {
      var ctx = getContext("2d")
      if (!ctx || width <= 0 || height <= 0)
        return
      ctx.clearRect(0, 0, width, height)

      var cx = width * 0.5
      var cy = height * 0.46
      var baseR = Math.min(width, height) * 0.28
      var t = root.animated ? root.phase : 0.4

      // Soft radial mint/violet atmospheric glow behind center.
      var aura = ctx.createRadialGradient(cx, cy, baseR * 0.1, cx, cy, baseR * 1.45)
      aura.addColorStop(0.0, Util.alpha(Aranea.DesignTokens.accent, 0.08))
      aura.addColorStop(0.5, Util.alpha(Aranea.DesignTokens.accentSecondary, 0.05))
      aura.addColorStop(1.0, "transparent")
      ctx.fillStyle = aura
      ctx.fillRect(0, 0, width, height)

      // Outer and inner Straylight orbital arcs.
      ctx.lineWidth = 1
      ctx.strokeStyle = Util.alpha(Aranea.DesignTokens.accent, 0.14)
      ctx.beginPath()
      ctx.arc(cx, cy, baseR, t, t + Math.PI * 1.35)
      ctx.stroke()

      ctx.strokeStyle = Util.alpha(Aranea.DesignTokens.accentSecondary, 0.18)
      ctx.beginPath()
      ctx.arc(cx, cy, baseR * 1.18, -t * 0.7 + 0.6, -t * 0.7 + 0.6 + Math.PI * 1.1)
      ctx.stroke()

      // Fine drifting radial silk threads.
      ctx.lineWidth = 0.8
      ctx.strokeStyle = Util.alpha(Aranea.DesignTokens.accent, 0.06)
      for (let i = 0; i < 6; i++) {
        let angle = (Math.PI * 2 * i) / 6 + Math.sin(t + i) * 0.04
        let x1 = cx + Math.cos(angle) * (baseR * 0.52)
        let y1 = cy + Math.sin(angle) * (baseR * 0.52)
        let x2 = cx + Math.cos(angle) * (baseR * 1.65)
        let y2 = cy + Math.sin(angle) * (baseR * 1.65)
        ctx.beginPath()
        ctx.moveTo(x1, y1)
        ctx.lineTo(x2, y2)
        ctx.stroke()
      }
    }
  }
}
