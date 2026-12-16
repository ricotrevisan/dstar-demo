# M2 — A cookbook for Phoenix developers

[Roadmap](../../ROADMAP.md) · [Publishing plan](../strategy/content-strategy.md)

A reader should be able to try an interaction, change one behaviour and prove
the change with a test. Keep the existing split: [Examples](../../lib/dstar_demo_web/pages/examples_page.ex)
answers “how do I build this?” and [Showcase](../../lib/dstar_demo_web/pages/showcase_page.ex)
answers “what happens if I try this?” Link between them rather than creating
a third catalogue.

## First five recipes

These routes already exist. The work is to make each one independently
teachable, not to rebuild it.

| Start with | Trace | Exercise for the reader |
| --- | --- | --- |
| [Active search](../../lib/dstar_demo_web/pages/active_search_page.ex) | Query signal → handler → results fragment | Enter a query with no matches, then clear it. |
| [Form validation](../../lib/dstar_demo_web/pages/commands_page.ex) | Invalid submission → feedback patch | Correct one field and verify the error clears. |
| [Server components](../../lib/dstar_demo_web/pages/server_components_page.ex) | Component action → targeted update | Add a second instance and verify the first stays unchanged. |
| [Streaming](../../lib/dstar_demo_web/pages/streaming_dashboard_page.ex) | Subscription → server event → patch | Reconnect and check that updates are not duplicated. |
| [Live collections](../../lib/dstar_demo_web/pages/live_collections_page.ex) | Database change → refreshed view | Edit an item so it no longer matches a filter. |

## First contribution: active search

1. [Run the app](../../README.md) and visit [active search](https://dstar.nocode-to-knowcode.com/search)
   or its local equivalent. Follow the route in the [router](../../lib/dstar_demo_web/router.ex).
2. Follow `#search-query` through the 240 ms debounce to the `search` event.
   Annotate a real request and the `#search-results` patch. Explain why the
   response must not overwrite text typed while the request was in flight.
   Remove credentials and tokens. Link the handler and matching test.
3. Show how to change the empty state. Cover matching, no matches and clearing
   in the [page tests](../../test/dstar_demo_web/pages_test.exs). Check that
   displayed snippets stay aligned with the [source](../../test/dstar_demo_web/snippet_drift_test.exs).
4. Ask a new reader to make the change without consulting another tutorial.
   Use their first unanswered question to improve the next four recipes.

## A recipe is ready when

- It names prerequisites, including any database, and links to a working demo,
  complete Elixir and HEEx, and a runnable test. A clean checkout is enough.
- It distinguishes local signals from server state, shows the request and
  patch target, and says when the connection closes. Keep validation and
  the normal Phoenix browser pipeline in the example.
- It includes a failure or recovery case. Test server behaviour with the
  existing Dstar helpers. Use [PhoenixTestDatastar](https://hexdocs.pm/phoenix_test_datastar)
  for a separate feature-test walkthrough; identify anything that needs a real browser.
- It credits the original [Datastar example](https://data-star.dev/examples)
  when adapting one and links to a LiveView equivalent when that clarifies a trade-off.

## Next candidates

Start with click-to-edit, dependent selects, bulk updates, infinite scroll,
lazy loading, a progress bar, optimistic rollback and a cart. Then try a
PubSub counter, presence, an Oban job monitor, telemetry, notifications,
streamed text and a multi-tab recovery exercise. Keep a minimal Plug/Bandit
example separate so it demonstrates the functional core without page dependencies.

**Open question:** does an annotated request teach as much as a live inspector?
Try the cheaper annotation first. A useful first article is “Does active search
need a persistent connection?”
