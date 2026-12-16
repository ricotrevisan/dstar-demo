# Why build a drum machine?

[Roadmap](../../ROADMAP.md) · [Positioning](positioning.md)

A visitor checks a box. A friend sees it light up and hears a snare on the
next pass. A Phoenix developer can follow that edit from HEEx to the Elixir
handler, across PubSub and back to the second browser.

That gives us two tests for the project: would someone share the room without
knowing what Dstar is? Could a developer reuse the pattern after reading the
source? The music earns the first visit. The examples should earn the second.

## Three ways in

| Visitor | First experience | What they should be able to do next |
| --- | --- | --- |
| Phoenix developer evaluating Dstar | Follow a click in the [inbox](https://dstar.nocode-to-knowcode.com/) | Decide whether a request is enough or a stream is useful |
| Datastar developer learning Elixir | Run a [recipe](../projects/cookbook.md) | Adapt the handler and verify it with a test |
| Someone invited to play | Join a [shared loop](../projects/one-billion-beats.md) without signing up | Change a note, share the result and optionally inspect the code |

## Where the work belongs

| Home | Responsibility |
| --- | --- |
| [dstar](https://github.com/ricotrevisan/dstar) | Reusable Plug helpers, optional page layer, public API and package docs |
| [dstar-demo](../../README.md) | Learning site, cookbook, inbox comparison, benchmarks and this roadmap |
| [PhoenixTestDatastar](https://hexdocs.pm/phoenix_test_datastar) | PhoenixTest driver and testing documentation |
| [one-billion-beats](https://github.com/ricotrevisan/one-billion-beats) | A separately deployable Phoenix app, room engine, both frontends, audio and operating notes |

Release the [checkbox grid](../projects/one-billion-checkboxes.md) from the
flagship repository first. Keep its room URLs and state when adding sound.
Keep detailed implementation plans with the code they change. Link to the
working source from here rather than maintaining another copy.

## What to leave out

A music library, accounts and a general-purpose collaboration framework would
all delay the first shared edit. Keep them out of the initial releases. If a
room needs a supervisor or persistence, that belongs in the application. Only
move a pattern into Dstar once other applications need it too.

[LiveBeats](https://github.com/fly-apps/live_beats) is the inspiration for
teaching through a complete application. Our focus is composing a pattern
together and seeing how two Phoenix interfaces deliver the same edit.
