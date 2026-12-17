defmodule DstarDemoWeb.TourInbox do
  @moduledoc """
  The inbox "X-ray" on the landing page: three panes.

  On the left a small working inbox. In the middle, every request it sends
  and every SSE frame that comes back, captured from the tab's real traffic
  by `assets/js/wire_tap.js`. On the right, the handlers that just ran.

  Those handlers live in `DstarDemoWeb.TourPage`, between `# xray:begin` and
  `# xray:end` markers. This module reads them from that file at compile
  time, so the code on screen is the code that answered.

  The wire, server and meter panes are the ones every showcase demo uses
  (`DstarDemoWeb.XrayComponents`); only the inbox itself is laid out here.
  """
  use Phoenix.Component

  import Dstar.Page.Helpers, only: [event: 1]
  import DstarDemoWeb.XrayComponents, only: [guide: 1, wire_pane: 1, server_pane: 1, meter: 1]

  @source Path.expand("../pages/tour_page.ex", __DIR__)
  @external_resource @source

  # The page the inbox is on, and what tells its two streams apart.
  @path "/"
  @stream "inbox"

  # The handlers, one block per function, each tagged with the kind of request
  # that runs it.
  @blocks DstarDemoWeb.XraySource.read!(@source)

  # One line of guidance at a time, moved on by @guide_on as the visitor (or
  # the server) does each thing.
  @guide [
    "Watch the middle column. This inbox just connected, and a mail is on its way.",
    "That mail was pushed: you clicked nothing. Now press “Mark all read”.",
    "One click, one request, two patches. Now switch “Stay connected” off, then press “Mail me in 3 s”.",
    "Nothing came, because nothing is connected. Press “Mark all read” and the page catches up.",
    "That is the whole model: requests by default, a stream where you ask for one."
  ]

  # Run on every `wire` event (see XrayComponents.guide/1). Each step moves on
  # only from the one it expects:
  #   0 → 1  the server pushed a frame: the welcome mail
  #   1 → 2  a "read" click was answered
  #   2 → 3  "Mail me in 3 s" was pressed with no stream open, and the mail
  #          would have arrived by now. Without a stream the page can't know.
  #   3 → 4  the next "read" click was answered, and the page caught up
  @guide_on Enum.join(
              [
                "evt.detail.kind == 'frame' && evt.detail.pushed && $_step == 0 && ($_step = 1)",
                "evt.detail.kind == 'close' && evt.detail.event.startsWith('read') && ($_step = $_step == 3 ? 4 : $_step == 1 ? 2 : $_step)",
                "evt.detail.kind == 'request' && evt.detail.event == 'later' && !evt.detail.live && setTimeout(() => $_step == 2 && ($_step = 3), 3600)"
              ],
              "; "
            )

  @doc "The guide line, the three panes and the meter."
  attr :messages, :list, required: true
  attr :unread, :integer, required: true

  def xray(assigns) do
    bench = DstarDemoWeb.ExplainedInboxPage.bench_memory()

    assigns =
      Map.merge(assigns, %{
        blocks: @blocks,
        guide: @guide,
        guide_on: @guide_on,
        path: @path,
        stream: @stream,
        stream_kb: bench.ds
      })

    ~H"""
    <div class="xr" data-wire-root data-on:wire__window={@guide_on}>
      <.guide lines={@guide} />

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
                data-leave-event="hangup"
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

        <.wire_pane events="read read_all later hangup" stream={@stream} noun="inbox" nav />

        <.server_pane route={~s|dstar "#{@path}", TourPage|} file="tour_page.ex" blocks={@blocks}>
          Not shown: the template, the four sentences' own handlers, and the few lines that let
          the switch hang up.
        </.server_pane>
      </div>

      <.meter stream_kb={@stream_kb} noun="inbox" />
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
