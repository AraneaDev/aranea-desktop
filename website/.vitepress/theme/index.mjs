// The site's theme: VitePress's default theme, dressed as the desktop.
//
// The look lives in style.css, set through VitePress's own CSS variables. This
// module adds two behaviours: a press on a screenshot opens it over the page as
// wide as the window, with a link to the full-size file, and a second press
// shows it at its own size; and the browser's chrome colour (theme-color)
// follows the appearance switch.
import DefaultTheme from "vitepress/theme-without-fonts"
import { THEME_COLOR } from "../meta.mjs"
import "./style.css"

const VIEWER_ID = "aranea-viewer"
const viewer = () => document.getElementById(VIEWER_ID)

/** Close the open viewer, if any, and give the focus back. */
function closeViewer() {
  const open = viewer()
  if (open) {
    open.remove()
    document.documentElement.classList.remove("aranea-viewing")
    open.opener.focus()
  }
}

/** Open a screenshot of the page over it. */
function openViewer(opener) {
  closeViewer()
  const dialog = document.createElement("div")
  dialog.id = VIEWER_ID
  dialog.setAttribute("role", "dialog")
  dialog.setAttribute("aria-modal", "true")
  dialog.setAttribute("aria-label", opener.alt || "Screenshot")
  dialog.opener = opener
  // Focusable itself, so a press on the picture keeps the focus in the viewer
  // and Tab still cycles through its buttons.
  dialog.tabIndex = -1

  const bar = document.createElement("div")
  bar.className = "aranea-viewer-bar"
  if (opener.dataset.full) {
    const full = document.createElement("a")
    full.href = opener.dataset.full
    full.target = "_blank"
    full.rel = "noreferrer"
    full.textContent = "Full size on GitHub"
    bar.append(full)
  }
  const close = document.createElement("button")
  close.type = "button"
  close.textContent = "x: close"
  close.addEventListener("click", closeViewer)
  bar.append(close)

  const image = document.createElement("img")
  image.src = opener.currentSrc || opener.src
  image.alt = opener.alt
  const fitted = () =>
    Math.min(
      image.naturalWidth,
      dialog.clientWidth - 32,
      ((dialog.clientHeight - 80) * image.naturalWidth) / image.naturalHeight
    )
  const show = (zoomed) => {
    image.style.width = `${zoomed ? image.naturalWidth : fitted()}px`
    image.classList.toggle("zoomed", zoomed)
  }
  image.addEventListener("load", () => show(false))
  image.tabIndex = 0
  image.setAttribute("role", "button")
  image.setAttribute("aria-pressed", "false")
  image.addEventListener("keydown", (event) => {
    if (event.key === "Enter" || event.key === " ") {
      event.preventDefault()
      image.click()
    }
  })
  image.addEventListener("click", (event) => {
    const rect = image.getBoundingClientRect()
    const x = event.detail ? (event.clientX - rect.left) / rect.width : 0.5
    const y = event.detail ? (event.clientY - rect.top) / rect.height : 0.5
    const full = !image.classList.contains("zoomed")
    show(full)
    image.setAttribute("aria-pressed", String(full))
    dialog.scrollTo(
      full ? image.offsetLeft + x * image.width - dialog.clientWidth / 2 : 0,
      full ? image.offsetTop + y * image.height - dialog.clientHeight / 2 : 0
    )
  })

  dialog.append(bar, image)
  dialog.addEventListener("click", (event) => {
    if (event.target === dialog) {
      closeViewer()
    }
  })
  // The page behind stays out of reach of Tab while the viewer is open.
  dialog.addEventListener("keydown", (event) => {
    if (event.key === "Tab") {
      const stops = [...bar.children, image]
      const next = stops.indexOf(document.activeElement) + (event.shiftKey ? -1 : 1)
      event.preventDefault()
      stops.at(next % stops.length).focus()
    }
  })
  document.body.append(dialog)
  document.documentElement.classList.add("aranea-viewing")
  close.focus()
}

/** The screenshot an event is about, unless it is a link's own picture. */
function screenshotOf(target) {
  const image = target instanceof Element ? target.closest(".vp-doc img") : null
  return image && !image.closest("a") ? image : null
}

/** One listener for the whole page, so screenshots on pages loaded later work too. */
function listen() {
  document.addEventListener("click", (event) => {
    const image = screenshotOf(event.target)
    if (image) {
      openViewer(image)
    }
  })
  document.addEventListener("keydown", (event) => {
    if (viewer()) {
      if (event.key === "Escape" || event.key === "x") {
        closeViewer()
      }
    } else if (event.key === "Enter" && screenshotOf(event.target)) {
      // Or the same press would also activate the viewer's close button.
      event.preventDefault()
      openViewer(event.target)
    }
  })
}

/** Let the keyboard reach every screenshot on the page. */
function focusable() {
  for (const image of document.querySelectorAll(".vp-doc img")) {
    if (screenshotOf(image)) {
      image.tabIndex = 0
    }
  }
}

/** Keep theme-color on the page's background as the appearance switches. */
function followAppearance() {
  const root = document.documentElement
  const sync = () =>
    document
      .querySelector('meta[name="theme-color"]')
      ?.setAttribute(
        "content",
        root.classList.contains("dark") ? THEME_COLOR.dark : THEME_COLOR.light
      )
  new MutationObserver(sync).observe(root, { attributes: true, attributeFilter: ["class"] })
  sync()
}

export default {
  extends: DefaultTheme,
  enhanceApp({ router }) {
    if (typeof document === "undefined") {
      return
    }
    listen()
    followAppearance()
    const previous = router.onAfterRouteChange
    router.onAfterRouteChange = async (to) => {
      await previous?.(to)
      closeViewer()
      setTimeout(focusable, 100)
    }
    setTimeout(focusable, 100)
  }
}
