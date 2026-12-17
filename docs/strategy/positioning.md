# When would you choose Dstar?

[Roadmap](../../ROADMAP.md) · [Comparison protocol](../projects/liveview-comparison.md)

**Dstar lets a Phoenix page respond to ordinary HTTP requests with HTML
patches. Open a stream when changes need to arrive without a click.**

Start with [active search](https://dstar.nocode-to-knowcode.com/search).
A query needs a response. It does not need to keep a connection open waiting
for the next query. Now consider a shared drum pattern: another musician can
edit it while you do nothing. That page needs a way to receive updates.

## Explain the choice in terms of the work

| Question | Dstar | Phoenix LiveView |
| --- | --- | --- |
| Where does a click go? | In these examples, a request runs through the browser pipeline to a handler. | A connected view receives an event, normally over a WebSocket. |
| Who remembers the UI? | Choose browser signals, request inputs, application state or state held during a stream. | The connected LiveView process maintains assigns across events. |
| How does another user’s edit arrive? | A long-lived server-sent events (SSE) response can deliver HTML or signal patches. | A subscribed LiveView can change assigns and send a rendered diff. |
| What does the author manage? | Choose patch targets, when to subscribe and how to recover state. | Model the view lifecycle and assigns; LiveView tracks template changes. |

Prefer a request-driven Dstar example for a small enhancement to an existing
controller page. Consider LiveView first for a workflow with substantial
per-user state already modelled in assigns. For a shared room, build both
against the same domain and compare the code as well as the measurements.

## Claims to check before publishing

- Say **no persistent connection between clicks** only for a page without a
  live subscription. An SSE stream consumes resources. An SSE-formatted
  response to one click need not stay open.
- Distinguish the Plug-based [functional core](https://hexdocs.pm/dstar/Dstar.html)
  from Dstar pages. The page layer uses Phoenix and LiveView dependencies for
  rendering; it does not run a connected LiveView for each page.
- Name the workload, versions and measurement boundary. A smaller click reply
  may leave work on a separate stream. A LiveView diff may be smaller than an
  HTML patch. Show both paths and report advantages on either side.
- Credit Phoenix, PubSub, OTP and the browser for their respective roles.
  Shared storage and precise audio scheduling are not Dstar features.
