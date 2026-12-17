defmodule DstarDemoWeb.TourPage do
  @moduledoc """
  `/`, the landing page: Dstar in four sentences, then a working inbox that
  shows its own wire, then the install line.

  Each sentence has one highlighted word, and that word is a real control:
  pressing it makes the sentence true in front of you, with the receipt and
  the code that did it beside it.

  The page holds two streams. Sentence 4's is the plain `connect()` one and
  carries presence, waves and a clock. The inbox's is opened with
  `?stream=inbox` and carries mail. Each stream's process subscribes only to
  its own topics, so `handle_info/2` needs no check for which one it is in.

  The inbox handlers sit between `# xray:begin` and `# xray:end` markers.
  `DstarDemoWeb.TourInbox` shows whatever is between them on the page,
  verbatim, so keep them readable.

  State is in signals and in memory only. The shared wave counter lives in an
  `:atomics` reference in `:persistent_term`, so it resets with the server.
  """
  use DstarDemoWeb, :dstar_page

  import DstarDemoWeb.TourComponents
  import DstarDemoWeb.TourInbox

  alias DstarDemo.Inbox
  alias DstarDemoWeb.Presence

  @topic "tour:live"

  @mail [
    {"Zach", "Signals are out. Have a look?"},
    {"Ada", "Deploy went out, nobody noticed."},
    {"Ben", "Can the badge update by itself?"}
  ]

  # The text a visitor can edit in sentence 2, and where it sits in the excerpt.
  @say "Rendered on the server"
  @edit_mark "EDITHERE"

  # Each excerpt is a list of {language, code}: template lines and Elixir are
  # lexed separately, so both get proper syntax colour.
  @code %{
    click: [
      {"heex", ~S|<button data-on:click={event("click")}>click</button>|},
      {"elixir",
       """
       def handle_event(conn, "click", signals) do
         n = signals["clicks"] + 1

         conn
         |> patch_signals(%{clicks: n})
         |> patch(&receipt/1, n: n)
       end
       """}
    ],
    html: """
    def handle_event(conn, "html", _signals) do
      patch(conn, &answer/1, at: Time.utc_now())
    end

    defp answer(assigns) do
      ~H\"\"\"
      <p id="s2-answer">#{@edit_mark} at {@at} UTC.</p>
      \"\"\"
    end
    """,
    land: [
      {"elixir",
       """
       def handle_event(conn, "land", signals) do
         mail = archive_one(signals)

         conn
         |> patch(&badge/1, unread: length(mail))
         |> patch(&sidebar/1, unread: length(mail))
         |> patch(&rows/1, mail: mail)
         |> patch(&toast/1, text: "Archived")
         |> patch(&bar_note/1, at: Time.utc_now())
       end
       """}
    ],
    live: [
      {"heex", ~S|<button data-on:click={connect()}>Live</button>|},
      {"elixir",
       """
       # or data-init={connect()}, to be live from the start

       def handle_connect(conn, _params) do
         Phoenix.PubSub.subscribe(MyApp.PubSub, "room")
         Presence.track(self(), "room", tab_id(conn), %{})
         patch(conn, &here/1, tabs: Presence.list("room"))
       end

       def handle_info(%{event: "presence_diff"}, conn) do
         patch(conn, &here/1, tabs: Presence.list("room"))
       end
       """}
    ],
    router: [{"elixir", ~S|dstar "/counter", CounterPage|}],
    whole: [
      {"elixir",
       """
       defmodule MyAppWeb.CounterPage do
         use Dstar.Page

         def mount(conn, _params), do: assign(conn, count: 0)

         def render(assigns) do
           ~H\"\"\"
           <div data-signals:count={@count}>
             <output data-text="$count"></output>
             <button data-on:click={event("increment")}>+1</button>
           </div>
           \"\"\"
         end

         def handle_event(conn, "increment", signals) do
           patch_signals(conn, %{count: signals["count"] + 1})
         end
       end
       """}
    ]
  }

  @sentences [
    {1, "A click is a request."},
    {2, "The answer is HTML."},
    {3, "It lands by id, anywhere on the page."},
    {4, "Live is one attribute."}
  ]

  @impl Dstar.Page
  def mount(conn, params) do
    # The inbox is shared with /explained/inbox and every visitor, so it
    # can arrive all read. An inbox with nothing unread doesn't look like
    # one, so reseed it (two unread, two read) in that case.
    if Inbox.unread_count() == 0, do: Inbox.reset()

    assign(conn,
      page_title: "Dstar: simple and reactive Phoenix pages",
      meta: %{
        description:
          "Dstar renders Phoenix pages over Datastar. Four sentences you can press: a click is a request, the answer is HTML, it lands by id, and live is one attribute. Then an inbox that shows its own wire.",
        path: ~p"/",
        image: "/images/og/home.png",
        image_alt: "Dstar: simple and reactive Phoenix pages"
      },
      # "Open a second tab" links here with ?live=1, so the new tab is already
      # live when it arrives and shows up in the first tab at once.
      auto_live: params["live"] == "1",
      messages: Inbox.list(),
      unread: Inbox.unread_count()
    )
  end

  # ── 1. A click is a request ───────────────────────────────────────────

  @impl Dstar.Page
  def handle_event(conn, "click", signals) do
    n = count(signals, "clicks") + 1

    conn
    |> patch_signals(%{clicks: n})
    |> patch(&receipt/1, n: n, path: conn.request_path, at: now())
  end

  # ── 2. The answer is HTML ─────────────────────────────────────────────

  def handle_event(conn, "html", signals) do
    n = count(signals, "asked") + 1
    # Rendered to a string first, so the frame shown next to it is made from
    # the same bytes that were sent.
    html =
      %{say: say(signals), at: now(), __changed__: nil}
      |> answer()
      |> Phoenix.HTML.Safe.to_iodata()
      |> IO.iodata_to_binary()
      # Dev builds add source comments and data-phx-loc; neither is the answer.
      |> String.replace(~r/<!--.*?-->/s, "")
      |> String.replace(~r/\sdata-phx-loc="[^"]*"/, "")
      |> String.replace(~r/\s+/, " ")
      |> String.replace(~r/>\s+|\s+</, fn tag -> String.trim(tag) end)
      |> String.trim()

    conn
    |> patch_signals(%{asked: n})
    |> patch_elements(html, [])
    |> patch(&frame/1, html: html, n: n)
  end

  # ── 3. It lands by id ─────────────────────────────────────────────────

  def handle_event(conn, "land", signals) do
    n = count(signals, "landed") + 1
    left = 3 - rem(n, 4)
    mail = Enum.take(@mail, -left)

    text =
      case Enum.at(@mail, 3 - left - 1) do
        {from, _} when left < 3 -> "Archived the one from #{from}"
        _ -> "Three new messages"
      end

    conn
    |> patch_signals(%{landed: n})
    |> patch(&badge/1, unread: left, n: n)
    |> patch(&sidebar/1, unread: left, archived: 3 - left, n: n)
    |> patch(&rows/1, mail: mail, n: n)
    |> patch(&toast/1, text: text, n: n)
    |> patch(&bar_note/1, at: now(), n: n)
  end

  # ── 4. Live is one attribute ──────────────────────────────────────────

  # A wave is an ordinary request. It answers with nothing: the news goes out
  # on PubSub, and every open stream, this tab's included, patches itself.
  def handle_event(conn, "wave", signals) do
    n = :atomics.add_get(waves(), 1, 1)
    Phoenix.PubSub.broadcast(DstarDemo.PubSub, @topic, {:wave, tab_id(signals), n})
    conn
  end

  # Posted from the element that opened the stream, which makes Datastar drop
  # that element's previous request: the stream. The broadcast ends it on the
  # server too, so the tab's square disappears from every other tab at once
  # instead of at the stream's next liveness check.
  def handle_event(conn, "leave", signals) do
    Phoenix.PubSub.broadcast(DstarDemo.PubSub, @topic, {:leave, tab_id(signals)})
    conn
  end

  # ── The inbox ─────────────────────────────────────────────────────────

  # xray:begin
  def handle_event(conn, "read:" <> id, _signals) do
    case Integer.parse(id) do
      {id, ""} -> Inbox.mark_read(id)
      _ -> :ok
    end

    patch_inbox(conn)
  end

  def handle_event(conn, "read_all", _signals) do
    Inbox.mark_all_read()
    patch_inbox(conn)
  end

  def handle_event(conn, "later", _signals) do
    :timer.apply_after(3_000, Inbox, :deliver, [])
    conn
  end

  # xray:end

  # Not shown in the pane: how the inbox's switch hangs up. Posting from the
  # element that opened the stream makes Datastar drop that request on the
  # client; this tells the stream's own process to stop too, so a later
  # broadcast isn't patched into a closed connection.
  def handle_event(conn, "hangup", signals) do
    Phoenix.PubSub.broadcast(DstarDemo.PubSub, hangup_topic(signals), :hangup)
    conn
  end

  # The inbox stream listens for its own hangup. Subscribed here, before the
  # stream starts and in the process that will hold it, to keep it out of the
  # handle_connect/2 shown on the page.
  @impl Dstar.Page
  def authorize(conn, {:stream, %{"stream" => "inbox"}}) do
    Phoenix.PubSub.subscribe(DstarDemo.PubSub, hangup_topic(read_signals(conn)))
    conn
  end

  def authorize(conn, _action), do: conn

  @impl Dstar.Page
  # xray:begin
  def handle_connect(conn, %{"stream" => "inbox"}) do
    Inbox.subscribe()
    # A welcome mail, two seconds from now.
    :timer.apply_after(2_000, Inbox, :deliver, [])
    patch_inbox(conn)
  end

  # xray:end

  # Sentence 4's stream.
  def handle_connect(conn, _params) do
    key = "stream-" <> Base.url_encode64(:crypto.strong_rand_bytes(9))
    tick = make_ref()
    tab = tab_id(read_signals(conn))
    meta = %{tab: tab, at: System.system_time(:millisecond)}

    Phoenix.PubSub.subscribe(DstarDemo.PubSub, @topic)
    {:ok, _} = Presence.track(self(), @topic, key, meta)
    timer = Process.send_after(self(), {:tick, tick}, 1_000)

    conn
    |> assign(presence_key: key, tick: tick, timer: timer, tab: tab)
    |> patch(&live/1,
      tabs: tabs_here(key, nil),
      waves: :atomics.get(waves(), 1),
      at: now(),
      n: 0
    )
  end

  @impl Dstar.Page
  def handle_info({:tick, tick}, %{assigns: %{tick: tick}} = conn) do
    case check_connection(conn) do
      {:ok, conn} ->
        timer = Process.send_after(self(), {:tick, tick}, 1_000)

        while_open(assign(conn, timer: timer), fn conn ->
          patch(conn, &clock/1, at: now())
        end)

      {:error, conn} ->
        {:halt, conn}
    end
  end

  # A tick from an earlier stream on this keep-alive connection that
  # handle_disconnect/1 did not get to cancel.
  def handle_info({:tick, _stale}, conn), do: conn

  def handle_info({:leave, tab}, conn) do
    if tab != nil and tab == conn.assigns[:tab], do: {:halt, conn}, else: conn
  end

  def handle_info({:wave, tab, n}, conn) do
    while_open(conn, fn conn ->
      conn
      |> patch(&here/1, tabs: tabs_here(conn.assigns.presence_key, tab), n: n)
      |> patch(&waves_count/1, waves: n, n: n)
    end)
  end

  def handle_info(%Phoenix.Socket.Broadcast{event: "presence_diff"}, conn) do
    while_open(conn, fn conn ->
      patch(conn, &here/1, tabs: tabs_here(conn.assigns.presence_key, nil), n: 0)
    end)
  end

  # The inbox's switch, hanging up (see "hangup" above).
  def handle_info(:hangup, conn), do: {:halt, conn}

  # xray:begin
  def handle_info(:inbox_changed, conn) do
    patch_inbox(conn)
  end

  defp patch_inbox(conn) do
    conn
    |> patch(&unread/1, unread: Inbox.unread_count())
    |> patch(&messages/1, messages: Inbox.list())
  end

  # xray:end

  # The tab may have hung up since the last liveness check, and a patch to a
  # closed stream raises. Here that only means the stream is over.
  defp while_open(conn, fun) do
    fun.(conn)
  rescue
    RuntimeError -> {:halt, conn}
  end

  @impl Dstar.Page
  def handle_disconnect(conn) do
    # Whichever of the two streams this was: letting go of a topic it never
    # subscribed to does nothing.
    if key = conn.assigns[:presence_key], do: Presence.untrack(self(), @topic, key)
    # On HTTP/1.1 keep-alive this process goes on to serve other requests. A
    # pending tick would land in whichever page's stream it serves next.
    if timer = conn.assigns[:timer], do: Process.cancel_timer(timer)
    Phoenix.PubSub.unsubscribe(DstarDemo.PubSub, @topic)
    Phoenix.PubSub.unsubscribe(DstarDemo.PubSub, hangup_topic(read_signals(conn)))
    Inbox.unsubscribe()
  end

  defp hangup_topic(signals), do: "tour:inbox:hangup:#{tab_id(signals)}"

  # Every tab with an open stream, oldest first. `me` is this stream's own
  # presence key; `waver` is the tabId that just waved, if any.
  defp tabs_here(me, waver) do
    @topic
    |> Presence.list()
    |> Enum.map(fn {key, %{metas: [meta | _]}} ->
      %{
        key: key,
        at: meta[:at] || 0,
        me: key == me,
        waving: waver != nil and meta[:tab] == waver
      }
    end)
    |> Enum.sort_by(&{&1.at, &1.key})
  end

  # The per-tab id every request carries as a signal (set on <body>).
  defp tab_id(signals) do
    case signals["tabId"] do
      id when is_binary(id) and byte_size(id) in 1..64 -> id
      _ -> nil
    end
  end

  defp waves do
    case :persistent_term.get({__MODULE__, :waves}, nil) do
      nil ->
        ref = :atomics.new(1, signed: false)
        :persistent_term.put({__MODULE__, :waves}, ref)
        ref

      ref ->
        ref
    end
  end

  defp count(signals, key) do
    case signals[key] do
      n when is_integer(n) and n >= 0 -> n
      _ -> 0
    end
  end

  # The visitor's edit to sentence 2. It is only ever rendered through HEEx,
  # which escapes it, and only back to the tab that sent it.
  defp say(signals) do
    case signals["say"] do
      text when is_binary(text) ->
        text |> String.replace(~r/[[:cntrl:]]/u, " ") |> String.trim() |> String.slice(0, 60)

      _ ->
        @say
    end
  end

  defp now, do: Calendar.strftime(DateTime.utc_now(), "%H:%M:%S")

  # ── Page ──────────────────────────────────────────────────────────────

  @impl Dstar.Page
  def render(assigns) do
    [edit_before, edit_after] =
      @code.html
      |> DstarDemoWeb.CodeHighlight.highlight("elixir")
      |> Phoenix.HTML.safe_to_string()
      |> String.split(@edit_mark, parts: 2)

    assigns =
      Map.merge(assigns, %{
        code: @code,
        sentences: @sentences,
        mail: @mail,
        say: @say,
        edit_before: Phoenix.HTML.raw(edit_before),
        edit_after: Phoenix.HTML.raw(edit_after)
      })

    ~H"""
    <.tour_shell
      class="st"
      signals={
        %{
          clicks: 0,
          asked: 0,
          landed: 0,
          say: @say,
          _here: false,
          _at: 1,
          # the inbox
          _live: false,
          _step: 0,
          _wait: false
        }
      }
    >
      <:bar><.bar_note at={nil} n={0} /></:bar>

      <nav class="st-rail" aria-label="The four sentences">
        <a
          :for={{n, text} <- @sentences}
          href={"#s#{n}"}
          aria-label={text}
          data-class:is-here={"$_at == #{n}"}
          data-class:is-done={done_expr(n)}
        >
          <span>{n}</span>
        </a>
      </nav>

      <main>
        <div class="st-intro">
          <h1>Simple and reactive Phoenix pages.</h1>
          <p>
            Dstar renders Phoenix pages over <a href="https://data-star.dev">Datastar</a>. Here it is in four sentences:
            press the orange word in each one.
          </p>
        </div>

        <%!-- ── 1 ──────────────────────────────────────────────────── --%>
        <section id="s1" class="st-scene st-scene-first" data-on-intersect__half="$_at = 1">
          <h2 class="st-sentence">
            A
            <button
              id="s1-word"
              type="button"
              class="st-word"
              data-class:is-fresh="$clicks == 0"
              data-on:click={event("click")}
            >
              click
            </button>
            is a request.
          </h2>
          <div class="st-proof">
            <div class="st-result">
              <.receipt n={0} path={nil} at={nil} />
            </div>
            <.code_box file="hello_page.ex" parts={@code.click} class="st-code" />
          </div>
        </section>

        <%!-- ── 2 ──────────────────────────────────────────────────── --%>
        <section id="s2" class="st-scene" data-on-intersect__half="$_at = 2">
          <h2 class="st-sentence" phx-no-format>
            The answer is
            <button id="s2-word" type="button" class="st-word" data-on:click={event("html")}>HTML</button>.
          </h2>
          <div class="st-proof">
            <div class="st-result">
              <p class="st-label">What you see</p>
              <p id="s2-answer">Press “HTML”, or edit the orange text in the code.</p>
              <p class="st-label mt-6">What came down the wire</p>
              <.frame html={nil} n={0} />
              <p class="mt-4 text-[15px] leading-6 text-base-content/75">
                No JSON to decode and no template in the browser. Datastar finds the element with
                that id and morphs it.
              </p>
            </div>
            <.code_box file="hello_page.ex" class="st-code">
              <:action>
                <button
                  id="s2-reset"
                  type="button"
                  class="tour-codebox-action"
                  style="display: none"
                  data-show={"$say != #{Jason.encode!(@say)}"}
                  data-on:click={"$say = #{Jason.encode!(@say)}; " <> event("html")}
                >
                  <.icon name="hero-arrow-uturn-left-micro" class="size-3.5" /> Reset
                </button>
              </:action>
              <pre class="hl tour-code" phx-no-format><code>{@edit_before}<input
                id="s2-say"
                type="text"
                class="st-edit"
                aria-label="The text the server renders. Edit it."
                maxlength="60"
                spellcheck="false"
                autocomplete="off"
                value={@say}
                data-bind:say
                data-on:input__debounce.300ms={event("html")}
              />{@edit_after}</code></pre>
              <:note>
                Edit the orange text: the server renders whatever it says. Here your edit travels
                as a signal; in your app it is simply your template.
              </:note>
            </.code_box>
          </div>
        </section>

        <%!-- ── 3 ──────────────────────────────────────────────────── --%>
        <section id="s3" class="st-scene" data-on-intersect__half="$_at = 3">
          <h2 class="st-sentence">
            It
            <button id="s3-word" type="button" class="st-word" data-on:click={event("land")}>
              lands
            </button>
            by id, anywhere on the page.
          </h2>
          <div class="st-proof">
            <div class="st-result">
              <div class="st-app" aria-label="A small mail app">
                <div class="st-app-top">
                  <span class="font-semibold">Mail</span>
                  <.badge unread={3} n={0} />
                </div>
                <.sidebar unread={3} archived={0} n={0} />
                <div class="st-app-main">
                  <.rows mail={@mail} n={0} />
                  <.toast text={nil} n={0} />
                </div>
              </div>
              <p class="mt-4 text-[15px] leading-6 text-base-content/75">
                One handler, five patches: the badge, the sidebar, the rows, the toast, and the
                note in the bar at the very top of this page. Nothing owns those places. They
                only have ids.
              </p>
            </div>
            <.code_box file="hello_page.ex" parts={@code.land} class="st-code" />
          </div>
        </section>

        <%!-- ── 4 ──────────────────────────────────────────────────── --%>
        <section id="s4" class="st-scene" data-on-intersect__half="$_at = 4">
          <h2 class="st-sentence" phx-no-format><button
              id="s4-word"
              type="button"
              role="switch"
              aria-checked="false"
              class="st-word st-word-switch"
              data-indicator:_here
              data-attr:aria-checked="$_here ? 'true' : 'false'"
              data-on:click={"$_here ? #{event("leave")} : #{connect()}"}
              data-leave-event="leave"
              data-init={@auto_live && connect()}
            >Live</button> is one attribute.</h2>
          <div class="st-proof">
            <div class="st-result">
              <p class="st-idle" data-show="!$_here">
                Nothing is open yet. Press “Live”: this tab opens one stream, and you see everyone
                else who has.
              </p>
              <div data-show="$_here" style="display: none">
                <.live tabs={[]} waves={0} at="--:--:--" n={0} />
              </div>
            </div>
            <.code_box file="hello_page.ex" parts={@code.live} class="st-code" />
          </div>
        </section>

        <%!-- ── The inbox ──────────────────────────────────────────── --%>
        <section id="inbox" class="st-stage">
          <div class="st-stage-head">
            <h2 class="xr-title">Now all of it at once.</h2>
            <p>
              A small inbox, the requests and patches that cross its wire, and the handlers that
              answer them. All three are real, and the inbox is shared with everyone reading this
              page.
            </p>
          </div>
          <.xray messages={@messages} unread={@unread} />
        </section>

        <%!-- ── The whole thing ────────────────────────────────────── --%>
        <section id="whole" class="st-whole">
          <div class="st-whole-inner">
            <div>
              <h2 class="st-sentence">That is the whole idea.</h2>
              <p class="mt-6 max-w-[46ch] text-lg leading-8">
                A Dstar page is one module and one router line, next to the Phoenix you already
                have.
              </p>
              <p class="st-install"><code>{~s|{:dstar, "~> 1.0.0-rc.2"}|}</code></p>
              <ul class="st-links">
                <li><a href="https://hexdocs.pm/dstar/readme.html#quick-start">Quick start</a></li>
                <li><a href="https://hexdocs.pm/dstar">Documentation</a></li>
                <li><a href={~p"/explained/inbox"}>Dstar next to LiveView</a></li>
                <li><a href={~p"/showcase"}>More examples</a></li>
              </ul>
            </div>
            <div class="st-whole-code">
              <.code_box file="router.ex" parts={@code.router} />
              <.code_box file="counter_page.ex" parts={@code.whole} />
            </div>
          </div>
        </section>
      </main>
    </.tour_shell>

    <Layouts.flash_group flash={@flash} />
    """
  end

  defp done_expr(1), do: "$clicks > 0"
  defp done_expr(2), do: "$asked > 0"
  defp done_expr(3), do: "$landed > 0"
  defp done_expr(4), do: "$_here"

  # ── Patched pieces ────────────────────────────────────────────────────
  # `n` only picks one of two identical animations: a morph keeps the element,
  # so re-adding the same class would not replay it.

  attr :at, :any, required: true
  attr :n, :integer, required: true

  def bar_note(assigns) do
    ~H"""
    <p id="st-bar-note" class={["st-bar-note", @at && "st-land-#{rem(@n, 2)}"]}>
      <span :if={@at}>
        <span class="max-sm:hidden">#st-bar-note, patched from sentence 3 at</span> {@at}
      </span>
    </p>
    """
  end

  attr :n, :integer, required: true
  attr :path, :any, required: true
  attr :at, :any, required: true

  def receipt(assigns) do
    ~H"""
    <div id="s1-receipt">
      <p :if={@n == 0} class="st-idle">Press “click”. Nothing has been sent yet.</p>
      <dl :if={@n > 0} class={["st-receipt", "st-land-#{rem(@n, 2)}"]}>
        <div>
          <dt>Sent</dt>
          <dd><code>POST {@path}</code></dd>
        </div>
        <div>
          <dt>Through</dt>
          <dd>your router and its plugs, then <code>handle_event/3</code></dd>
        </div>
        <div>
          <dt>Answered</dt>
          <dd><code>200</code> at {@at} UTC, with two patches</dd>
        </div>
        <div>
          <dt>So far</dt>
          <dd>
            {@n} {if(@n == 1, do: "request", else: "requests")} from this tab. The page kept
            count, not the server.
          </dd>
        </div>
      </dl>
    </div>
    """
  end

  # No class on purpose: this element's HTML is shown on the page as it was
  # sent. Its landing animation hangs off the frame beside it (see the CSS).
  attr :say, :string, required: true
  attr :at, :string, required: true

  def answer(assigns) do
    ~H"""
    <p id="s2-answer">{@say} at {@at} UTC.</p>
    """
  end

  attr :html, :any, required: true
  attr :n, :integer, required: true

  def frame(assigns) do
    text =
      if html = assigns.html do
        lines = for line <- String.split(html, "\n"), do: "data: elements " <> line
        Enum.join(["event: datastar-patch-elements" | lines], "\n")
      else
        "event: …\ndata: …"
      end

    assigns = assign(assigns, text: text)

    ~H"""
    <pre
      id="s2-frame"
      class={["st-frame", !@html && "st-frame-idle", @html && "st-land-#{rem(@n, 2)}"]}
    ><code>{@text}</code></pre>
    """
  end

  attr :unread, :integer, required: true
  attr :n, :integer, required: true

  def badge(assigns) do
    ~H"""
    <span id="s3-badge" class={["st-target", @n > 0 && "st-land-#{rem(@n, 2)}"]}>
      <span class="st-id">#s3-badge</span> Inbox <b class={@unread == 0 && "is-zero"}>{@unread}</b>
    </span>
    """
  end

  attr :unread, :integer, required: true
  attr :archived, :integer, required: true
  attr :n, :integer, required: true

  def sidebar(assigns) do
    ~H"""
    <ul id="s3-side" class={["st-app-side st-target", @n > 0 && "st-land-#{rem(@n, 2)}"]}>
      <li class="st-id">#s3-side</li>
      <li><span>Unread</span> <b>{@unread}</b></li>
      <li><span>Archived</span> <b>{@archived}</b></li>
    </ul>
    """
  end

  attr :mail, :list, required: true
  attr :n, :integer, required: true

  def rows(assigns) do
    ~H"""
    <ul id="s3-rows" class={["st-app-rows st-target", @n > 0 && "st-land-#{rem(@n, 2)}"]}>
      <li class="st-id">#s3-rows</li>
      <li :for={{from, subject} <- @mail}>
        <b>{from}</b> <span>{subject}</span>
      </li>
      <li :if={@mail == []} class="text-base-content/65">Inbox zero. Press “lands” again.</li>
    </ul>
    """
  end

  attr :text, :any, required: true
  attr :n, :integer, required: true

  def toast(assigns) do
    ~H"""
    <p id="s3-toast" class={["st-app-toast st-target", @text && "st-land-#{rem(@n, 2)}"]}>
      <span class="st-id">#s3-toast</span>
      <span :if={@text}>{@text}</span>
      <span :if={!@text} class="opacity-75">No toast yet</span>
    </p>
    """
  end

  attr :tabs, :list, required: true
  attr :waves, :integer, required: true
  attr :at, :string, required: true
  attr :n, :integer, required: true

  def live(assigns) do
    ~H"""
    <div id="s4-live" class="st-live">
      <p class="st-live-status"><i aria-hidden="true"></i> One stream open to this tab</p>
      <dl class="st-receipt st-receipt-live">
        <div>
          <dt>Here now</dt>
          <dd>
            <.here tabs={@tabs} n={@n} />
            <a id="s4-open" href="?live=1#s4" target="_blank" rel="noopener" class="st-btn">
              <.icon name="hero-arrow-top-right-on-square-micro" class="size-4" /> Open a second tab
            </a>
          </dd>
        </div>
        <div>
          <dt>Waves</dt>
          <dd>
            <.waves_count waves={@waves} n={@n} />
            <button id="s4-wave" type="button" class="st-btn" data-on:click={event("wave")}>
              <.icon name="hero-hand-raised-micro" class="size-4" /> Wave at everyone
            </button>
          </dd>
        </div>
        <div>
          <dt>Server clock</dt>
          <dd>
            <.clock at={@at} />
            <span class="st-aside">UTC, pushed every second</span>
          </dd>
        </div>
      </dl>
      <p class="st-note">
        This is <code>Phoenix.Presence</code>
        and <code>Phoenix.PubSub</code>, the same two a LiveView uses. The stream is one POST that
        stays open, so it came through your router and plugs like every other request.
      </p>
      <p class="st-note">
        <a href={~p"/explained/inbox"} class="st-more">
          Where that differs from LiveView, arrow by arrow →
        </a>
      </p>
    </div>
    """
  end

  # One square per tab with an open stream. Yours is the orange one; the one
  # that just waved pings, in every tab.
  attr :tabs, :list, required: true
  attr :n, :integer, required: true

  def here(assigns) do
    count = length(assigns.tabs)
    shown = Enum.take(assigns.tabs, 24)
    assigns = assign(assigns, count: count, shown: shown, extra: count - length(shown))

    ~H"""
    <div id="s4-here" class="st-here">
      <ol aria-hidden="true">
        <li
          :for={tab <- @shown}
          class={[tab.me && "is-you", tab.waving && "is-waving-#{rem(@n, 2)}"]}
        >
        </li>
      </ol>
      <span :if={@extra > 0} class="st-aside">+{@extra}</span>
      <b class="st-num">{@count}</b>
      <span class="st-aside">{if(@count == 1, do: "tab: yours", else: "tabs, yours in orange")}</span>
    </div>
    """
  end

  attr :at, :string, required: true

  def clock(assigns) do
    ~H"""
    <code id="s4-clock" class="st-num">{@at}</code>
    """
  end

  attr :waves, :integer, required: true
  attr :n, :integer, required: true

  def waves_count(assigns) do
    ~H"""
    <b id="s4-waves" class={["st-num", @n > 0 && "st-land-#{rem(@n, 2)}"]}>{@waves}</b>
    """
  end
end
