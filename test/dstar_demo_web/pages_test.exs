defmodule DstarDemoWeb.PagesTest do
  use DstarDemoWeb.ConnCase

  import Dstar.Test

  test "GET /showcase lists every demo once, by the thing people build", %{conn: conn} do
    conn = get(conn, ~p"/showcase")
    response = html_response(conn, 200)

    assert response =~ "Things people build."

    # Declared kebab-case so Datastar camelizes it to the exact "tabId"
    # signal the StreamRegistry reads — HTML lowercases attribute names,
    # so data-signals:tabId would silently create a "tabid" signal.
    assert response =~ ~s[data-signals:tab-id=]

    document = LazyHTML.from_document(response)
    things = DstarDemoWeb.Showcase.all()

    # One index: every demo that used to be split across /showcase and
    # /examples is an entry here, in catalogue order, under its new name.
    headings = LazyHTML.query(document, "#showcase-map > li h2 a")
    assert LazyHTML.attribute(headings, "href") == Enum.map(things, & &1.path)

    for thing <- things do
      assert LazyHTML.text(headings) =~ thing.title
    end

    assert Enum.sort(Enum.map(things, & &1.path)) ==
             Enum.sort(
               ~w(/collections /streaming /patch-lab /signals /presence) ++
                 ~w(/commands /search /components /scripts /auth)
             )

    refute response =~ "Examples / Reference"
    refute response =~ ~s[href="/examples"]

    # Restyled onto theme tokens — no leftover hardcoded dark utilities.
    refute response =~ "bg-zinc-950"
    refute response =~ "text-zinc-100"
    refute response =~ "bg-emerald-300"
  end

  test "GET /showcase shows every demo: the live ones running, the rest drawn", %{conn: conn} do
    document = conn |> get(~p"/showcase") |> html_response(200) |> LazyHTML.from_document()

    for thing <- DstarDemoWeb.Showcase.all() do
      entry = LazyHTML.query(document, "#" <> DstarDemoWeb.Showcase.dom_id(thing))

      case thing.preview do
        :live ->
          # The demo's own working part, and a wire log told which requests are its.
          assert Enum.count(LazyHTML.query(entry, ".sc-live [data-wire]")) == 1,
                 "#{thing.path} has no wire beside its live preview"

        :still ->
          still = LazyHTML.query(entry, "a.sc-still")
          assert LazyHTML.attribute(still, "href") == [thing.path]
          # A drawing, not content: the heading and link above it say what it is.
          assert LazyHTML.attribute(still, "aria-hidden") == ["true"]
          assert LazyHTML.attribute(still, "tabindex") == ["-1"]
      end
    end

    # The search preview is the demo's own input, posting this page's event.
    [search] =
      document
      |> LazyHTML.query("#thing-search #search-query")
      |> LazyHTML.attribute("data-on:input__debounce.240ms")

    assert search =~ "/_event/search"
    assert attribute(document, "#wire-search", "data-wire-events") == ["search"]

    # The job preview is the demo's own button, opening this page's stream.
    [start] = attribute(document, "#thing-streaming #start-stream", "data-on:click")
    assert start =~ "retryMaxCount: 0"
    assert attribute(document, "#wire-job", "data-wire-stream") == [""]
  end

  test "the showcase previews are answered by the demos' own handlers", %{conn: conn} do
    search = post_event(conn, ~p"/showcase", "search", %{"query" => "stream", "segment" => "all"})

    assert_patched_element(search, "#search-results")
    assert sse_body(search) =~ "Northstar Metrics"
    refute sse_body(search) =~ "datastar-patch-signals"

    job = post_json(build_conn(), ~p"/showcase", %{"tabId" => "showcase-preview-tab"})

    assert_patched_signals(job, %{streamStatus: "complete", progress: 100})
    assert sse_body(job) =~ "selector #activity-log"

    assert Dstar.Utility.StreamRegistry.owner(
             {{:dstar_demo, :streaming_dashboard}, "showcase-preview-tab"}
           ) == :error
  end

  test "GET /examples moves permanently to the one index", %{conn: conn} do
    assert conn |> get("/examples") |> redirected_to(301) == "/showcase"
  end

  test "GET /commands", %{conn: conn} do
    conn = get(conn, ~p"/commands")

    response = html_response(conn, 200)
    assert response =~ "Form data validation"
    assert response =~ ~s[id="access-pass-form"]
    assert response =~ ~s[novalidate]
    assert response =~ ~s[name="_csrf_token"]
    assert response =~ ~s[name="email"]
    assert response =~ ~s[type="email"]
    assert response =~ ~s[required]
    refute response =~ "data-bind:email"
    refute response =~ "data-on-signal-patch"

    document = LazyHTML.from_document(response)
    form = LazyHTML.query(document, "#access-pass-form")
    email_input = LazyHTML.query(document, "#access-pass-email-input")
    first_name_input = LazyHTML.query(document, "#access-pass-first_name-input")

    [submit_action] = LazyHTML.attribute(form, "data-on:submit")
    assert submit_action =~ "/_event/validate"
    assert submit_action =~ "contentType: 'form'"

    # Debounced live validation: each input posts the whole form 240ms
    # after the user stops typing, and 1Password leaves the fields alone.
    for input <- [email_input, first_name_input] do
      [check_action] = LazyHTML.attribute(input, "data-on:input__debounce.240ms")
      assert check_action =~ "/_event/check"
      assert check_action =~ "contentType: 'form'"
      assert LazyHTML.attribute(input, "data-1p-ignore") == [""]
      assert LazyHTML.attribute(input, "data-op-ignore") == [""]
    end

    assert LazyHTML.attribute(form, "novalidate") == [""]
    assert LazyHTML.attribute(email_input, "required") == [""]
    assert LazyHTML.attribute(first_name_input, "minlength") == ["2"]
  end

  test "GET demo pages", %{conn: conn} do
    for {path, marker} <- demo_pages() do
      response =
        conn
        |> recycle()
        |> get(path)
        |> html_response(200)

      assert response =~ marker
    end
  end

  test "demo pages render unique DOM ids for stable Datastar patch targets", %{conn: conn} do
    # The index too: it embeds two demos' working parts side by side.
    for {path, _marker} <- demo_pages() ++ [{~p"/showcase", nil}] do
      response =
        conn
        |> recycle()
        |> get(path)
        |> html_response(200)

      # Anchored on the preceding whitespace so this matches a real `id`
      # attribute and not the tail of another attribute's name. Makeup emits
      # `data-group-id="hl-1"` on both halves of a matching delimiter pair —
      # deliberately repeated, and not a DOM id at all.
      ids = Regex.scan(~r/\sid="([^"]+)"/, response, capture: :all_but_first) |> List.flatten()
      duplicate_ids = ids -- Enum.uniq(ids)

      assert duplicate_ids == [],
             "#{path} has duplicate ids: #{inspect(Enum.uniq(duplicate_ids))}"
    end
  end

  test "form validation submit accepts company email", %{conn: conn} do
    conn =
      post_form_event(conn, ~p"/commands", "validate", %{
        "email" => "ada@example.com",
        "first_name" => "Ada",
        "last_name" => "Lovelace"
      })

    conn
    |> assert_patched_element("#form-status")
    |> assert_patched_element("#access-pass-email-feedback")
    |> assert_patched_element("#access-pass-first_name-feedback")
    |> assert_patched_element("#access-pass-last_name-feedback")
    |> assert_patched_element("#validation-panel")
    |> assert_patched_element("#form-payload")

    assert sse_body(conn) =~ "accepted"
    refute sse_body(conn) =~ "datastar-patch-signals"
  end

  test "active search event patches only result panel", %{conn: conn} do
    conn = post_event(conn, ~p"/search", "search", %{"query" => "stream", "segment" => "all"})

    assert_patched_element(conn, "#search-results")
    assert sse_body(conn) =~ "Northstar Metrics"
    refute sse_body(conn) =~ "selector #search-query"

    # Echoing query/segment back would clobber whatever the user typed
    # while the response was in flight — the client owns those signals.
    refute sse_body(conn) =~ "datastar-patch-signals"
  end

  test "GET /search drives the pending banner from a client-local indicator", %{conn: conn} do
    response = conn |> get(~p"/search") |> html_response(200)

    assert response =~ ~s[data-indicator="_searchPending"]
    assert response =~ ~s[data-show="$_searchPending"]
    refute response =~ "$searchPending = true"
  end

  test "streaming page stream emits bounded dashboard stream", %{conn: conn} do
    conn = post_json(conn, ~p"/streaming", %{"tabId" => "test-tab"})

    assert_patched_signals(conn, %{streamStatus: "complete", progress: 100})
    assert sse_body(conn) =~ "selector #activity-log"
    assert sse_body(conn) =~ "mode prepend"
  end

  @tag timeout: 5_000
  test "streaming stream unregisters its tab key when the client drops mid-stream", %{
    conn: conn
  } do
    tab_id = "stream-error-tab"
    signals = %{"tabId" => tab_id}

    conn = %{
      conn
      | method: "POST",
        body_params: signals,
        params: signals,
        adapter: {DstarDemoWeb.ClosingSSEAdapter, %{chunks_left: 2}}
    }

    assert %Plug.Conn{state: :chunked} =
             Dstar.Page.Plug.call(
               conn,
               Dstar.Page.Plug.init({:stream, DstarDemoWeb.StreamingDashboardPage})
             )

    assert Dstar.Utility.StreamRegistry.owner({{:dstar_demo, :streaming_dashboard}, tab_id}) ==
             :error
  end

  test "streaming stream unregisters its tab key on graceful completion", %{conn: conn} do
    conn = post_json(conn, ~p"/streaming", %{"tabId" => "stream-complete-tab"})

    assert_patched_signals(conn, %{streamStatus: "complete"})

    # The registered process (this test process, under keep-alive: the
    # connection process) outlives the completed stream; a stale entry
    # would let the next connect kill it mid-unrelated-request.
    assert Dstar.Utility.StreamRegistry.owner(
             {{:dstar_demo, :streaming_dashboard}, "stream-complete-tab"}
           ) == :error
  end

  test "patch lab events exercise every Datastar patch mode", %{conn: conn} do
    # outer is Datastar's default patch mode; dstar omits its mode line.
    cases = [
      {"outer", nil, "#lab-target", "Outer patch replaced this node"},
      {"inner", "mode inner", "#lab-target", "Inner patch 1"},
      {"append", "mode append", "#patch-list", "append patch #1"},
      {"prepend", "mode prepend", "#patch-list", "prepend patch #1"},
      {"before", "mode before", "#anchor-row", "before patch #1"},
      {"after", "mode after", "#anchor-row", "after patch #1"},
      {"remove", "mode remove", "#removable-note", nil}
    ]

    for {mode, mode_line, selector, marker} <- cases do
      event_conn =
        conn
        |> recycle()
        |> post_event(~p"/patch-lab", mode, %{"patch_count" => 0})

      body = sse_body(event_conn)
      assert body =~ "useViewTransition true"
      if mode_line, do: assert(body =~ mode_line, "#{mode}: expected #{mode_line} in SSE body")
      assert body =~ "selector #{selector}", "#{mode}: expected selector #{selector}"
      if marker, do: assert(body =~ marker)
      assert_patched_signals(event_conn, %{selected_mode: mode, patch_count: 1})
    end
  end

  test "component stage events dispatch every kind to the Dstar.Component", %{conn: conn} do
    encoded = Dstar.Actions.encode_module(DstarDemoWeb.ComponentStage)

    for {kind, marker} <- [
          {"profile", "Ada Lovelace"},
          {"timeline", "Patch timeline"},
          {"deploy", "Deploy summary"}
        ] do
      event_conn =
        conn
        |> recycle()
        |> post_json("/ds/#{encoded}/#{kind}", %{"render_count" => 0})

      event_conn
      |> assert_patched_signals(%{component_kind: kind, render_count: 1})
      |> assert_patched_element("#component-stage")

      assert sse_body(event_conn) =~ marker
    end
  end

  test "form validation submit reports server errors", %{conn: conn} do
    conn =
      post_form_event(conn, ~p"/commands", "validate", %{
        "email" => "ada@personal.test",
        "first_name" => "Ada",
        "last_name" => "L"
      })

    conn
    |> assert_patched_element("#form-status")
    |> assert_patched_element("#access-pass-email-feedback")
    |> assert_patched_element("#access-pass-first_name-feedback")
    |> assert_patched_element("#access-pass-last_name-feedback")
    |> assert_patched_element("#validation-panel")
    |> assert_patched_element("#form-payload")

    assert sse_body(conn) =~ "server rejected"
    assert sse_body(conn) =~ "Use an @example.com email"
    assert sse_body(conn) =~ "Use at least 2 characters"
  end

  test "debounced input check patches live feedback per field", %{conn: conn} do
    conn =
      post_form_event(conn, ~p"/commands", "check", %{
        "email" => "ada@example.com",
        "first_name" => "A",
        "last_name" => "Lovelace"
      })

    conn
    |> assert_patched_element("#form-status")
    |> assert_patched_element("#access-pass-email-feedback")
    |> assert_patched_element("#access-pass-first_name-feedback")
    |> assert_patched_element("#access-pass-last_name-feedback")
    |> assert_patched_element("#validation-panel")
    |> assert_patched_element("#form-payload")

    body = sse_body(conn)
    assert body =~ "live checking"
    assert body =~ "Company email accepted"
    assert body =~ "Use at least 2 characters"
    assert body =~ "2/3 valid"
    # The live check shows what has reached the server, without a submit verdict.
    refute body =~ "server rejected"
    refute body =~ "Server accepted the form data"
  end

  test "form reset event clears validation feedback", %{conn: conn} do
    conn =
      post_event(conn, ~p"/commands", "reset", %{
        "email" => "ada@example.com",
        "first_name" => "Ada",
        "last_name" => "Lovelace"
      })

    conn
    |> assert_patched_element("#form-status")
    |> assert_patched_element("#access-pass-email-feedback")
    |> assert_patched_element("#access-pass-first_name-feedback")
    |> assert_patched_element("#access-pass-last_name-feedback")
    |> assert_patched_element("#validation-panel")
    |> assert_patched_element("#form-payload")

    assert sse_body(conn) =~ "not submitted"
    assert sse_body(conn) =~ "Server feedback appears here"
    assert sse_body(conn) =~ "No form data has reached the server yet"
  end

  test "signals page projects bound state locally before a server event", %{conn: conn} do
    response = conn |> get(~p"/signals") |> html_response(200)
    preview = response |> LazyHTML.from_document() |> LazyHTML.query("#signals-local-preview")

    assert LazyHTML.text(preview) =~ "without sending a request"
    assert response =~ "data-bind:draft"
    refute response =~ "data-bind:ephemeral"
    refute response =~ "$ephemeral"

    assert LazyHTML.attribute(LazyHTML.query(preview, "[data-text*=scope]"), "data-text") == [
             "$scope + ' · ' + $filter"
           ]
  end

  test "read shows the request without restoring the removed copy", %{conn: conn} do
    conn = post_event(conn, ~p"/signals", "read", %{"draft" => "second-note", "server_tick" => 7})

    assert_patched_element(conn, "#signals-inspector")
    assert sse_body(conn) =~ "second-note"
    refute sse_body(conn) =~ "ephemeral"
    assert patched_signals(conn) == %{}
  end

  test "an empty string clears the bound draft and nil removes only its unbound copy", %{
    conn: conn
  } do
    signals = %{"draft" => "first-note", "ephemeral" => "saved"}

    clear = post_event(conn, ~p"/signals", "clear", signals)
    assert patched_signals(clear) == %{"draft" => ""}
    assert sse_body(clear) =~ "first-note"

    remove = post_event(conn, ~p"/signals", "remove", signals)
    assert patched_signals(remove) == %{"ephemeral" => nil}
    assert sse_body(remove) =~ "saved"
  end

  test "copy can recreate the unbound signal from a new draft", %{conn: conn} do
    conn =
      post_event(conn, ~p"/signals", "patch", %{"draft" => "second-note", "server_tick" => 7})

    assert patched_signals(conn) == %{"ephemeral" => "second-note", "server_tick" => 8}
  end

  test "GET /components binds the stage header and variant buttons to signals", %{conn: conn} do
    response = conn |> get(~p"/components") |> html_response(200)

    # Without these bindings the render counter, kind pill, and button
    # highlight are one-shot server renders that go stale after the first
    # component event.
    assert response =~ ~s[data-text="$render_count"]
    assert response =~ ~s[data-text="$component_kind"]
    assert response =~ ~s[$component_kind === &#39;profile&#39;]
  end

  test "GET /patch-lab binds the header, mode buttons, and target preview to signals", %{
    conn: conn
  } do
    response = conn |> get(~p"/patch-lab") |> html_response(200)

    assert response =~ ~s[data-text="$patch_count"]
    assert response =~ ~s[data-text="$selected_mode"]
    assert response =~ ~s[$selected_mode === &#39;outer&#39;]
    assert response =~ ~s[data-on:mouseenter="$hovered_mode = &#39;append&#39;"]
    assert response =~ ~s[data-on:mouseleave="$hovered_mode = ''"]
    assert response =~ ~s[includes($hovered_mode || $selected_mode)]
  end

  test "signals inspector snapshot does not re-embed itself", %{conn: conn} do
    conn =
      post_event(conn, ~p"/signals", "read", %{
        "server_tick" => 3,
        "last_read" => %{"previous" => "snapshot"}
      })

    # Round-tripping last_read inside itself nests one level per click.
    refute sse_body(conn) =~ "previous"
  end

  # /presence is not in demo_pages/0 — its marker is asserted by
  # presence_page_test.exs — but it is the largest page in the repo and the one
  # whose shell conversion carried the most risk, so the shell assertions run
  # against it too.
  test "demo pages still on the documentation shell render it", %{conn: conn} do
    things = DstarDemoWeb.Showcase.all()

    for path <- shell_pages() do
      response = conn |> recycle() |> get(path) |> html_response(200)
      document = LazyHTML.from_document(response)

      # Persistent sidebar: the showcase's own list, under its own names, so a
      # demo is called the same thing here as on the index.
      nav = LazyHTML.query(document, "nav[aria-label='Demos']")
      hrefs = nav |> LazyHTML.query("a") |> LazyHTML.attribute("href")
      expected = ["/showcase" | Enum.map(things, & &1.path)]
      # Rendered twice: in the sub-lg disclosure and in the sidebar.
      assert hrefs == expected ++ expected

      current = LazyHTML.query(nav, "a[aria-current='page']")
      assert current |> LazyHTML.attribute("href") |> Enum.uniq() == [path]
      assert LazyHTML.text(current) =~ DstarDemoWeb.Showcase.fetch!(path).title

      refute response =~ "Examples / Reference"
      refute response =~ ~s[href="/examples"]

      # The three documentation sections, and the jump links to them.
      assert response =~ ~s[id="demo"]
      assert response =~ ~s[id="how-it-works"]
      assert response =~ ~s[href="#demo"]
      assert response =~ ~s[href="#how-it-works"]
      assert response =~ "How it works"

      # Sub-lg nav is a disclosure, not a drawer — no JavaScript involved.
      assert response =~ "<details"
    end
  end

  test "demo pages on the X-ray layout show the demo, its wire and its handlers", %{conn: conn} do
    for {path, module, handler} <- [
          {~p"/search", "ActiveSearchPage", ~s|def handle_event(conn, "search", signals) do|},
          {~p"/streaming", "StreamingDashboardPage", "def handle_connect(conn, _params) do"}
        ] do
      response = conn |> recycle() |> get(path) |> html_response(200)
      document = LazyHTML.from_document(response)
      thing = DstarDemoWeb.Showcase.fetch!(path)

      assert document |> LazyHTML.query("h1") |> LazyHTML.text() == thing.title <> "."
      assert attribute(document, "#site-header a[aria-current='page']", "href") == ["/showcase"]

      # Three panes: the working thing, one wire log, and the server's code.
      assert Enum.count(LazyHTML.query(document, "#demo .xr-panes > .xr-pane")) == 3
      assert Enum.count(LazyHTML.query(document, "#demo [data-wire]")) == 1
      assert attribute(document, "#xr-log", "data-wire-nav") == [""]

      # The code is the page's own, read from its file: the router line, then
      # the handlers, each tagged so the wire tap can light it up.
      code = document |> LazyHTML.query("#demo .xr-code") |> LazyHTML.text()
      assert code =~ ~s|dstar "#{path}", #{module}|
      assert code =~ handler
      assert code =~ "read from the running file"
      refute code =~ "xray:"

      assert Enum.count(LazyHTML.query(document, "#demo .xr-code pre.hl[data-xr-fn] span")) > 0

      # Back to the index, and on to the next demo.
      assert "/showcase" in attribute(document, "nav.dm-next a", "href")
      assert DstarDemoWeb.Showcase.next(path).path in attribute(document, "nav.dm-next a", "href")

      # The old shell is gone from these pages.
      refute response =~ ~s[aria-label="Demos"]
      refute response =~ ~s[id="how-it-works"]
    end
  end

  test "the X-ray tells the wire tap which requests are the demo's", %{conn: conn} do
    search = conn |> get(~p"/search") |> html_response(200) |> LazyHTML.from_document()
    assert attribute(search, "#xr-log", "data-wire-events") == ["search"]
    assert attribute(search, "#xr-log", "data-wire-stream") == []

    assert attribute(search, ".xr-code [data-xr-fn]", "data-xr-fn") == [
             "template",
             "event:search"
           ]

    job = build_conn() |> get(~p"/streaming") |> html_response(200) |> LazyHTML.from_document()
    assert attribute(job, "#xr-log", "data-wire-stream") == [""]

    assert attribute(job, ".xr-code [data-xr-fn]", "data-xr-fn") ==
             ["template", "connect", "connect", "info", "info"]
  end

  test "every demo page renders its LiveView comparison", %{conn: conn} do
    for path <- all_pages() do
      response = conn |> recycle() |> get(path) |> html_response(200)

      assert response =~ ~s[id="comparison"], "#{path} renders no comparison section"

      if path in shell_pages() do
        assert response =~ ~s[href="#comparison"], "#{path} has no comparison jump link"
        assert response =~ "If this were LiveView"
      else
        assert response =~ "Where LiveView differs"
      end

      # The design spec requires the LiveView side be explicitly labelled
      # illustrative, since nothing compiles or runs it. The label lives on the
      # code pane's own caption.
      captions = response |> LazyHTML.from_document() |> LazyHTML.query("#comparison figcaption")

      assert LazyHTML.text(captions) =~ "illustrative",
             "#{path} does not label the LiveView side illustrative"
    end
  end

  # Comparison prose is written by hand in HEEx on the shell pages, and comes
  # from Snippets' notes on the X-ray pages. Either way a stray backtick or **
  # would show up literally rather than as markup. That is how the note bug
  # reached the final review gate.
  test "comparison prose shows no literal markup markers", %{conn: conn} do
    for path <- all_pages() do
      response = conn |> recycle() |> get(path) |> html_response(200)

      comparison =
        response
        |> LazyHTML.from_document()
        |> LazyHTML.query("#comparison")

      text = LazyHTML.text(comparison)

      refute text =~ "`", "#{path} shows a literal backtick in its comparison"
      refute text =~ "**", "#{path} shows literal bold markers in its comparison"
    end
  end

  test "a comparison labels the LiveView side as illustrative", %{conn: conn} do
    response = conn |> recycle() |> get(~p"/search") |> html_response(200)

    document = LazyHTML.from_document(response)
    captions = document |> LazyHTML.query("#comparison figcaption") |> LazyHTML.text()

    # The LiveView pane is captioned "illustrative", because nothing compiles or
    # runs it. The Dstar side is the server pane above, captioned with the real
    # file it was read from.
    assert captions =~ "illustrative"

    assert document |> LazyHTML.query(".xr-code-file") |> LazyHTML.text() =~
             "active_search_page.ex"

    # The X-ray page states where LiveView is the better tool, not only where
    # Dstar is: the conceding note is rendered, as prose.
    note = document |> LazyHTML.query("#comparison .dm-prose") |> LazyHTML.text()
    assert note =~ "LiveView needs less wiring here."
    assert note =~ "Dstar's one real advantage"

    # The LiveView snippet is displayed as highlighted source, so its bindings
    # appear as escaped text rather than as live attributes on this page.
    assert response =~ "phx-debounce"
    assert response =~ "&quot;240&quot;"
  end

  # /components is deliberately absent: its dropped eyebrow was
  # "Dstar.Component", which is also a substring of the page's first key point
  # ("ComponentStage is a Dstar.Component: UI plus handle_event/3."). That
  # sentence is real page content the next test asserts, so the string cannot
  # double as a tombstone for the eyebrow.
  #
  # /streaming is absent for the same reason: its eyebrow was "SSE stream", and
  # the page now shows its own handlers, whose comment says Dstar.Page.Plug
  # "opens the SSE stream".
  test "the dropped eyebrow no longer renders anywhere", %{conn: conn} do
    for {path, eyebrow} <- [
          {~p"/commands", "Form Data"},
          {~p"/search", "Signal search"},
          {~p"/patch-lab", "DOM patch modes"},
          {~p"/signals", "Inspector"},
          {~p"/scripts", "Client actions"}
        ] do
      response = conn |> recycle() |> get(path) |> html_response(200)
      refute response =~ eyebrow
    end
  end

  test "each page's facts survive as key points", %{conn: conn} do
    for {path, fact} <- [
          {~p"/commands", "novalidate keeps the browser from intercepting the demo."},
          {~p"/search", "data-bind keeps the query and segment on the client."},
          {~p"/streaming", "connect/1 posts to the page path and opens the stream."},
          {~p"/patch-lab", "outer replaces the target node."},
          {~p"/components", "ComponentStage is a Dstar.Component: UI plus handle_event/3."},
          {~p"/signals", "handle_event/3 receives the request signals already read."},
          {~p"/scripts", "execute_script/3 appends a script tag through a patch."},
          {~p"/auth", "Every Dstar request crosses the same Phoenix authentication pipeline."},
          {~p"/presence", "Phoenix Presence tracks each browser tab as a visitor."}
        ] do
      response = conn |> recycle() |> get(path) |> html_response(200)
      assert response =~ fact
    end
  end

  test "each page renders highlighted Dstar code", %{conn: conn} do
    for path <- all_pages() do
      document = conn |> recycle() |> get(path) |> html_response(200) |> LazyHTML.from_document()

      # Makeup emits token spans; the .hl wrapper carries our token colours. On
      # the shell that is the wiring snippet; on the X-ray, the server pane.
      selector = if path in shell_pages(), do: "figure.hl pre span", else: ".xr-code pre.hl span"
      assert Enum.count(LazyHTML.query(document, selector)) > 0, "#{path} highlights no code"
    end
  end

  test "auth page explains the single HTTP authentication gate and authorization seam", %{
    conn: conn
  } do
    response = conn |> get(~p"/auth") |> html_response(200)

    assert response =~ "Every Dstar request crosses the same Phoenix authentication pipeline."
    assert response =~ "GET /settings"
    assert response =~ "POST /settings/_event/:event"
    assert response =~ "POST /settings"
    assert response =~ "POST /ds/:module/:event"
    assert response =~ "pipe_through"
    assert response =~ "require_authenticated_user"
    assert response =~ "mount/2 runs only on GET"
    assert response =~ "authorize/2"
    assert response =~ "before SSE starts"
    assert response =~ "on_mount"
  end

  # Every demo. The two on the X-ray layout are named for the thing people
  # build; the rest keep their old headings until they are converted.
  defp demo_pages do
    [
      {~p"/commands", "Form data validation"},
      {~p"/search", "Search as you type."},
      {~p"/streaming", "A long job with progress."},
      {~p"/patch-lab", "morph lab"},
      {~p"/components", "Server-rendered components"},
      {~p"/signals", "Signal-native UI"},
      {~p"/scripts", "Script helpers"},
      {~p"/auth", "One authentication flow"}
    ]
  end

  defp all_pages, do: Enum.map(demo_pages(), &elem(&1, 0)) ++ [~p"/presence"]

  # The pages still on DemoComponents.demo_shell/1.
  defp shell_pages, do: all_pages() -- [~p"/search", ~p"/streaming"]

  defp attribute(document, selector, name) do
    document |> LazyHTML.query(selector) |> LazyHTML.attribute(name)
  end

  defp post_event(conn, page_path, event, signals) do
    post_json(conn, page_path <> "/_event/" <> event, signals)
  end

  defp post_form_event(conn, page_path, event, params) do
    conn = Plug.Test.init_test_session(conn, %{})
    csrf = Plug.CSRFProtection.get_csrf_token()

    post(conn, page_path <> "/_event/" <> event, Map.put(params, "_csrf_token", csrf))
  end

  defp post_json(conn, path, signals) do
    conn = Plug.Test.init_test_session(conn, %{})
    csrf = Plug.CSRFProtection.get_csrf_token()

    conn
    |> put_req_header("content-type", "application/json")
    |> post(path, Jason.encode!(Map.put(signals, "csrf", csrf)))
  end

  defp sse_body(conn) do
    assert conn.state == :chunked
    conn.resp_body
  end
end
