defmodule DstarDemoWeb.Showcase do
  @moduledoc """
  The showcase, in the order `/showcase` lists it. Each demo is named for the
  thing people build with it, not for the mechanism behind it.

  The index, the demo pages' "next" links and the old shell's sidebar all read
  this list, so a demo is renamed or reordered here and nowhere else.

  `shape` is the one line of mechanism a demo keeps: what crosses the wire.
  `preview` says what the index shows beside it: `:live` for a demo whose
  working part is embedded and runs there, `:still` for a drawing of it.
  """

  @things [
    %{
      path: "/search",
      title: "Search as you type",
      blurb:
        "Type, pause, and the list narrows. The server filters and sends back the results; the box you are typing in is never touched.",
      shape: "1 request, 1 patch",
      preview: :live
    },
    %{
      path: "/streaming",
      title: "A long job with progress",
      blurb:
        "Start a job and watch it report back: a bar, three numbers and a log, pushed down one response that ends when the job does.",
      shape: "1 request, held open until the job ends",
      preview: :live
    },
    %{
      path: "/commands",
      title: "A form that validates as you type",
      blurb:
        "A plain HTML form. Each pause posts it, and the server answers with the message for every field.",
      shape: "1 form post, 6 patches",
      preview: :still
    },
    %{
      path: "/collections",
      title: "A list that stays live",
      blurb:
        "Add or move an item in one tab and every other tab catches up, each one keeping the filter it had.",
      shape: "1 stream, and each tab reloads its own view",
      preview: :still
    },
    %{
      path: "/presence",
      title: "Who's online",
      blurb:
        "Open the room in two tabs. Each sees the other arrive, change its name, ping the room and leave.",
      shape: "Phoenix.Presence over 1 stream",
      preview: :still
    },
    %{
      path: "/patch-lab",
      title: "Add, swap or remove one element",
      blurb:
        "Seven buttons, seven ways to change one spot on the page: replace it, fill it, add before or after it, or take it away.",
      shape: "a selector and a mode",
      preview: :still
    },
    %{
      path: "/signals",
      title: "State that stays in the browser",
      blurb:
        "Type and the preview follows with no request at all. Then send it, clear it or remove it, and read what the server was told.",
      shape: "signals, sent with every request",
      preview: :still
    },
    %{
      path: "/components",
      title: "A component you reuse",
      blurb:
        "One module holds a widget's markup and its events. Put it on any page, and its clicks go straight to it.",
      shape: "POST /ds/:module/:event",
      preview: :still
    },
    %{
      path: "/scripts",
      title: "A redirect after save",
      blurb:
        "Sometimes the server needs the browser to do one thing: go to another page, focus a field, log a line.",
      shape: "redirect, execute_script, console_log",
      preview: :still
    },
    %{
      path: "/auth",
      title: "Pages behind a login",
      blurb:
        "Every click and every stream is an HTTP request, so the login check you already have covers all of them.",
      shape: "one plug pipeline",
      preview: :still
    }
  ]

  @doc "Every demo, in showcase order."
  def all, do: @things

  @doc "The demo served at `path`."
  def fetch!(path), do: Enum.find(@things, &(&1.path == path)) || raise(KeyError, key: path)

  @doc "The demo after the one at `path`, wrapping round to the first."
  def next(path) do
    index = Enum.find_index(@things, &(&1.path == path)) || raise(KeyError, key: path)
    Enum.at(@things, rem(index + 1, length(@things)))
  end

  @doc "A DOM id for the demo's entry on the index, e.g. `thing-search`."
  def dom_id(%{path: "/" <> slug}), do: "thing-" <> slug
end
