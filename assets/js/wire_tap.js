// The wire tap behind the inbox X-ray on / (DstarDemoWeb.TourInbox). It
// wraps window.fetch, lets every request through untouched, and reads a clone
// of the responses that belong to the inbox: the events named in #xr-log's
// data-events, and the stream named in its data-stream. So the log on the
// page is the tab's real traffic: the request Datastar sent and the SSE
// frames Dstar answered with, byte for byte.
//
// On a page without #xr-log, fetch is passed straight through.
//
// It must be imported before the Datastar bundle, so the wrapper is in place
// before the first request leaves.

const nativeFetch = window.fetch
const logEl = () => document.getElementById("xr-log")
const basePath = () => location.pathname.replace(/\/+$/, "")

// Which of the page's requests are the inbox's: null for the rest.
function classify(url) {
  if (url.origin !== location.origin) return null
  const log = logEl()
  const base = basePath()

  // At the root, base is "" and the page itself is "/".
  if (url.pathname.replace(/\/+$/, "") === base) {
    return url.searchParams.get("stream") === log.dataset.stream ? {isStream: true} : null
  }

  const prefix = `${base}/_event/`
  if (!url.pathname.startsWith(prefix)) return null
  const eventName = decodeURIComponent(url.pathname.slice(prefix.length))
  const mine = log.dataset.events.split(" ").includes(eventName.split(":")[0])
  return mine ? {isStream: false, eventName} : null
}
const reducedMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches

window.fetch = function (input, init = {}) {
  if (!logEl()) return nativeFetch.call(this, input, init)

  let url
  try {
    url = new URL(typeof input === "string" ? input : input.url, location.href)
  } catch {
    return nativeFetch.call(this, input, init)
  }

  const kind = classify(url)
  if (!kind) return nativeFetch.call(this, input, init)

  return tap(url, kind, init, nativeFetch.call(this, input, init))
}

// ── Staging ───────────────────────────────────────────────────────────────
// A local round trip takes a few milliseconds, which is too fast to read as
// a sequence. Rows are drawn one at a time; the timings they print are real.

const queue = []
let pumping = false
const GAP = reducedMotion ? 0 : 190

function stage(fn) {
  queue.push(fn)
  if (!pumping) pump()
}

function pump() {
  const fn = queue.shift()
  if (!fn) {
    pumping = false
    return
  }
  pumping = true
  fn()
  setTimeout(pump, GAP)
}

// ── Capture ───────────────────────────────────────────────────────────────

const totals = {requests: 0, bytes: 0}
let stream = null

// The guide advances one step at a time, and only from the step it expects.
let guideStep = 0
function advance(from, to) {
  if (guideStep !== from) return
  guideStep = to
  window.dispatchEvent(new CustomEvent("tour-step", {detail: to}))
}

// Frames drawn in the last moment, by their exact text. A connected tab gets
// its own change twice, in the click's response and again on its stream like
// every other tab, so the second copy is folded into the first row.
const drawn = new Map()

function tap(url, {isStream, eventName = null}, init, promise) {
  const key = isStream ? "connect" : `event:${eventName.split(":")[0]}`
  const exchange = {isStream, eventName, key, t0: performance.now(), frames: 0}

  totals.requests += 1
  if (eventName === "later") onLater()

  stage(() => {
    const method = (init.method || "GET").toUpperCase()
    const path = isStream ? `${url.pathname}${url.search}` : `…/_event/${eventName}`
    const body = typeof init.body === "string" ? init.body : ""
    addRow({
      dir: "up",
      strong: method,
      text: path,
      meta: body ? bytes(size(body)) : "",
      body: body ? prettySignals(body) : null,
    })
    trace([exchange.key])
    renderMeter()
  })

  return promise.then(
    (response) => {
      read(response.clone(), exchange)
      return response
    },
    (error) => {
      stage(() => addNote("the request never arrived"))
      throw error
    },
  )
}

async function read(response, exchange) {
  if (!response.body) return
  if (exchange.isStream && response.ok) openStream(exchange)

  const reader = response.body.getReader()
  const decoder = new TextDecoder()
  let buffer = ""
  let how = "closed"

  try {
    for (;;) {
      const {done, value} = await reader.read()
      if (done) break
      totals.bytes += value.byteLength
      buffer += decoder.decode(value, {stream: true})

      let end
      while ((end = buffer.indexOf("\n\n")) >= 0) {
        onFrame(exchange, buffer.slice(0, end))
        buffer = buffer.slice(end + 2)
      }
    }
  } catch {
    how = "hung up"
  }

  close(exchange, how)
}

function onFrame(exchange, raw) {
  const frame = parseFrame(raw)
  if (!frame.event) return

  exchange.frames += 1
  const arrived = performance.now()
  // A stream's first frames are handle_connect/2 answering. Anything later
  // is the server speaking first.
  const pushed = exchange.isStream && arrived - exchange.openedAt > 400

  stage(() => {
    const twin = drawn.get(raw)
    if (twin && twin.pushed !== pushed && arrived - twin.arrived < 2000) {
      // Whichever copy landed first, the row reads as the click's own answer.
      drawn.delete(raw)
      const strong = twin.row.querySelector(".xr-msg-label b")
      const line = twin.row.querySelector(".xr-msg-line")
      if (strong) strong.textContent = "patch"
      if (line) line.before(el("span", "xr-msg-also", "and again on the stream, like every other tab"))
      trace([exchange.isStream ? twin.key : exchange.key, "patch"])
      renderMeter()
      return
    }

    let row
    if (frame.event === "datastar-patch-elements") {
      const target = frame.selector || idOf(frame.elements)
      row = addRow({
        dir: "down",
        strong: pushed ? "pushed" : "patch",
        text: target || "elements",
        meta: bytes(size(raw)),
        body: raw,
      })
      hit(target)
    } else {
      row = addRow({
        dir: "down",
        strong: pushed ? "pushed" : "signals",
        text: (frame.signals || "").slice(0, 60),
        meta: bytes(size(raw)),
        body: raw,
      })
    }
    drawn.set(raw, {row, pushed, arrived, key: exchange.key})

    trace(pushed ? ["info", "patch"] : [exchange.key, "patch"])
    renderMeter()

    if (pushed) advance(0, 1)
  })
}

function openStream(exchange) {
  exchange.openedAt = performance.now()
  stream = exchange

  stage(() => {
    exchange.row = addNote("stream open", "open")
    exchange.clock = setInterval(() => {
      const label = exchange.row.querySelector("[data-clock]")
      if (label) label.textContent = `stream open · ${elapsed(exchange.openedAt)}`
      renderMeter()
    }, 1000)
    renderMeter()
  })
}

function close(exchange, how) {
  const ms = Math.max(1, Math.round(performance.now() - exchange.t0))

  stage(() => {
    if (exchange.isStream) {
      clearInterval(exchange.clock)
      if (stream === exchange) stream = null
      if (exchange.row) {
        exchange.row.classList.remove("xr-msg--open")
        const label = exchange.row.querySelector("[data-clock]")
        if (label) label.textContent = `stream ${how} after ${elapsed(exchange.openedAt)}`
      }
    } else {
      const empty = exchange.frames === 0 ? " · no patches" : ""
      addNote(`closed after ${ms} ms${empty}`)
      if (exchange.key.startsWith("event:read")) {
        advance(3, 4)
        advance(1, 2)
      }
    }

    renderMeter()
  })
}

// "Mail me in 3 s": the handler answers with nothing and the mail is
// delivered later, from elsewhere. Without a stream the page can't know, and
// the guide says so once the mail would have arrived.
function onLater() {
  if (!stream) setTimeout(() => advance(2, 3), 3600)
}

// ── The log ───────────────────────────────────────────────────────────────

function addRow({dir, strong, text, meta, body}) {
  const row = document.createElement("li")
  row.className = `xr-msg xr-msg--${dir}`

  const summary = document.createElement(body ? "summary" : "div")
  summary.className = "xr-msg-head"
  summary.append(el("span", "xr-msg-label", [el("b", null, strong), ` ${text}`]))
  summary.append(el("span", "xr-msg-meta", meta))
  summary.append(el("span", "xr-msg-line"))

  if (body) {
    const details = document.createElement("details")
    details.append(summary, el("pre", "xr-msg-body", body))
    row.append(details)
  } else {
    row.append(summary)
  }

  return append(row)
}

function addNote(text, modifier) {
  const row = document.createElement("li")
  row.className = `xr-msg xr-msg--note${modifier ? ` xr-msg--${modifier}` : ""}`
  const label = el("span", null, text)
  label.dataset.clock = ""
  row.append(label)
  return append(row)
}

function append(row) {
  const log = logEl()
  if (!log) return row
  log.append(row)
  // Keep the newest row in view, but only inside the pane: on a phone the
  // panes are stacked and the page itself must not jump.
  if (log.scrollHeight > log.clientHeight) log.scrollTo({top: log.scrollHeight, behavior: "smooth"})
  return row
}

function el(tag, className, content) {
  const node = document.createElement(tag)
  if (className) node.className = className
  if (Array.isArray(content)) node.append(...content)
  else if (content != null) node.textContent = content
  return node
}

// ── The other two panes ───────────────────────────────────────────────────

// Flash the element a patch landed on.
function hit(target) {
  if (!target || !target.startsWith("#")) return
  const box = document.querySelector(`[data-xr-target="${CSS.escape(target.slice(1))}"]`)
  if (!box) return
  box.classList.remove("is-hit")
  void box.offsetWidth
  box.classList.add("is-hit")
}

// Light up the functions that are running, and let go a moment after the
// last one.
let traceTimer = null
function trace(keys) {
  const pane = document.querySelector(".xr-code")
  if (!pane) return
  pane.classList.toggle("is-tracing", keys.length > 0)
  clearTimeout(traceTimer)
  if (keys.length > 0) traceTimer = setTimeout(() => trace([]), 2200)

  let first = null
  for (const block of pane.querySelectorAll("[data-xr-fn]")) {
    const on = keys.includes(block.dataset.xrFn)
    block.toggleAttribute("data-active", on)
    if (on && !first) first = block
  }

  // Nothing running: back to the top of the file.
  if (keys.length === 0 && pane.scrollHeight > pane.clientHeight) {
    pane.scrollTo({top: 0, behavior: "smooth"})
  }

  if (first && pane.scrollHeight > pane.clientHeight) {
    pane.scrollTo({top: Math.max(0, first.offsetTop - pane.offsetTop - 48), behavior: "smooth"})
  }
}

function renderMeter() {
  const meter = document.getElementById("xr-meter")
  if (!meter) return

  meter.classList.toggle("is-live", !!stream)
  meter.querySelector('[data-xr="state"]').textContent = stream
    ? `One stream open for ${elapsed(stream.openedAt)}. The server holds one process for this tab, about ${meter.dataset.streamKb} KB in the benchmark.`
    : "Nothing in flight. The server keeps no process for this tab."

  const plural = totals.requests === 1 ? "request" : "requests"
  meter.querySelector('[data-xr="traffic"]').textContent =
    `${totals.requests} ${plural} from this inbox so far, ${bytes(totals.bytes)} received.`
}

// ── Helpers ───────────────────────────────────────────────────────────────

function parseFrame(raw) {
  const frame = {}
  for (const line of raw.split("\n")) {
    if (line.startsWith("event: ")) {
      frame.event = line.slice(7)
    } else if (line.startsWith("data: ")) {
      const rest = line.slice(6)
      const space = rest.indexOf(" ")
      const key = rest.slice(0, space)
      const value = rest.slice(space + 1)
      frame[key] = frame[key] ? `${frame[key]}\n${value}` : value
    }
  }
  return frame
}

function idOf(html = "") {
  const match = html.match(/\sid="([^"]+)"/)
  return match ? `#${match[1]}` : null
}

function prettySignals(body) {
  try {
    const signals = JSON.parse(body)
    if (signals.csrf) signals.csrf = "…"
    return JSON.stringify(signals, null, 2)
  } catch {
    return body
  }
}

const size = (text) => new TextEncoder().encode(text).length

function bytes(n) {
  return n < 1000 ? `${n} B` : `${(n / 1000).toFixed(1)} kB`
}

function elapsed(since) {
  const seconds = Math.floor((performance.now() - since) / 1000)
  return `${Math.floor(seconds / 60)}:${String(seconds % 60).padStart(2, "0")}`
}

// ── Boot ──────────────────────────────────────────────────────────────────

// The page itself was a request too. Navigation Timing has its real numbers.
function logNavigation() {
  if (!logEl()) return
  const [nav] = performance.getEntriesByType("navigation")
  if (!nav) return

  stage(() => addRow({dir: "up", strong: "GET", text: location.pathname, meta: ""}))
  stage(() =>
    addRow({
      dir: "down",
      strong: "200",
      text: "the page, as HTML",
      meta: bytes(nav.decodedBodySize || 0),
    }),
  )
  stage(() => {
    addNote(`closed after ${Math.max(1, Math.round(nav.responseEnd - nav.requestStart))} ms`)
    renderMeter()
  })
}

if (document.readyState === "loading") {
  document.addEventListener("DOMContentLoaded", logNavigation)
} else {
  logNavigation()
}

// Leaving with the stream open: say so. The browser drops the connection, but
// the server only notices at its next liveness check, and a broadcast that
// reaches the stream before then is patched into a closed socket and logged
// as an error. The same "hangup" the switch posts ends it cleanly.
window.addEventListener("pagehide", () => {
  if (!logEl()) return
  const csrf = document.querySelector("meta[name='csrf-token']")?.content
  const tabId = sessionStorage.getItem("dstar_demo_tab")
  const body = () => new Blob([JSON.stringify({csrf, tabId})], {type: "application/json"})

  if (stream) navigator.sendBeacon(`${basePath()}/_event/hangup`, body())

  // Sentence 4's stream, the same way, so this tab's square leaves the others.
  if (document.querySelector("#s4-word[aria-checked='true']")) {
    navigator.sendBeacon(`${location.pathname.replace(/\/+$/, "")}/_event/leave`, body())
  }
})
