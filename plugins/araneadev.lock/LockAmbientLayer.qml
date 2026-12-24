// Subtle animated Straylight ambient backdrop for the lock screen: a faint
// orb web behind the auth card with a slow mint and violet signal running
// round its threads, a static frame when reduced motion is active.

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

      // The orb web round the middle: spokes that sway a little, threads
      // sagging between them, faintest at the rim.
      let spokes = 12
      let threads = [0.62, 0.84, 1.08, 1.34, 1.62]
      let angles = []
      for (let i = 0; i < spokes; i++)
        angles.push((Math.PI * 2 * (i + 0.5)) / spokes + Math.sin(t + i * 1.7) * 0.03)
      ctx.lineWidth = 1
      ctx.strokeStyle = Util.alpha(Aranea.DesignTokens.accent, 0.09)
      for (let s = 0; s < spokes; s++) {
        ctx.beginPath()
        ctx.moveTo(cx + Math.cos(angles[s]) * baseR * 0.5, cy + Math.sin(angles[s]) * baseR * 0.5)
        ctx.lineTo(cx + Math.cos(angles[s]) * baseR * 1.75, cy + Math.sin(angles[s]) * baseR * 1.75)
        ctx.stroke()
      }
      for (let r = 0; r < threads.length; r++) {
        let radius = baseR * threads[r]
        for (let k = 0; k < spokes; k++) {
          let from = angles[k]
          let to = angles[(k + 1) % spokes] + (k === spokes - 1 ? Math.PI * 2 : 0)
          let middle = (from + to) / 2
          // A signal runs round each thread, mint and violet by turns.
          let lit = Math.pow(Math.max(0, Math.cos(middle - t * (r % 2 ? -1 : 1) - r * 1.3)), 6)
          let ink = r % 2 ? Qt.lighter(Aranea.DesignTokens.strandEnd, 1.25) : Aranea.DesignTokens.accent
          ctx.strokeStyle = Util.alpha(ink, 0.17 - r * 0.02 + lit * 0.3)
          ctx.beginPath()
          ctx.moveTo(cx + Math.cos(from) * radius, cy + Math.sin(from) * radius)
          ctx.quadraticCurveTo(cx + Math.cos(middle) * radius * 0.86, cy + Math.sin(middle) * radius * 0.86, cx + Math.cos(to) * radius, cy + Math.sin(to) * radius)
          ctx.stroke()
        }
      }
    }
  }
}
