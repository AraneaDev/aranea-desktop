// Renders the site's social card, public/og-image.png. Dev-only: the PNG is
// committed. Run `npm run og-image` again when the desktop capture, the spider
// mark or the tagline changes.
import fs from "node:fs"
import path from "node:path"
import { fileURLToPath } from "node:url"
import sharp from "sharp"

import { OG_IMAGE } from "./.vitepress/meta.mjs"

const here = path.dirname(fileURLToPath(import.meta.url))
const repositoryRoot = path.resolve(here, "..")
const output = path.join(here, "public", OG_IMAGE.path)
const { width, height } = OG_IMAGE
const shot = { left: 520, top: 135, width: 640, height: 360 }

const mark = await sharp(path.join(repositoryRoot, "branding/marks/aranea-primary.svg"), {
  density: 200
})
  .resize(110, 110)
  .png()
  .toBuffer()
const desktop = await sharp(path.join(repositoryRoot, "screenshots/desktop.webp"))
  .resize(shot.width, shot.height, { fit: "cover" })
  .png()
  .toBuffer()

const ground = `<svg xmlns="http://www.w3.org/2000/svg" width="${width}" height="${height}">
  <defs>
    <radialGradient id="mint" cx="0.75" cy="0.5" r="0.5">
      <stop offset="0" stop-color="#3bff9e" stop-opacity="0.12"/>
      <stop offset="1" stop-color="#3bff9e" stop-opacity="0"/>
    </radialGradient>
    <radialGradient id="violet" cx="0.1" cy="1" r="0.5">
      <stop offset="0" stop-color="#7a5cff" stop-opacity="0.2"/>
      <stop offset="1" stop-color="#7a5cff" stop-opacity="0"/>
    </radialGradient>
    <pattern id="grid" width="40" height="40" patternUnits="userSpaceOnUse">
      <path d="M40 0H0V40" fill="none" stroke="#33424b" stroke-opacity="0.35"/>
    </pattern>
  </defs>
  <rect width="100%" height="100%" fill="#08090b"/>
  <rect width="100%" height="100%" fill="url(#grid)"/>
  <rect width="100%" height="100%" fill="url(#mint)"/>
  <rect width="100%" height="100%" fill="url(#violet)"/>
  <g font-family="DejaVu Sans Mono, monospace" font-weight="700" fill="#edf3f6">
    <text x="60" y="345" font-size="52">Aranea</text>
    <text x="60" y="405" font-size="52">Desktop</text>
  </g>
  <rect x="60" y="435" width="45" height="4" fill="#3bff9e"/>
  <rect x="105" y="435" width="19" height="4" fill="#7a5cff"/>
  <text x="60" y="485" font-family="DejaVu Sans, sans-serif" font-size="25" fill="#a9b3c0">A web of light on obsidian</text>
  <rect x="${shot.left - 1}" y="${shot.top - 1}" width="${shot.width + 2}" height="${shot.height + 2}" fill="#33424b"/>
</svg>`

fs.mkdirSync(path.dirname(output), { recursive: true })
await sharp(Buffer.from(ground))
  .composite([
    { input: mark, left: 56, top: 150 },
    { input: desktop, left: shot.left, top: shot.top }
  ])
  .png()
  .toFile(output)
console.log(`${path.relative(here, output)}: ${width}x${height}`)
