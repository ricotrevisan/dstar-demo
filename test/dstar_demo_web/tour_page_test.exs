defmodule DstarDemoWeb.TourPageTest do
  # DstarDemo.Inbox is one shared, named process.
  use DstarDemoWeb.ConnCase, async: false

  import Dstar.Test

  alias DstarDemo.Inbox

  setup do
    Inbox.reset()
    :ok
  end

  test "GET /tour renders four pressable sentences, the inbox and its handlers", %{conn: conn} do
    document = conn |> get(~p"/tour") |> html_response(200) |> LazyHTML.from_document()

    for {n, event} <- [{1, "click"}, {2, "html"}, {3, "land"}] do
      word = LazyHTML.query(document, "#s#{n} h2 button#s#{n}-word")
      assert [action] = LazyHTML.attribute(word, "data-on:click")
      assert action =~ "/_event/#{event}"
    end

    # Sentence 4's word opens the page's plain stream; the inbox opens its own.
    [live] = document |> LazyHTML.query("#s4-word") |> LazyHTML.attribute("data-on:click")
    assert live =~ "{retryMaxCount: Infinity}"
    refute live =~ "stream=inbox"

    [inbox] =
      document |> LazyHTML.query("#xr-live") |> LazyHTML.attribute("data-on-intersect__once")

    assert inbox =~ ~s|"?stream=inbox"|

    assert document |> LazyHTML.query("#xr-list li") |> Enum.count() == length(Inbox.list())

    # The server pane shows this page's own inbox handlers, read from its source.
    code = document |> LazyHTML.query(".xr-code") |> LazyHTML.text()
    assert code =~ ~s|dstar "/tour", TourPage|
    assert code =~ ~s|def handle_connect(conn, %{"stream" => "inbox"}) do|
    assert code =~ "defp patch_inbox(conn) do"
    refute code =~ "hangup"

    # The wire tap is told which requests are the inbox's.
    log = LazyHTML.query(document, "#xr-log")
    assert LazyHTML.attribute(log, "data-stream") == ["inbox"]
    assert LazyHTML.attribute(log, "data-events") == ["read read_all later hangup"]
  end

  test "an all-read inbox is reseeded, so the page never opens on a dead one", %{conn: conn} do
    Inbox.mark_all_read()
    assert Inbox.unread_count() == 0

    conn |> get(~p"/tour") |> html_response(200)
    assert Inbox.unread_count() > 0
  end

  test "sentence 2 renders the visitor's text, escaped, and shows the frame it sent", %{
    conn: conn
  } do
    conn = event(conn, "html", %{say: "<b>hi</b>", asked: 0})

    assert_patched_signals(conn, %{"asked" => 1})
    assert_patched_element(conn, "#s2-answer")
    assert_patched_element(conn, "#s2-frame")
    assert conn.resp_body =~ "&lt;b&gt;hi&lt;/b&gt; at"
    refute conn.resp_body =~ "<b>hi</b>"
  end

  test "sentence 3 patches five places from one handler", %{conn: conn} do
    conn = event(conn, "land", %{landed: 0})

    for id <- ~w(#s3-badge #s3-side #s3-rows #s3-toast #st-bar-note) do
      assert_patched_element(conn, id)
    end
  end

  test "marking a message read patches the badge and the list", %{conn: conn} do
    [first | _] = Enum.reject(Inbox.list(), & &1.read)
    unread = Inbox.unread_count()

    conn = event(conn, "read:#{first.id}")

    assert_patched_element(conn, "#xr-badge")
    assert_patched_element(conn, "#xr-list")
    assert Inbox.unread_count() == unread - 1

    # A malformed id changes nothing and still answers.
    conn = event(build_conn(), "read:nope")
    assert conn.status == 200
    assert Inbox.unread_count() == unread - 1
  end

  defp event(conn, name, signals \\ %{}) do
    conn = Plug.Test.init_test_session(conn, %{})
    csrf = Plug.CSRFProtection.get_csrf_token()

    conn
    |> put_req_header("content-type", "application/json")
    |> post("/tour/_event/" <> name, Jason.encode!(Map.put(signals, :csrf, csrf)))
  end
end
