defmodule DstarDemoWeb.ShowcasePage do
  @moduledoc """
  `/showcase`: every demo, named for the thing people build with it
  (`DstarDemoWeb.Showcase`), each beside a preview.

  A `:live` preview is the demo's own working part, running here, with the
  requests and frames it really sends listed next to it. This page has no
  logic for those: it renders the demo's `demo/1` component and hands that
  demo's events and stream to the demo's own module, below. A `:still`
  preview is a drawing (`DstarDemoWeb.ShowcaseStills`).

  To run another demo here, give it a `demo/1`, add it to `live/1`, and hand
  over its events. Two demos that both need a stream would have to tell
  theirs apart with `?stream=`, the way the landing page does.
  """
  use DstarDemoWeb, :dstar_page

  import DstarDemoWeb.ShowcaseStills
  import DstarDemoWeb.TourComponents
  import DstarDemoWeb.XrayComponents, only: [wire_log: 1]

  alias DstarDemoWeb.{ActiveSearchPage, Showcase, StreamingDashboardPage}

  @impl Dstar.Page
  def mount(conn, _params) do
    assign(conn,
      page_title: "Dstar showcase: things people build, working",
      meta: %{
        description:
          "Things people build, working in Phoenix with Dstar: search as you type, a long job with progress, a form that validates as you type, a live list, who's online and more. Each shows its wire and its handler.",
        path: ~p"/showcase"
      },
      things: Showcase.all()
    )
  end

  # ── The previews that run here ────────────────────────────────────────
  # Search as you type: the demo's own handler answers.

  @impl Dstar.Page
  def handle_event(conn, "search", signals) do
    ActiveSearchPage.handle_event(conn, "search", signals)
  end

  # A long job with progress: this page's one stream is the demo's.

  @impl Dstar.Page
  def stream_key(conn), do: StreamingDashboardPage.stream_key(conn)

  @impl Dstar.Page
  def handle_connect(conn, params), do: StreamingDashboardPage.handle_connect(conn, params)

  @impl Dstar.Page
  def handle_info(message, conn), do: StreamingDashboardPage.handle_info(message, conn)

  # ── Page ──────────────────────────────────────────────────────────────

  @impl Dstar.Page
  def render(assigns) do
    ~H"""
    <.tour_shell class="sc" current="showcase">
      <main>
        <header class="sc-intro">
          <h1>Things people build.</h1>
          <div>
            <p>
              Each one is a working page, with the requests that cross its wire and the handler
              that answers them beside it. The first two run right here: type in one, start the
              other.
            </p>
            <p>
              <a id="explainer-link" href={~p"/explained/inbox"} class="st-more">
                New to Dstar? Start with one inbox, in LiveView and in Dstar&nbsp;→
              </a>
            </p>
          </div>
        </header>

        <ol id="showcase-map" class="sc-list">
          <li :for={thing <- @things} id={Showcase.dom_id(thing)} class="sc-item">
            <div class="sc-text">
              <h2><a href={thing.path}>{thing.title}.</a></h2>
              <p class="sc-blurb">{thing.blurb}</p>
              <p class="sc-shape">{thing.shape}</p>
              <p>
                <a href={thing.path} class="st-more" aria-label={"Open: #{thing.title}"}>
                  {if(thing.preview == :live,
                    do: "Open it, with the handler that answers",
                    else: "Open it"
                  )} →
                </a>
              </p>
            </div>

            <.live :if={thing.preview == :live} path={thing.path} />

            <a
              :if={thing.preview == :still}
              href={thing.path}
              class="sc-still"
              tabindex="-1"
              aria-hidden="true"
            >
              <.still path={thing.path} />
            </a>
          </li>
        </ol>
      </main>
    </.tour_shell>

    <%!-- After the content, so crawlers and unfurlers read the H1 first. --%>
    <Layouts.flash_group flash={@flash} />
    """
  end

  # A demo running in place: its working part, and the wire it really uses.
  attr :path, :string, required: true

  defp live(%{path: "/search"} = assigns) do
    ~H"""
    <div class="sc-live" data-wire-root>
      <div class="sc-live-thing">
        <ActiveSearchPage.demo />
      </div>
      <.live_wire id="wire-search" events="search" empty="Nothing has crossed yet. Type in the box." />
    </div>
    """
  end

  defp live(%{path: "/streaming"} = assigns) do
    ~H"""
    <div class="sc-live" data-wire-root>
      <div class="sc-live-thing">
        <StreamingDashboardPage.demo />
      </div>
      <.live_wire id="wire-job" stream="" empty="Nothing has crossed yet. Run the job." />
    </div>
    """
  end

  attr :id, :string, required: true
  attr :events, :string, default: ""
  attr :stream, :string, default: nil
  attr :empty, :string, required: true

  defp live_wire(assigns) do
    ~H"""
    <div class="sc-live-wire">
      <p class="sc-live-wire-head"><b>Wire</b> <span>this preview's real traffic</span></p>
      <.wire_log id={@id} events={@events} stream={@stream} empty={@empty} />
    </div>
    """
  end
end
