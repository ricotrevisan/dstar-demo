// If you want to use Phoenix channels, run `mix help phx.gen.channel`
// to get started and then uncomment the line below.
// import "./user_socket.js"

// You can include dependencies in two ways.
//
// The simplest option is to put them in assets/vendor and
// import them using relative paths:
//
//     import "../vendor/some-package.js"
//
// Alternatively, you can `npm install some-package --prefix assets` and import
// them using a path starting with the package name:
//
//     import "some-package"
//
// If you have dependencies that try to import CSS, esbuild will generate a separate `app.css` file.
// To load it, simply add a second `<link>` to your `root.html.heex` file.

// Include phoenix_html to handle method=PUT/DELETE in forms and buttons.
import "phoenix_html"
// Wraps fetch for the pages that show their own traffic (the X-rays), so it has to load
// before Datastar sends anything. A pass-through on every other page.
import "./wire_tap"
import "../vendor/datastar"
// Establish Phoenix Socket and LiveView configuration.
import {Socket} from "phoenix"
import {LiveSocket} from "phoenix_live_view"
import {hooks as colocatedHooks} from "phoenix-colocated/dstar_demo"
import topbar from "../vendor/topbar"

const setTheme = (theme) => {
  if (theme === "system") {
    localStorage.removeItem("phx:theme")
    document.documentElement.removeAttribute("data-theme")
  } else {
    localStorage.setItem("phx:theme", theme)
    document.documentElement.setAttribute("data-theme", theme)
  }
}

if (!document.documentElement.hasAttribute("data-theme")) {
  setTheme(localStorage.getItem("phx:theme") || "system")
}

window.addEventListener("storage", e => {
  if (e.key === "phx:theme") setTheme(e.newValue || "system")
})
window.addEventListener("phx:set-theme", e => setTheme(e.target.dataset.phxTheme))

const csrfToken = document.querySelector("meta[name='csrf-token']").getAttribute("content")
const liveSocket = new LiveSocket("/live", Socket, {
  longPollFallbackMs: 2500,
  params: {_csrf_token: csrfToken},
  hooks: {...colocatedHooks},
})

const presenceRoom = document.querySelector("[data-presence-leave-url]")
if (presenceRoom) {
  let presenceLeaveSent = false

  const sendPresenceLeave = () => {
    if (presenceLeaveSent) return

    const leaveUrl = presenceRoom.dataset.presenceLeaveUrl
    const tabId = sessionStorage.getItem("dstar_demo_tab")
    const presenceInstance = presenceRoom.dataset.presenceInstance
    if (!leaveUrl || !tabId || !presenceInstance) return

    presenceLeaveSent = true
    const payload = new URLSearchParams({
      tabId,
      presenceInstance: presenceRoom.dataset.presenceInstance,
      csrf: csrfToken,
    })

    if (navigator.sendBeacon && navigator.sendBeacon(leaveUrl, payload)) return

    fetch(leaveUrl, {
      method: "POST",
      body: payload,
      keepalive: true,
      headers: {"content-type": "application/x-www-form-urlencoded;charset=UTF-8"},
    }).catch(() => {})
  }

  window.addEventListener("pagehide", sendPresenceLeave)
  window.addEventListener("pageshow", event => {
    if (event.persisted) presenceLeaveSent = false
  })
}

// A switch that holds a stream open names the page event that ends it
// (data-leave-event). Leaving with the switch on: say so. The browser drops
// the connection, but the server only notices at its next liveness check,
// and a broadcast that reaches the stream before then is patched into a
// closed socket and logged as an error. The event ends the stream cleanly,
// and takes this tab out of what every other tab sees.
window.addEventListener("pagehide", () => {
  const path = location.pathname.replace(/\/+$/, "")
  const tabId = sessionStorage.getItem("dstar_demo_tab")

  for (const el of document.querySelectorAll("[data-leave-event][aria-checked='true']")) {
    const body = new Blob([JSON.stringify({csrf: csrfToken, tabId})], {type: "application/json"})
    navigator.sendBeacon(`${path}/_event/${el.dataset.leaveEvent}`, body)
  }
})

// Show progress bar on live navigation and form submits
topbar.config({barColors: {0: "#29d"}, shadowColor: "rgba(0, 0, 0, .3)"})
window.addEventListener("phx:page-loading-start", _info => topbar.show(300))
window.addEventListener("phx:page-loading-stop", _info => topbar.hide())

// connect if there are any LiveViews on the page
liveSocket.connect()

// expose liveSocket on window for web console debug logs and latency simulation:
// >> liveSocket.enableDebug()
// >> liveSocket.enableLatencySim(1000)  // enabled for duration of browser session
// >> liveSocket.disableLatencySim()
window.liveSocket = liveSocket

// The lines below enable quality of life phoenix_live_reload
// development features:
//
//     1. stream server logs to the browser console
//     2. click on elements to jump to their definitions in your code editor
//
if (process.env.NODE_ENV === "development") {
  window.addEventListener("phx:live_reload:attached", ({detail: reloader}) => {
    // Enable server log streaming to client.
    // Disable with reloader.disableServerLogs()
    reloader.enableServerLogs()

    // Open configured PLUG_EDITOR at file:line of the clicked element's HEEx component
    //
    //   * click with "c" key pressed to open at caller location
    //   * click with "d" key pressed to open at function component definition location
    let keyDown
    window.addEventListener("keydown", e => keyDown = e.key)
    window.addEventListener("keyup", _e => keyDown = null)
    window.addEventListener("click", e => {
      if(keyDown === "c"){
        e.preventDefault()
        e.stopImmediatePropagation()
        reloader.openEditorAtCaller(e.target)
      } else if(keyDown === "d"){
        e.preventDefault()
        e.stopImmediatePropagation()
        reloader.openEditorAtDef(e.target)
      }
    }, true)

    window.liveReloader = reloader
  })
}
