defmodule DstarDemoWeb.StreamingDashboardPage do
  @moduledoc """
  `/streaming`: a long job with progress.

  One POST opens a stream, the server pushes eight steps down it, and the
  response ends when the job does.

  `demo/1` is the working part on its own, so `/showcase` can run it as a
  preview; that page hands its stream to `stream_key/1`, `handle_connect/2`
  and `handle_info/2` here.

  The lines between the xray markers are shown on the page, verbatim, by
  `DstarDemoWeb.XrayComponents`, so keep them readable.
  """
  use DstarDemoWeb, :dstar_page

  import DstarDemoWeb.XrayComponents

  @blocks DstarDemoWeb.XraySource.read!(__ENV__.file)

  @stream_steps 8
  @stream_delay if Mix.env() == :test, do: 0, else: 280

  # One line of guidance at a time; @guide_on moves it on as rows cross the
  # wire (see XrayComponents.guide/1). Running the job again goes back a step.
  # A stream also closes when a second press replaces it, so the last step
  # waits for the job to say it is complete.
  @guide [
    "Press “Run the job”, then watch the middle column.",
    "One request went up and it is still open. Every orange arrow since is the server speaking first.",
    "The job finished, so the response ended. Nothing is left running on the server for this tab."
  ]
  @guide_on Enum.join(
              [
                "evt.detail.kind == 'request' && $_step == 2 && ($_step = 1)",
                "evt.detail.kind == 'frame' && evt.detail.pushed && $_step == 0 && ($_step = 1)",
                "evt.detail.kind == 'close' && evt.detail.stream && $streamStatus == 'complete' && ($_step = 2)"
              ],
              "; "
            )

  @impl Dstar.Page
  def mount(conn, _params) do
    assign(conn,
      page_title: "A long job with progress, with Dstar",
      meta: %{
        description:
          "A long-running job that reports its progress, in Phoenix with Dstar: one POST stays open, the server pushes each step as HTML, and the response ends when the job does.",
        path: ~p"/streaming"
      },
      streamStatus: "idle",
      tick: 0,
      throughput: 118,
      latency: 42,
      progress: 0
    )
  end

  # xray:begin
  # POST /streaming — Dstar.Page.Plug opens the SSE stream (deduplicated
  # per tab via stream_key/1) and then owns the receive loop.
  @impl Dstar.Page
  def stream_key(_conn), do: {:dstar_demo, :streaming_dashboard}

  @impl Dstar.Page
  def handle_connect(conn, _params) do
    Process.send_after(self(), {:tick, 1}, @stream_delay)

    conn
    |> patch_signals(%{streamStatus: "live", progress: 0, tick: 0})
    |> patch(&stream_frame/1, [tick: 0, status: "live"], selector: "#stream-frame")
  end

  @impl Dstar.Page
  def handle_info({:tick, tick}, conn) when tick <= @stream_steps do
    case check_connection(conn) do
      {:ok, conn} ->
        throughput = 118 + tick * 9 + rem(tick, 3) * 4
        latency = 42 - min(tick * 2, 18)
        progress = trunc(tick / @stream_steps * 100)

        Process.send_after(self(), {:tick, tick + 1}, @stream_delay)

        conn
        |> patch_signals(%{
          tick: tick,
          throughput: throughput,
          latency: latency,
          progress: progress,
          streamStatus: "live"
        })
        |> patch(&metric/1,
          id: "metric-throughput",
          title: "Throughput",
          value: "#{throughput}/min",
          detail: "ingested events"
        )
        |> patch(&metric/1,
          id: "metric-latency",
          title: "Latency",
          value: "#{latency} ms",
          detail: "edge to patch"
        )
        |> patch(&metric/1,
          id: "metric-progress",
          title: "Progress",
          value: "#{progress}%",
          detail: "stream live"
        )
        |> patch(&activity_row/1, [tick: tick], selector: "#activity-log", mode: :prepend)

      {:error, conn} ->
        {:halt, conn}
    end
  end

  def handle_info({:tick, _done}, conn) do
    conn =
      conn
      |> patch_signals(%{streamStatus: "complete", progress: 100})
      |> patch(&stream_frame/1, [tick: @stream_steps, status: "complete"],
        selector: "#stream-frame"
      )

    {:halt, conn}
  end

  # xray:end

  @impl Dstar.Page
  def render(assigns) do
    assigns =
      Map.merge(assigns, %{
        blocks: @blocks,
        guide: @guide,
        guide_on: @guide_on,
        comparison: DstarDemoWeb.Snippets.fetch!(:streaming_dashboard)
      })

    ~H"""
    <.demo_page
      path={~p"/streaming"}
      route={~s|dstar "/streaming", StreamingDashboardPage|}
      file="streaming_dashboard_page.ex"
      blocks={@blocks}
      stream=""
      guide={@guide}
      guide_on={@guide_on}
      points={[
        "One POST carries many progressive patches and then ends cleanly.",
        "connect/1 posts to the page path and opens the stream.",
        "stream_key/1 deduplicates by demo scope plus tabId.",
        "handle_info/2 receives ticks from the library-owned loop.",
        "Metric tiles and activity rows are patched independently."
      ]}
      comparison={@comparison}
    >
      <:browser>
        <.demo
          status={@streamStatus}
          tick={@tick}
          throughput={@throughput}
          latency={@latency}
          progress={@progress}
        />
      </:browser>
      <:not_shown>
        Not shown: the three components the handlers render, <code>metric/1</code>,
        <code>stream_frame/1</code>
        and <code>activity_row/1</code>.
      </:not_shown>
    </.demo_page>
    """
  end

  @doc """
  The job: its button, progress bar, three numbers and step log. It declares
  its own signals, so it works on any page whose module hands its stream to
  this one's callbacks.
  """
  attr :status, :string, default: "idle"
  attr :tick, :integer, default: 0
  attr :throughput, :integer, default: 118
  attr :latency, :integer, default: 42
  attr :progress, :integer, default: 0

  def demo(assigns) do
    ~H"""
    <section
      id="stream-dashboard"
      class="dm-job"
      data-signals={
        Jason.encode!(%{
          streamStatus: @status,
          tick: @tick,
          throughput: @throughput,
          latency: @latency,
          progress: @progress
        })
      }
      data-on:online__window={connect(opts: "{retryMaxCount: 0}")}
    >
      <div class="dm-job-top">
        <%!-- xray:begin --%>
        <button
          id="start-stream"
          type="button"
          class="dm-go"
          data-on:click={connect(opts: "{retryMaxCount: 0}")}
        >
          Run the job
        </button>
        <%!-- xray:end --%>
        <p class="dm-job-status" data-class:is-live="$streamStatus == 'live'">
          <i aria-hidden="true"></i>
          <span data-text="$streamStatus">{@status}</span>
        </p>
      </div>

      <div
        class="dm-bar"
        role="progressbar"
        aria-label="Job progress"
        aria-valuemin="0"
        aria-valuemax="100"
        aria-valuenow={@progress}
        data-attr:aria-valuenow="$progress"
      >
        <span style={"width: #{@progress}%"} data-style:width="$progress + '%'"></span>
      </div>

      <dl id="metric-grid" class="dm-metrics">
        <.metric
          id="metric-throughput"
          title="Throughput"
          value={"#{@throughput}/min"}
          detail="ingested events"
        />
        <.metric
          id="metric-latency"
          title="Latency"
          value={"#{@latency} ms"}
          detail="edge to patch"
        />
        <.metric
          id="metric-progress"
          title="Progress"
          value={"#{@progress}%"}
          detail={"stream #{@status}"}
        />
      </dl>

      <.stream_frame tick={@tick} status={@status} />
    </section>
    """
  end

  attr :id, :string, required: true
  attr :title, :string, required: true
  attr :value, :string, required: true
  attr :detail, :string, required: true

  def metric(assigns) do
    ~H"""
    <div id={@id} class="dm-metric">
      <dt>{@title} <span>{@detail}</span></dt>
      <dd><b>{@value}</b></dd>
    </div>
    """
  end

  attr :tick, :integer, required: true
  attr :status, :string, required: true

  # handle_connect/2 renders this at tick 0, which empties the log for a new
  # run. The last patch renders it at the final tick, and must not: so a
  # finished job lists every step again, and the morph finds them all in place.
  def stream_frame(assigns) do
    ticks = if assigns.status == "complete", do: assigns.tick..0//-1, else: [assigns.tick]
    assigns = assign(assigns, ticks: ticks, steps: @stream_steps)

    ~H"""
    <div id="stream-frame" class="dm-steps">
      <p class="dm-steps-head">
        <b>Steps</b>
        <span data-text={"$tick + ' of #{@steps} · ' + $streamStatus"}>
          {@tick} of {@steps} · {@status}
        </span>
      </p>
      <div id="activity-log" class="dm-steps-log">
        <p :if={@status == "idle"} id="activity-idle" class="dm-step">
          <span>Nothing is running. Press “Run the job”.</span>
        </p>
        <.activity_row :for={tick <- @ticks} :if={@status != "idle"} tick={tick} />
      </div>
    </div>
    """
  end

  attr :tick, :integer, required: true

  def activity_row(assigns) do
    assigns = assign(assigns, steps: @stream_steps)

    ~H"""
    <p id={"activity-#{@tick}"} class="dm-step">
      <code>t+{@tick}</code>
      <span :if={@tick == 0}>Job accepted. This response stays open.</span>
      <span :if={@tick > 0}>Step {@tick} of {@steps} done</span>
    </p>
    """
  end
end
