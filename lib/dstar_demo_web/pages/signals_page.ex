defmodule DstarDemoWeb.SignalsPage do
  use DstarDemoWeb, :dstar_page

  @impl Dstar.Page
  def mount(conn, _params) do
    assign(conn,
      scope: "release",
      filter: "open",
      draft: "client-note",
      server_tick: 0,
      audit_trail: "No request yet",
      last_read: %{}
    )
  end

  @impl Dstar.Page
  def render(assigns) do
    assigns = Map.put(assigns, :snippet, DstarDemoWeb.Snippets.fetch!(:signals))

    ~H"""
    <.demo_shell
      active={~p"/signals"}
      title="Signal-native UI"
      summary="Clear a draft without breaking its input, then remove a separate copy and check what the browser sends next."
      signals={
        %{
          scope: @scope,
          filter: @filter,
          draft: @draft,
          server_tick: @server_tick
        }
      }
    >
      <:demo>
        <section class="grid gap-5 xl:grid-cols-[minmax(0,1fr)_340px]">
          <div class="min-w-0 border border-base-300 bg-base-200 p-5">
            <div class="grid gap-4 md:grid-cols-3">
              <label class="block">
                <span class="mb-2 block text-sm font-medium text-base-content/80">Scope</span>
                <input
                  id="signals-scope"
                  data-bind:scope
                  value={@scope}
                  class="w-full rounded-md border border-base-300 bg-base-100 px-3 py-2.5 text-base-content transition focus:border-primary focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-primary"
                />
              </label>
              <label class="block">
                <span class="mb-2 block text-sm font-medium text-base-content/80">Filter</span>
                <input
                  id="signals-filter"
                  data-bind:filter
                  value={@filter}
                  class="w-full rounded-md border border-base-300 bg-base-100 px-3 py-2.5 text-base-content transition focus:border-primary focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-primary"
                />
              </label>
              <label class="block">
                <span class="mb-2 block text-sm font-medium text-base-content/80">Draft</span>
                <input
                  id="signals-draft"
                  data-bind:draft
                  value={@draft}
                  class="w-full rounded-md border border-base-300 bg-base-100 px-3 py-2.5 text-base-content transition focus:border-primary focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-primary"
                />
              </label>
            </div>

            <div
              id="signals-local-preview"
              class="mt-5 border border-primary/35 bg-primary/10 p-4"
            >
              <div class="flex flex-wrap items-center justify-between gap-3">
                <div>
                  <p class="text-sm font-semibold text-base-content">Instant local projection</p>
                  <p class="mt-1 text-xs text-base-content/60">
                    Typing updates this preview without sending a request.
                  </p>
                </div>
                <.pill label="client only" tone="good" />
              </div>
              <p
                class="mt-4 font-mono text-sm font-semibold text-base-content"
                data-text="$scope + ' · ' + $filter"
              >
                {@scope} · {@filter}
              </p>
              <p
                class="mt-2 text-sm text-base-content/70"
                data-show="$draft"
                data-text="'Draft: ' + $draft"
              >
                Draft: {@draft}
              </p>
              <p class="mt-2 text-sm text-base-content/70" data-show="!$draft">
                Draft is empty. Type to start again.
              </p>
            </div>

            <div class="mt-5 flex flex-wrap gap-2">
              <.action_button
                id="signals-read"
                label="Read"
                icon="hero-eye-micro"
                click={event("read")}
                active
              />
              <.action_button
                id="signals-patch"
                label="Copy draft"
                icon="hero-arrow-up-tray-micro"
                click={event("patch")}
              />
              <.action_button
                id="signals-clear"
                label="Clear draft"
                icon="hero-x-mark-micro"
                click={event("clear")}
              />
              <.action_button
                id="signals-remove"
                label="Remove copy"
                icon="hero-trash-micro"
                click={event("remove")}
              />
            </div>

            <.inspector
              server_tick={@server_tick}
              audit_trail={@audit_trail}
              last_read={@last_read}
            />
          </div>

          <aside class="border border-base-300 bg-base-100 p-4">
            <p class="font-mono text-xs tracking-wide text-base-content/65 uppercase">
              Try it
            </p>
            <ol class="mt-4 space-y-2 text-sm text-base-content/80">
              <li class="bg-base-200 px-3 py-2">
                1. Edit the draft. Click Copy draft to store a separate signal called <code>ephemeral</code>.
              </li>
              <li class="bg-base-200 px-3 py-2">
                2. Clear draft, then click Read. The request shows <code>draft: ""</code>
                and keeps the copy.
              </li>
              <li class="bg-base-200 px-3 py-2">
                3. Remove copy, then click Read again. The request no longer includes <code>ephemeral</code>.
              </li>
              <li class="bg-base-200 px-3 py-2">
                4. Type a new draft. Copy it and click Read to see both values again.
              </li>
            </ol>
          </aside>
        </section>
      </:demo>

      <:how_it_works>
        <.key_points items={[
          "Bindings and expressions react locally before any request reaches Phoenix.",
          "handle_event/3 receives the request signals already read.",
          "patch_signals/2 can clear a bound field with an empty string.",
          "Patching a signal with nil removes its key from future requests."
        ]} />

        <.prose>
          In Datastar 1.0.1, removing a signal can leave its input and preview showing stale
          values, even after you type again. Clear the bound <code>draft</code> with an empty
          string instead. Patch <code>ephemeral</code> with <code>nil</code> to remove the copy
          that no element reads directly. Click Read after either change to inspect the next request.
        </.prose>

        <div class="mt-6">
          <.code_block
            language={@snippet.wiring_language}
            label={@snippet.source}
            code={@snippet.wiring}
          />
        </div>
      </:how_it_works>

      <:comparison>
        <.prose>
          This is the one comparison where the two sides are not solving the same
          problem, because LiveView does not have the concept this page inspects.
        </.prose>

        <.compare>
          <:dstar>
            <.code_block
              language={@snippet.wiring_language}
              label={@snippet.source}
              code={@snippet.wiring}
            />
          </:dstar>

          <:liveview>
            <.code_block language="elixir" label="illustrative" code={@snippet.liveview} />
          </:liveview>
        </.compare>
      </:comparison>
    </.demo_shell>
    """
  end

  @impl Dstar.Page
  def handle_event(conn, "read", signals) do
    show_request(conn, signals, "Read only", current_tick(signals))
  end

  def handle_event(conn, "patch", signals) do
    tick = next_tick(signals)
    copy = signals["draft"] || ""

    conn
    |> patch_signals(%{ephemeral: copy, server_tick: tick})
    |> show_request(signals, "Copied draft to ephemeral", tick)
  end

  def handle_event(conn, "clear", signals) do
    conn
    |> patch_signals(%{draft: ""})
    |> show_request(signals, "Cleared draft", current_tick(signals))
  end

  def handle_event(conn, "remove", signals) do
    conn
    |> patch_signals(%{ephemeral: nil})
    |> show_request(signals, "Removed ephemeral", current_tick(signals))
  end

  defp show_request(conn, signals, action, tick) do
    patch(conn, &inspector/1, %{
      last_read: Map.drop(signals, ["csrf", "_csrf_token", "tabId", "last_read"]),
      audit_trail: action,
      server_tick: tick
    })
  end

  attr :server_tick, :integer, required: true
  attr :audit_trail, :string, required: true
  attr :last_read, :map, required: true

  def inspector(assigns) do
    ~H"""
    <div id="signals-inspector" class="mt-5 border border-base-300 bg-base-100 p-4">
      <div class="flex flex-wrap items-center justify-between gap-3">
        <div>
          <p class="text-sm font-semibold text-base-content">Last request</p>
          <p class="mt-1 text-xs text-base-content/70">{@audit_trail}</p>
        </div>
        <.pill label={"tick #{@server_tick}"} tone="info" />
      </div>

      <p class="mt-2 text-sm text-base-content/70">
        This is what the browser sent. Click Read after a change to check the next request.
      </p>
      <pre class="mt-4 overflow-x-auto border border-base-300 bg-base-200 p-3 font-mono text-xs leading-5 text-base-content"><code>{Jason.encode!(@last_read, pretty: true)}</code></pre>
    </div>
    """
  end

  defp next_tick(signals) do
    case signals["server_tick"] do
      tick when is_integer(tick) -> tick + 1
      tick when is_binary(tick) -> String.to_integer(tick) + 1
      _ -> 1
    end
  rescue
    ArgumentError -> 1
  end

  defp current_tick(signals) do
    case signals["server_tick"] do
      tick when is_integer(tick) -> tick
      tick when is_binary(tick) -> String.to_integer(tick)
      _ -> 0
    end
  rescue
    ArgumentError -> 0
  end
end
