defmodule DstarDemoWeb.XrayComponents do
  @moduledoc """
  The X-ray: a working thing, its wire, and the handlers that answered.

  `demo_page/1` is the layout every showcase demo uses. It puts the demo in
  the left pane, and beside it every request it sends and every SSE frame
  that comes back (captured from the tab's real traffic by
  `assets/js/wire_tap.js`), and the handlers that ran, read from the page's
  own source by `DstarDemoWeb.XraySource`.

  The panes are also exported one by one (`guide/1`, `wire_pane/1`,
  `wire_log/1`, `server_pane/1`, `meter/1`) for a page that lays out its own
  X-ray: the inbox on the landing page, and the previews on `/showcase`.

  ## How the wire tap finds its way

  `wire_log/1` renders the element the tap draws into. Its attributes say
  which of the page's requests belong to it: `events` names the page events,
  `stream` the stream (`""` for the page's plain `connect()` stream, a name
  for one opened with `?stream=name`). The tap looks for the code pane, the
  meter and the patch targets inside the nearest `[data-wire-root]`.

  As rows are drawn the tap dispatches a `wire` event on `window`, so a
  guide can follow along with a Datastar expression (see `guide/1`).
  """
  use Phoenix.Component

  import DstarDemoWeb.DemoComponents, only: [rich_text: 1]
  import DstarDemoWeb.TourComponents

  alias DstarDemoWeb.{Showcase, XraySource}

  use Phoenix.VerifiedRoutes,
    endpoint: DstarDemoWeb.Endpoint,
    router: DstarDemoWeb.Router,
    statics: DstarDemoWeb.static_paths()

  @doc """
  A showcase demo's whole page.

  `path` picks the demo out of `DstarDemoWeb.Showcase`, which supplies its
  name, its one-paragraph description and the link to the next one.
  """
  attr :path, :string, required: true
  attr :signals, :map, default: %{}, doc: "page-level signals; the demo declares its own"
  attr :route, :string, required: true, doc: "the router line, as shown in the server pane"
  attr :file, :string, required: true, doc: "the page module's file name"
  attr :blocks, :list, required: true, doc: "from XraySource.read!/1"
  attr :events, :string, default: "", doc: "the page events the wire shows, space-separated"
  attr :stream, :string, default: nil, doc: ~s(the stream the wire shows; "" is connect/0's)
  attr :guide, :list, default: [], doc: "one line of guidance per step"
  attr :guide_on, :string, default: nil, doc: "see guide/1"
  attr :points, :list, default: []
  attr :comparison, :map, default: nil, doc: "a Snippets entry with :liveview and :note"
  attr :rest, :global

  slot :browser, required: true, doc: "the working thing"
  slot :not_shown, doc: "what the server pane leaves out"

  def demo_page(assigns) do
    assigns =
      assign(assigns,
        thing: Showcase.fetch!(assigns.path),
        next: Showcase.next(assigns.path),
        # What the visitor presses, then what runs: the template excerpts lead,
        # wherever render/1 happens to sit in the file.
        blocks: Enum.sort_by(assigns.blocks, &(&1.language != "heex"))
      )

    ~H"""
    <.tour_shell class="dm" current="showcase" signals={Map.put(@signals, :_step, 0)} {@rest}>
      <main>
        <header class="dm-head">
          <h1 class="xr-title">{@thing.title}.</h1>
          <p class="dm-lede">{@thing.blurb}</p>
        </header>

        <section id="demo" class="dm-stage">
          <h2 class="sr-only">The demo, its wire and its handlers</h2>
          <div class="xr" data-wire-root data-on:wire__window={@guide_on}>
            <.guide :if={@guide != []} lines={@guide} />
            <div class="xr-panes">
              <section class="xr-pane" aria-labelledby="xr-browser-h">
                <header class="xr-pane-head">
                  <h3 id="xr-browser-h">Browser</h3>
                  <p>the working thing</p>
                </header>
                <div class="dm-browser">{render_slot(@browser)}</div>
              </section>
              <.wire_pane events={@events} stream={@stream} nav />
              <.server_pane route={@route} file={@file} blocks={@blocks}>
                {render_slot(@not_shown)}
              </.server_pane>
            </div>
            <.meter />
          </div>
        </section>

        <section :if={@points != []} id="notice" class="dm-section">
          <h2>What to notice</h2>
          <ul class="dm-points">
            <li :for={point <- @points}>{point}</li>
          </ul>
        </section>

        <section :if={@comparison} id="comparison" class="dm-section">
          <h2>Where LiveView differs</h2>
          <div class="dm-compare">
            <div class="dm-prose">
              <.rich_text text={@comparison.note} />
              <p class="mt-6">
                <a href={~p"/explained/inbox"} class="st-more">
                  One inbox in LiveView and in Dstar, arrow by arrow →
                </a>
              </p>
            </div>
            <.code_box
              file="illustrative LiveView, not compiled or run"
              parts={[{"elixir", @comparison.liveview}]}
            />
          </div>
        </section>

        <nav class="dm-next" aria-label="More of the showcase">
          <a href={~p"/showcase"} class="dm-next-all">
            <span aria-hidden="true">←</span> The whole showcase
          </a>
          <a href={@next.path} class="dm-next-one">
            <span class="dm-next-label">Next</span>
            <span>{@next.title} <span aria-hidden="true">→</span></span>
          </a>
        </nav>
      </main>
    </.tour_shell>
    """
  end

  @doc """
  One line of guidance at a time, with a pip per step taken.

  The line shown is `lines` at the `$_step` signal, which the page declares.
  Whoever renders the guide moves it on, usually from the `wire` event the
  tap dispatches on `window` as it draws each row:

      data-on:wire__window="evt.detail.kind == 'close' && $_step == 0 && ($_step = 1)"

  `evt.detail` is `%{kind, event, stream, pushed, live}`: `kind` is
  `"request"` (sent, not yet drawn), `"frame"` (one SSE frame drawn) or
  `"close"` (the response ended); `event` is the page event's name, `stream`
  whether the request is a stream, `pushed` whether the server spoke first,
  and `live` whether a stream is open.
  """
  attr :lines, :list, required: true

  def guide(assigns) do
    ~H"""
    <p id="xr-guide" class="xr-guide" aria-live="polite">
      <span :if={length(@lines) > 1} class="xr-guide-pips" aria-hidden="true">
        <i :for={n <- 0..(length(@lines) - 2)} data-class:is-on={"$_step > #{n}"}></i>
      </span>
      <span data-text={"#{Jason.encode!(@lines)}[$_step]"}>{hd(@lines)}</span>
    </p>
    """
  end

  @doc "The wire pane: a heading, the log and a line about where it comes from."
  attr :events, :string, default: ""
  attr :stream, :string, default: nil
  attr :nav, :boolean, default: false
  attr :noun, :string, default: "page", doc: "what the traffic belongs to, in the footnote"

  def wire_pane(assigns) do
    ~H"""
    <section class="xr-pane xr-pane-wire" aria-labelledby="xr-wire-h">
      <header class="xr-pane-head">
        <h3 id="xr-wire-h">Wire</h3>
        <p>what crosses it</p>
      </header>
      <.wire_log id="xr-log" events={@events} stream={@stream} nav={@nav} />
      <p class="xr-log-foot">
        Captured from this {@noun}'s real traffic. Rows are spaced out so you can follow them;
        the timings are the true ones. Select a row to read its payload.
      </p>
    </section>
    """
  end

  @doc """
  The log the wire tap draws into, on its own. `nav` also logs the GET that
  loaded the page. `empty` is shown until the first row arrives.
  """
  attr :id, :string, required: true
  attr :events, :string, default: ""
  attr :stream, :string, default: nil
  attr :nav, :boolean, default: false
  attr :empty, :string, default: nil
  attr :class, :string, default: nil

  def wire_log(assigns) do
    ~H"""
    <ol
      id={@id}
      class={["xr-log", @class]}
      data-wire
      data-wire-events={@events}
      data-wire-stream={@stream}
      data-wire-nav={@nav}
      data-wire-empty={@empty}
      aria-label="Requests and responses, oldest first"
    >
    </ol>
    """
  end

  @doc """
  The server pane: the router line, then the page's own handlers. The default
  slot is a line under the code saying what was left out.
  """
  attr :route, :string, required: true
  attr :file, :string, required: true
  attr :blocks, :list, required: true
  slot :inner_block

  def server_pane(assigns) do
    assigns = assign(assigns, lines: XraySource.line_count(assigns.blocks))

    ~H"""
    <section class="xr-pane xr-pane-server" aria-labelledby="xr-server-h">
      <header class="xr-pane-head">
        <h3 id="xr-server-h">Server</h3>
        <p>what runs</p>
      </header>
      <div class="xr-code">
        <p class="xr-code-file">router.ex</p>
        <.code_excerpt code={@route} />
        <p class="xr-code-file mt-4">
          {@file} <span>· {@lines} of its lines, read from the running file</span>
        </p>
        <.code_excerpt
          :for={block <- @blocks}
          code={block.code}
          language={block.language}
          class="xr-fn"
          data-xr-fn={block.key}
        />
        <p :if={@inner_block != []} class="mt-4 text-[13px] leading-5 text-base-content/65">
          {render_slot(@inner_block)}
        </p>
      </div>
    </section>
    """
  end

  @doc """
  The line under the panes: whether anything is in flight, and how much has
  crossed. `stream_kb`, when the benchmark has measured it, is what one open
  stream holds on the server.
  """
  attr :stream_kb, :any, default: nil
  attr :noun, :string, default: "page"

  def meter(assigns) do
    ~H"""
    <p
      id="xr-meter"
      class="xr-meter"
      data-wire-meter
      data-stream-kb={@stream_kb}
      data-noun={@noun}
      aria-live="polite"
    >
      <span class="xr-meter-dot" aria-hidden="true"></span>
      <span data-xr="state">Nothing in flight. The server keeps no process for this tab.</span>
      <span data-xr="traffic" class="text-base-content/65"></span>
    </p>
    """
  end
end
