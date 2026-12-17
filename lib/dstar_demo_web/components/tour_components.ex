defmodule DstarDemoWeb.TourComponents do
  @moduledoc """
  The chrome of `/tour`: the page shell that scopes its fonts and colours
  (`assets/css/tour.css`), the top bar, and the code boxes.
  """
  use Phoenix.Component

  alias DstarDemoWeb.Layouts

  use Phoenix.VerifiedRoutes,
    endpoint: DstarDemoWeb.Endpoint,
    router: DstarDemoWeb.Router,
    statics: DstarDemoWeb.static_paths()

  attr :signals, :map, default: %{}
  attr :class, :string, default: nil
  attr :rest, :global
  slot :bar, doc: "extra content for the top bar, between the mark and the links"
  slot :inner_block, required: true

  def tour_shell(assigns) do
    ~H"""
    <div
      class={["tour min-h-dvh bg-base-100 text-base-content", @class]}
      data-signals={@signals != %{} && Jason.encode!(@signals)}
      {@rest}
    >
      <header class="sticky top-0 z-30 border-b border-base-300 bg-base-100">
        <div class="mx-auto flex h-14 w-full max-w-[1480px] items-center justify-between gap-3 px-4 sm:px-6">
          <a href={~p"/"} class="flex shrink-0 items-center gap-2.5 text-[15px] font-semibold">
            <img src={~p"/images/favicon.svg"} alt="" width="26" height="26" /> Dstar
          </a>
          <div class="min-w-0 flex-1">{render_slot(@bar)}</div>
          <nav class="flex shrink-0 items-center gap-1 sm:gap-2" aria-label="Site">
            <a href="https://hexdocs.pm/dstar" class="tour-navlink max-sm:hidden">Docs</a>
            <a href="https://github.com/ricotrevisan/dstar" class="tour-navlink max-sm:hidden">
              GitHub
            </a>
            <Layouts.theme_toggle />
          </nav>
        </div>
      </header>

      {render_slot(@inner_block)}
    </div>
    """
  end

  @doc """
  A highlighted code excerpt with no frame of its own, for a panel that is
  already a code surface. `language` is `"elixir"` or `"heex"`.
  """
  attr :code, :string, required: true
  attr :language, :string, default: "elixir"
  attr :class, :string, default: nil
  attr :rest, :global

  def code_excerpt(assigns) do
    ~H"""
    <pre class={["hl tour-code", @class]} {@rest}><code>{DstarDemoWeb.CodeHighlight.highlight(@code, @language)}</code></pre>
    """
  end

  @doc """
  Code in a box that reads as code at a glance: a file tab, a dark surface in
  both themes, and syntax colour. `parts` is a list of `{language, code}`, so
  a template excerpt and the Elixir beside it are each lexed properly.

  The default slot, when given, replaces the parts: the caller renders its
  own `<pre>` (sentence 2 does, to put an input in the middle of the code).
  """
  attr :file, :string, required: true
  attr :parts, :list, default: []
  attr :class, :string, default: nil
  attr :rest, :global
  slot :action, doc: "a control at the right of the file tab"
  slot :note, doc: "a line under the code, inside the box"
  slot :inner_block

  def code_box(assigns) do
    ~H"""
    <figure class={["tour-codebox", @class]} {@rest}>
      <figcaption>
        <span class="tour-codebox-file">{@file}</span>
        {render_slot(@action)}
      </figcaption>
      <div class="tour-codebox-body">
        <%= if @inner_block != [] do %>
          {render_slot(@inner_block)}
        <% else %>
          <.code_excerpt :for={{language, code} <- @parts} code={code} language={language} />
        <% end %>
      </div>
      <p :if={@note != []} class="tour-codebox-note">{render_slot(@note)}</p>
    </figure>
    """
  end
end
