defmodule DstarDemoWeb.ActiveSearchPage do
  @moduledoc """
  `/search`: search as you type.

  `demo/1` is the working part on its own, so `/showcase` can run it as a
  preview; that page hands the "search" event straight to `handle_event/3`
  here.

  The lines between the xray markers are shown on the page, verbatim, by
  `DstarDemoWeb.XrayComponents`, so keep them readable.
  """
  use DstarDemoWeb, :dstar_page

  import DstarDemoWeb.XrayComponents

  @blocks DstarDemoWeb.XraySource.read!(__ENV__.file)

  @segments ~w(all workflow dashboard tool)

  # One line of guidance at a time; @guide_on moves it on as rows cross the
  # wire (see XrayComponents.guide/1).
  @guide [
    "Type in the box, then stop for a moment and watch the middle column.",
    "One request went up and one patch came back. Now press “Workflow”.",
    "The same event and the same handler. The button only changed a signal first."
  ]
  @guide_on "evt.detail.kind == 'close' && ($_step = $_step == 0 ? 1 : $segment != 'all' ? 2 : $_step)"

  @items [
    %{
      name: "Sierra Command Center",
      type: "Workflow",
      owner: "Ops",
      tags: ~w(commands validation)
    },
    %{
      name: "Signal Replay Console",
      type: "Tool",
      owner: "Platform",
      tags: ~w(signals inspector)
    },
    %{name: "Northstar Metrics", type: "Dashboard", owner: "SRE", tags: ~w(streaming metrics)},
    %{name: "Patch Mode Workbench", type: "Lab", owner: "UI Systems", tags: ~w(patches dom)},
    %{name: "Component Forge", type: "Renderer", owner: "Design Eng", tags: ~w(heex components)},
    %{name: "Edge Intake Queue", type: "Dataset", owner: "Support", tags: ~w(queue search)},
    %{
      name: "Beacon Release Notes",
      type: "Document",
      owner: "Product",
      tags: ~w(content components)
    },
    %{name: "Atlas Region Map", type: "Dataset", owner: "Field", tags: ~w(geo search)},
    %{
      name: "Pulse Incident Feed",
      type: "Stream",
      owner: "Reliability",
      tags: ~w(streaming activity)
    },
    %{
      name: "Handoff Checklist",
      type: "Workflow",
      owner: "Success",
      tags: ~w(commands lifecycle)
    },
    %{name: "Control Plane Audit", type: "Report", owner: "Security", tags: ~w(signals audit)},
    %{name: "Launch Readiness", type: "Checklist", owner: "Product", tags: ~w(validation ready)}
  ]

  @impl Dstar.Page
  def mount(conn, _params) do
    results = search("", "all")

    assign(conn,
      page_title: "Search as you type, with Dstar",
      meta: %{
        description:
          "A search box that filters as you type, in Phoenix with Dstar: one request up, one HTML patch back, shown beside the wire and the handler that answered.",
        path: ~p"/search"
      },
      query: "",
      segment: "all",
      results: results,
      result_count: length(results)
    )
  end

  @impl Dstar.Page
  def render(assigns) do
    assigns =
      Map.merge(assigns, %{
        blocks: @blocks,
        guide: @guide,
        guide_on: @guide_on,
        comparison: DstarDemoWeb.Snippets.fetch!(:active_search)
      })

    ~H"""
    <.demo_page
      path={~p"/search"}
      route={~s|dstar "/search", ActiveSearchPage|}
      file="active_search_page.ex"
      blocks={@blocks}
      events="search"
      guide={@guide}
      guide_on={@guide_on}
      points={[
        "data-bind keeps the query and segment on the client.",
        "Typing posts a page event with the latest signals.",
        "Only #search-results is patched, not the input chrome.",
        "Empty and no-results states are server-rendered."
      ]}
      comparison={@comparison}
    >
      <:browser>
        <.demo query={@query} segment={@segment} results={@results} />
      </:browser>
      <:not_shown>
        Not shown: <code>result_panel/1</code>, the component the handler renders, and the twelve
        records it searches.
      </:not_shown>
    </.demo_page>
    """
  end

  @doc """
  The search box, its segment buttons and the results. It declares its own
  signals, so it works on any page whose module answers the "search" event.
  """
  attr :query, :string, default: ""
  attr :segment, :string, default: "all"
  attr :results, :list, default: nil

  def demo(assigns) do
    results = assigns.results || search(assigns.query, assigns.segment)
    assigns = Map.merge(assigns, %{results: results, segments: @segments})

    ~H"""
    <div class="dm-search" data-signals={Jason.encode!(%{query: @query, segment: @segment})}>
      <label class="dm-label" for="search-query">
        Search the inventory <span data-show="$_searchPending" style="display: none">searching…</span>
      </label>
      <%!-- xray:begin --%>
      <input
        id="search-query"
        class="dm-input"
        placeholder="Try stream or patch"
        autocomplete="off"
        value={@query}
        data-bind:query
        data-indicator="_searchPending"
        data-on:input__debounce.240ms={event("search")}
      />
      <%!-- xray:end --%>
      <div class="dm-segments" role="group" aria-label="Kind of record">
        <button
          :for={segment <- @segments}
          id={"search-segment-#{segment}"}
          type="button"
          class={["xr-btn capitalize", @segment == segment && "is-on"]}
          data-class:is-on={"$segment == '#{segment}'"}
          data-indicator="_searchPending"
          data-on:click={"$segment = '#{segment}'; #{event("search")}"}
        >
          {segment}
        </button>
      </div>
      <div class="xr-target" data-xr-target="search-results">
        <span class="xr-tag">#search-results</span>
        <.result_panel
          results={@results}
          query={@query}
          segment={@segment}
          result_count={length(@results)}
        />
      </div>
    </div>
    """
  end

  @impl Dstar.Page
  # xray:begin
  def handle_event(conn, "search", signals) do
    query = String.trim(signals["query"] || "")
    segment = signals["segment"] || "all"
    results = search(query, segment)

    # The client owns query/segment — echoing them back would clobber
    # anything typed while this response was in flight.
    patch(conn, &result_panel/1,
      results: results,
      query: query,
      segment: segment,
      result_count: length(results)
    )
  end

  # xray:end

  attr :results, :list, required: true
  attr :query, :string, required: true
  attr :segment, :string, required: true
  attr :result_count, :integer, required: true

  def result_panel(assigns) do
    ~H"""
    <div id="search-results" class="dm-results">
      <p class="dm-results-head">
        <b>{@result_count} {if(@result_count == 1, do: "match", else: "matches")}</b>
        <span>query: {if(@query == "", do: "empty", else: @query)} · segment: {@segment}</span>
      </p>
      <p :if={@query == "" and @segment == "all"} class="dm-results-note">
        Everything, until you type. This first list came with the page.
      </p>
      <p :if={@results == []} class="dm-results-note">
        No matching records. Try a broader term, or go back to “All”.
      </p>
      <ul :if={@results != []}>
        <li :for={item <- @results}>
          <b>{item.name}</b>
          <span>{item.type} · {item.owner}</span>
          <span class="dm-tags"><code :for={tag <- item.tags}>{tag}</code></span>
        </li>
      </ul>
    </div>
    """
  end

  defp search(query, segment) do
    query = String.downcase(query || "")
    segment = String.downcase(segment || "all")

    @items
    |> Enum.filter(fn item ->
      haystack =
        [item.name, item.type, item.owner | item.tags]
        |> Enum.join(" ")
        |> String.downcase()

      segment_match? = segment == "all" or String.downcase(item.type) == segment
      query_match? = query == "" or String.contains?(haystack, query)

      segment_match? and query_match?
    end)
  end
end
