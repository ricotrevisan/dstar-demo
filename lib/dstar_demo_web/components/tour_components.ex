defmodule DstarDemoWeb.TourComponents do
  @moduledoc """
  The chrome the landing page and the showcase share: the page shell that
  scopes their fonts and colours (`assets/css/tour.css`), and the code boxes.
  """
  use Phoenix.Component

  alias DstarDemoWeb.Layouts

  use Phoenix.VerifiedRoutes,
    endpoint: DstarDemoWeb.Endpoint,
    router: DstarDemoWeb.Router,
    statics: DstarDemoWeb.static_paths()

  attr :signals, :map, default: %{}
  attr :class, :string, default: nil
  attr :current, :string, default: nil, doc: "the site section to underline in the header"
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
      <Layouts.site_header current={@current}>
        <:middle>{render_slot(@bar)}</:middle>
      </Layouts.site_header>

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
