defmodule DstarDemoWeb.XraySource do
  @moduledoc """
  Reads the code an X-ray shows from the page's own source file, at compile
  time, so the code on screen is the code that answered.

  A page marks what to show:

      # xray:begin
      def handle_event(conn, "search", signals) do
        ...
      end

      # xray:end

  and, inside a template, with HEEx comments:

      <%!-- xray:begin --%>
      <input data-bind:query data-on:input={event("search")} />
      <%!-- xray:end --%>

  `read!/1` returns one block per function (or per template excerpt), in file
  order, each tagged with the kind of request that runs it. `assets/js/wire_tap.js`
  lights a block up by that key when a matching request crosses the wire.

  Call it from a module attribute. A page reading its own file needs nothing
  more; a module reading another's should also mark it `@external_resource`.
  """

  # Built by concatenation so this file doesn't match itself.
  @open "xray" <> ":begin"
  @close "xray" <> ":end"

  @type block :: %{key: String.t(), language: String.t(), code: String.t()}

  @spec read!(Path.t()) :: [block()]
  def read!(path) do
    source = File.read!(path)

    ~r/^[ \t]*(#|<%!--) #{@open}(?: --%>)?\n(.*?)^[ \t]*(?:#|<%!--) #{@close}/ms
    |> Regex.scan(source, capture: :all_but_first)
    |> Enum.flat_map(fn
      ["#", code] ->
        # A new block starts at each function (or the comment or @impl above
        # it) at the module's own indentation, not at each blank line: a
        # function body may have blank lines and comments of its own.
        code
        |> String.split(~r/\n\n(?=  (?:@impl |defp? |# ))/, trim: true)
        |> Enum.map(&block(&1, "elixir"))

      [_heex, code] ->
        [block(code, "heex")]
    end)
    |> Enum.reject(&(&1.code == ""))
  end

  @doc "How many lines of the file the blocks show."
  @spec line_count([block()]) :: non_neg_integer()
  def line_count(blocks) do
    blocks |> Enum.map(&length(String.split(&1.code, "\n"))) |> Enum.sum()
  end

  defp block(code, language) do
    code = code |> DstarDemoWeb.CodeHighlight.dedent() |> String.trim_trailing()
    %{key: key(code, language), language: language, code: code}
  end

  # What runs a block. `event:read` covers "read" and "read:" <> id alike.
  defp key(_code, "heex"), do: "template"

  defp key(code, "elixir") do
    cond do
      event = Regex.run(~r/def handle_event\(\w+, "([^":]+)/, code) ->
        "event:" <> Enum.at(event, 1)

      code =~ ~r/def (handle_connect|stream_key)\(/ ->
        "connect"

      code =~ ~r/def handle_info\(/ ->
        "info"

      # A private helper the handlers share: it runs whenever a patch goes out.
      code =~ ~r/defp \w+/ ->
        "patch"

      true ->
        "other"
    end
  end
end
