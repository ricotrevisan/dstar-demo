defmodule DstarDemoWeb.TourInbox do
  @moduledoc """
  The inbox "X-ray" on the landing page: three panes.

  On the left a small working inbox. In the middle, every request it sends
  and every SSE frame that comes back, captured from the tab's real traffic
  by `assets/js/wire_tap.js`. On the right, the handlers that just ran.

  Those handlers live in `DstarDemoWeb.TourPage`, between `# xray:begin` and
  `# xray:end` markers. This module reads them from that file at compile
  time, so the code on screen is the code that answered.
  """
  use Phoenix.Component

  import Dstar.Page.Helpers, only: [event: 1]
  import DstarDemoWeb.TourComponents, only: [code_excerpt: 1]

  @source Path.expand("../pages/tour_page.ex", __DIR__)
  @external_resource @source

  # The page the inbox is on, and what tells its two streams apart.
  @path "/"
  @stream "inbox"

  # The handlers, one block per function, each tagged with the kind of request
  # that runs it. The markers are built by concatenation so this code doesn't
  # match itself.
  @blocks @source
          |> File.read!()
          |> String.split("# xray" <> ":begin\n")
          |> tl()
          |> Enum.flat_map(fn part ->
            part
            |> String.split("# xray" <> ":end", parts: 2)
            |> hd()
            # A new block starts at each def, not at each blank line: a
            # function body may have blank lines of its own.
            |> String.split(~r/\n\n(?=  defp? )/, trim: true)
          end)
          |> Enum.reject(&(String.trim(&1) == ""))
          |> Enum.map(fn block ->
            key =
              cond do
                block =~ ~s|"read:"| -> "event:read"
                block =~ ~s|"read_all"| -> "event:read_all"
                block =~ ~s|"later"| -> "event:later"
                block =~ "def handle_connect" -> "connect"
                block =~ "def handle_info" -> "info"
                block =~ "defp patch_inbox" -> "patch"
              end

            {key, String.trim_trailing(block)}
          end)

  # One line of guidance at a time. assets/js/wire_tap.js moves it on as
  # the visitor (or the server) does each thing.
  @guide [
    "Watch the middle column. This inbox just connected, and a mail is on its way.",
    "That mail was pushed: you clicked nothing. Now press “Mark all read”.",
    "One click, one request, two patches. Now switch “Stay connected” off, then press “Mail me in 3 s”.",
    "Nothing came, because nothing is connected. Press “Mark all read” and the page catches up.",
    "That is the whole model: requests by default, a stream where you ask for one."
  ]

  @doc "The guide line, the three panes and the meter."
  attr :messages, :list, required: true
  attr :unread, :integer, required: true

  def xray(assigns) do
    bench = DstarDemoWeb.ExplainedInboxPage.bench_memory()

    assigns =
      Map.merge(assigns, %{
        blocks: @blocks,
        guide: @guide,
        path: @path,
        stream: @stream,
        lines:
          @blocks |> Enum.map(fn {_, code} -> length(String.split(code, "\n")) end) |> Enum.sum(),
        stream_kb: bench.ds
      })

    ~H"""
    <div class="xr" data-on:tour-step__window="$_step = Math.max($_step, evt.detail)">
      <p id="xr-guide" class="xr-guide" aria-live="polite">
        <span class="xr-guide-pips" aria-hidden="true">
          <i :for={n <- 0..3} data-class:is-on={"$_step > #{n}"}></i>
        </span>
        <span data-text={"#{Jason.encode!(@guide)}[$_step]"}>{hd(@guide)}</span>
      </p>

      <div class="xr-panes">
        <%!-- ── Browser ─────────────────────────────────────────────── --%>
        <section class="xr-pane" aria-labelledby="xr-browser-h">
          <header class="xr-pane-head">
            <h3 id="xr-browser-h">Browser</h3>
            <div class="ml-auto flex items-center gap-2.5 self-center">
              <span id="xr-live-label" class="text-[13px] font-semibold">
                Stay connected
                <span class="font-normal text-base-content/70" data-text="$_live ? 'on' : 'off'">
                  off
                </span>
              </span>
              <button
                id="xr-live"
                type="button"
                role="switch"
                aria-checked="false"
                aria-labelledby="xr-live-label"
                class="xr-switch"
                data-indicator:_live
                data-attr:aria-checked="$_live ? 'true' : 'false'"
                data-class:is-beckon="$_step == 2 && $_live"
                data-on:click={"$_live ? #{event("hangup")} : #{open_stream()}"}
                data-on-intersect__once={open_stream()}
              >
                <span></span>
              </button>
            </div>
          </header>

          <div class="p-4 sm:p-5">
            <div class="flex flex-wrap items-center justify-between gap-x-3 gap-y-2">
              <div class="xr-target" data-xr-target="xr-badge">
                <span class="xr-tag">#xr-badge</span>
                <.unread unread={@unread} />
              </div>
              <div class="flex flex-wrap gap-2">
                <button
                  id="xr-read-all"
                  type="button"
                  class="xr-btn"
                  data-class:is-beckon="$_step == 1 || $_step == 3"
                  data-on:click={event("read_all")}
                >
                  Mark all read
                </button>
                <button
                  id="xr-later"
                  type="button"
                  class="xr-btn xr-btn-wait"
                  data-class:is-waiting="$_wait"
                  data-class:is-beckon="$_step == 2 && !$_live && !$_wait"
                  data-attr:disabled="$_wait"
                  data-on:click={"$_wait = true; setTimeout(() => $_wait = false, 3000); " <> event("later")}
                >
                  Mail me in 3 s
                </button>
              </div>
            </div>

            <div class="xr-target mt-4" data-xr-target="xr-list">
              <span class="xr-tag">#xr-list</span>
              <.messages messages={@messages} />
            </div>

            <p class="mt-4 text-[13px] leading-5 text-base-content/70" data-show="!$_live">
              Not connected. New mail shows up on your next click.
            </p>
            <p
              class="mt-4 text-[13px] leading-5 text-base-content/70"
              data-show="$_live"
              style="display: none"
            >
              Connected. The server patches this page the moment something changes.
            </p>
          </div>
        </section>

        <%!-- ── Wire ────────────────────────────────────────────────── --%>
        <section class="xr-pane xr-pane-wire" aria-labelledby="xr-wire-h">
          <header class="xr-pane-head">
            <h3 id="xr-wire-h">Wire</h3>
            <p>what crosses it</p>
          </header>
          <ol
            id="xr-log"
            class="xr-log"
            data-stream={@stream}
            data-events="read read_all later hangup"
            aria-label="Requests and responses, oldest first"
          >
          </ol>
          <p class="xr-log-foot">
            Captured from this inbox's real traffic. Rows are spaced out so you can follow them;
            the timings are the true ones. Select a row to read its payload.
          </p>
        </section>

        <%!-- ── Server ──────────────────────────────────────────────── --%>
        <section class="xr-pane xr-pane-server" aria-labelledby="xr-server-h">
          <header class="xr-pane-head">
            <h3 id="xr-server-h">Server</h3>
            <p>what runs</p>
          </header>
          <div class="xr-code">
            <p class="xr-code-file">router.ex</p>
            <.code_excerpt code={~s|dstar "#{@path}", TourPage|} />
            <p class="xr-code-file mt-4">
              tour_page.ex <span>· {@lines} of its lines, read from the running file</span>
            </p>
            <.code_excerpt
              :for={{key, code} <- @blocks}
              code={code}
              class="xr-fn"
              data-xr-fn={key}
            />
            <p class="mt-4 text-[13px] leading-5 text-base-content/65">
              Not shown: the template, the four sentences' own handlers, and the few lines that let
              the switch hang up.
            </p>
          </div>
        </section>
      </div>

      <p id="xr-meter" class="xr-meter" data-stream-kb={@stream_kb} aria-live="polite">
        <span class="xr-meter-dot" aria-hidden="true"></span>
        <span data-xr="state">Nothing in flight. The server keeps no process for this tab.</span>
        <span data-xr="traffic" class="text-base-content/65"></span>
      </p>
    </div>
    """
  end

  attr :unread, :integer, required: true

  def unread(assigns) do
    ~H"""
    <p id="xr-badge" class="flex items-center gap-2.5 text-xl font-semibold">
      Inbox
      <span class={[
        "min-w-7 px-2 py-0.5 text-center text-sm tabular-nums",
        @unread > 0 && "bg-primary text-primary-content",
        @unread == 0 && "bg-base-300 text-base-content/75"
      ]}>
        {@unread}
      </span>
    </p>
    """
  end

  attr :messages, :list, required: true

  def messages(assigns) do
    ~H"""
    <ul id="xr-list" class="divide-y divide-base-300 border border-base-300">
      <li
        :for={m <- @messages}
        id={"xr-message-#{m.id}"}
        class="flex min-h-14 items-center justify-between gap-3 px-3 py-2"
      >
        <div class="flex min-w-0 items-center gap-2.5">
          <span
            class={["size-2 shrink-0 rounded-full", !m.read && "bg-primary", m.read && "bg-base-300"]}
            aria-hidden="true"
          ></span>
          <div class="min-w-0">
            <p class={[
              "line-clamp-2 text-[15px] leading-5",
              !m.read && "font-semibold",
              m.read && "text-base-content/70"
            ]}>
              {m.subject}
            </p>
            <p class="text-[13px] leading-5 text-base-content/65">{m.from}</p>
          </div>
        </div>
        <button
          :if={!m.read}
          id={"xr-read-#{m.id}"}
          type="button"
          class="xr-btn shrink-0"
          data-on:click={event("read:#{m.id}")}
        >
          Mark read
        </button>
        <span :if={m.read} class="shrink-0 pr-1 text-[13px] text-base-content/60">read</span>
      </li>
    </ul>
    """
  end

  # The inbox's stream. connect/0 would open the page's other stream, the one
  # behind sentence 4, so this one says which it is.
  defp open_stream do
    ~S|@post(location.pathname.replace(/^\/+/, '/') + "?stream=| <>
      @stream <> ~S|", {retryMaxCount: Infinity})|
  end
end
