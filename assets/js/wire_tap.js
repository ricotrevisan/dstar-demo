// The wire tap behind every X-ray on the site (DstarDemoWeb.XrayComponents).
// It wraps window.fetch, lets every request through untouched, and reads a
// clone of the responses a log on the page has asked for. So what a log shows
// is the tab's real traffic: the request Datastar sent and the SSE frames
// Dstar answered with, byte for byte.
//
// A log is an element with data-wire. It says which of the page's own
// requests are its:
//
//   data-wire-events="read read_all"   page events, by name ("read" also
//                                      covers "read:42")
//   data-wire-stream=""                the page's plain stream, or
//   data-wire-stream="inbox"           the one opened with ?stream=inbox
//   data-wire-nav                      also log the GET that loaded the page
//
// A page may hold several logs. Each keeps its own count, and looks for its
// code pane, meter and patch targets inside the nearest [data-wire-root].
//
// As rows are drawn the tap dispatches a "wire" event on window, so a page
// can follow along (see XrayComponents.guide/1 for its detail).
//
// On a page without a log, fetch is passed straight through.
//
// It must be imported before the Datastar bundle, so the wrapper is in place
// before the first request leaves.

const nativeFetch = window.fetch
const pagePath = () => location.pathname.replace(/\/+$/, "")
const reducedMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches

// ── Taps ──────────────────────────────────────────────────────────────────
// One per log, made the first time the log claims a request.

const taps = new WeakMap()

function tapOf(log) {
  let tap = taps.get(log)
  if (!tap) {
    tap = {
      log,
      root: log.closest("[data-wire-root]") || document,
      queue: [],
      pumping: false,
      totals: {requests: 0, bytes: 0},
      stream: null,
      // Frames drawn in the last moment, by their exact text. A connected tab
      // gets its own change twice, in the click's response and again on its
      // stream like every other tab, so the second copy is folded into the
      // first row.
      drawn: new Map(),
      traceTimer: null,
    }
    taps.set(log, tap)
  }
  return tap
}

// Which log a request belongs to, and what kind it is: null for the rest.
function claim(url) {
  if (url.origin !== location.origin) return null
  const base = pagePath()
  // At the root, base is "" and the page itself is "/".
  const path = url.pathname.replace(/\/+$/, "")
  const prefix = `${base}/_event/`

  for (const log of document.querySelectorAll("[data-wire]")) {
    if (path === base) {
      const name = log.dataset.wireStream
      if (name !== undefined && (url.searchParams.get("stream") ?? "") === name) {
        return {tap: tapOf(log), isStream: true, eventName: ""}
      }
    } else if (url.pathname.startsWith(prefix)) {
      const eventName = decodeURIComponent(url.pathname.slice(prefix.length))
      const mine = (log.dataset.wireEvents || "").split(" ").includes(eventName.split(":")[0])
      if (mine) return {tap: tapOf(log), isStream: false, eventName}
    }
  }

  return null
}

window.fetch = function (input, init = {}) {
  let url
  try {
    url = new URL(typeof input === "string" ? input : input.url, location.href)
  } catch {
    return nativeFetch.call(this, input, init)
  }

  const kind = claim(url)
  if (!kind) return nativeFetch.call(this, input, init)

  return capture(url, kind, init, nativeFetch.call(this, input, init))
}

function tell(exchange, kind, more = {}) {
  window.dispatchEvent(
    new CustomEvent("wire", {
      detail: {
        kind,
        event: exchange.eventName,
        stream: exchange.isStream,
        pushed: false,
        live: !!exchange.tap.stream,
        ...more,
      },
    }),
  )
}

// ── Staging ───────────────────────────────────────────────────────────────
// A local round trip takes a few milliseconds, which is too fast to read as
// a sequence. Rows are drawn one at a time; the timings they print are real.
// When rows arrive faster than that, as on a busy stream, the gap closes so
// the log keeps up with the page.

function stage(tap, fn) {
  tap.queue.push(fn)
  if (!tap.pumping) pump(tap)
}

function pump(tap) {
  const fn = tap.queue.shift()
  if (!fn) {
    tap.pumping = false
    return
  }
  tap.pumping = true
  fn()
  setTimeout(() => pump(tap), reducedMotion ? 0 : Math.max(30, 190 - 55 * tap.queue.length))
}

// ── Capture ───────────────────────────────────────────────────────────────

function capture(url, {tap, isStream, eventName}, init, promise) {
  const key = isStream ? "connect" : `event:${eventName.split(":")[0]}`
  const exchange = {tap, isStream, eventName, key, t0: performance.now(), frames: 0}

  tap.totals.requests += 1
  tell(exchange, "request")

  stage(tap, () => {
    const method = (init.method || "GET").toUpperCase()
    const path = isStream ? `${url.pathname}${url.search}` : `…/_event/${eventName}`
    const body = typeof init.body === "string" ? init.body : ""
    addRow(tap, {
      dir: "up",
      strong: method,
      text: path,
      meta: body ? bytes(size(body)) : "",
      body: body ? prettySignals(body) : null,
    })
    trace(tap, ["template", exchange.key])
    renderMeter(tap)
  })

  return promise.then(
    (response) => {
      read(response.clone(), exchange)
      return response
    },
    (error) => {
      stage(tap, () => addNote(tap, "the request never arrived"))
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
      exchange.tap.totals.bytes += value.byteLength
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

  const {tap} = exchange
  exchange.frames += 1
  const arrived = performance.now()
  exchange.firstFrameAt ??= arrived
  // A stream's first burst of frames is handle_connect/2 answering. Anything
  // after it is the server speaking first.
  const pushed =
    exchange.isStream &&
    (arrived - exchange.openedAt > 400 || arrived - exchange.firstFrameAt > 150)

  stage(tap, () => {
    const twin = tap.drawn.get(raw)
    if (twin && twin.pushed !== pushed && arrived - twin.arrived < 2000) {
      // Whichever copy landed first, the row reads as the click's own answer.
      tap.drawn.delete(raw)
      const strong = twin.row.querySelector(".xr-msg-label b")
      const line = twin.row.querySelector(".xr-msg-line")
      if (strong) strong.textContent = "patch"
      if (line) line.before(el("span", "xr-msg-also", "and again on the stream, like every other tab"))
      trace(tap, [exchange.isStream ? twin.key : exchange.key, "patch"])
      renderMeter(tap)
      return
    }

    let row
    if (frame.event === "datastar-patch-elements") {
      const target = frame.selector || idOf(frame.elements)
      const how = frame.mode ? ` (${frame.mode})` : ""
      row = addRow(tap, {
        dir: "down",
        strong: pushed ? "pushed" : "patch",
        text: `${target || "elements"}${how}`,
        meta: bytes(size(raw)),
        body: raw,
      })
      // Flash where it landed, unless the patch only added a sibling or a child:
      // the selector then names the neighbour, which did not change.
      if (!frame.mode || frame.mode === "inner") hit(tap, target)
    } else {
      row = addRow(tap, {
        dir: "down",
        strong: pushed ? "pushed" : "signals",
        text: (frame.signals || "").slice(0, 60),
        meta: bytes(size(raw)),
        body: raw,
      })
    }
    tap.drawn.set(raw, {row, pushed, arrived, key: exchange.key})

    trace(tap, pushed ? ["info", "patch"] : [exchange.key, "patch"])
    renderMeter(tap)
    tell(exchange, "frame", {pushed})
  })
}

function openStream(exchange) {
  const {tap} = exchange
  exchange.openedAt = performance.now()
  tap.stream = exchange

  stage(tap, () => {
    exchange.row = addNote(tap, "stream open", "open")
    exchange.clock = setInterval(() => {
      const label = exchange.row.querySelector("[data-clock]")
      if (label) label.textContent = `stream open · ${elapsed(exchange.openedAt)}`
      renderMeter(tap)
    }, 1000)
    renderMeter(tap)
  })
}

function close(exchange, how) {
  const {tap} = exchange
  const ms = Math.max(1, Math.round(performance.now() - exchange.t0))

  stage(tap, () => {
    if (exchange.isStream) {
      clearInterval(exchange.clock)
      if (tap.stream === exchange) tap.stream = null
      if (exchange.row) {
        exchange.row.classList.remove("xr-msg--open")
        const label = exchange.row.querySelector("[data-clock]")
        const text = `stream ${how} after ${elapsed(exchange.openedAt)}`
        if (label) label.textContent = text
        // That note sits where the stream opened, which by now may be far up
        // the log. Say it again where the reader is.
        if (exchange.row !== tap.log.lastElementChild) addNote(tap, text)
      }
    } else {
      const empty = exchange.frames === 0 ? " · no patches" : ""
      addNote(tap, `closed after ${ms} ms${empty}`)
    }

    renderMeter(tap)
    tell(exchange, "close")
  })
}

// ── The log ───────────────────────────────────────────────────────────────

function addRow(tap, {dir, strong, text, meta, body}) {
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

  return append(tap, row)
}

function addNote(tap, text, modifier) {
  const row = document.createElement("li")
  row.className = `xr-msg xr-msg--note${modifier ? ` xr-msg--${modifier}` : ""}`
  const label = el("span", null, text)
  label.dataset.clock = ""
  row.append(label)
  return append(tap, row)
}

function append(tap, row) {
  const {log} = tap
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

// Flash the element a patch landed on: the box drawn around it when the page
// gave it one (data-xr-target), or else the element itself.
function hit(tap, target) {
  if (!target || !target.startsWith("#")) return
  const id = target.slice(1)
  const box =
    tap.root.querySelector(`[data-xr-target="${CSS.escape(id)}"]`) || document.getElementById(id)
  if (!box || (tap.root !== document && !tap.root.contains(box))) return
  box.classList.remove("is-hit")
  void box.offsetWidth
  box.classList.add("is-hit")
}

// Light up the functions that are running, and let go a moment after the
// last one.
function trace(tap, keys) {
  const pane = tap.root.querySelector(".xr-code")
  if (!pane) return
  pane.classList.toggle("is-tracing", keys.length > 0)
  clearTimeout(tap.traceTimer)
  if (keys.length > 0) tap.traceTimer = setTimeout(() => trace(tap, []), 2200)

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

function renderMeter(tap) {
  const meter = tap.root.querySelector("[data-wire-meter]")
  if (!meter) return

  const {stream, totals} = tap
  const kb = meter.dataset.streamKb
  const held = kb ? `, about ${kb} KB in the benchmark.` : "."

  meter.classList.toggle("is-live", !!stream)
  meter.querySelector('[data-xr="state"]').textContent = stream
    ? `One stream open for ${elapsed(stream.openedAt)}. The server holds one process for this tab${held}`
    : "Nothing in flight. The server keeps no process for this tab."

  // Counted from the first request the page itself sends: the GET that loaded
  // it is in the log, but was over before the tap was listening.
  const plural = totals.requests === 1 ? "request" : "requests"
  meter.querySelector('[data-xr="traffic"]').textContent = totals.requests
    ? `${totals.requests} ${plural} from this ${meter.dataset.noun || "page"} so far, ${bytes(totals.bytes)} received.`
    : ""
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
  const [nav] = performance.getEntriesByType("navigation")
  if (!nav) return

  for (const log of document.querySelectorAll("[data-wire][data-wire-nav]")) {
    const tap = tapOf(log)
    stage(tap, () => addRow(tap, {dir: "up", strong: "GET", text: location.pathname, meta: ""}))
    stage(tap, () =>
      addRow(tap, {
        dir: "down",
        strong: "200",
        text: "the page, as HTML",
        meta: bytes(nav.decodedBodySize || 0),
      }),
    )
    stage(tap, () => {
      addNote(tap, `closed after ${Math.max(1, Math.round(nav.responseEnd - nav.requestStart))} ms`)
      renderMeter(tap)
    })
  }
}

if (document.readyState === "loading") {
  document.addEventListener("DOMContentLoaded", logNavigation)
} else {
  logNavigation()
}
