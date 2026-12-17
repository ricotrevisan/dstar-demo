# Dstar demo roadmap

Help a Phoenix developer try Dstar, inspect a real interaction and decide
whether to use it. [One Billion Beats](https://github.com/ricotrevisan/one-billion-beats) turns a shared checkbox grid into
a collaborative drum machine. **One application, two milestones.**

[Vision and repository boundaries](docs/strategy/vision.md) ·
[How we compare with LiveView](docs/strategy/positioning.md) ·
[Publishing plan](docs/strategy/content-strategy.md) ·
[How we measure adoption](docs/strategy/success-metrics.md)

## Where to start

- **Trying Dstar?** [Run the demo](README.md) or [try active search](https://dstar.nocode-to-knowcode.com/search).
- **Contributing a small change?** Bring active search up to the [cookbook standard](docs/projects/cookbook.md) first.
- **Testing the flagship?** Open room 42 in [Dstar](https://beats.nocode-to-knowcode.com/rooms/42) and [LiveView](https://beats.nocode-to-knowcode.com/rooms/42?view=live), or [run it locally](docs/projects/one-billion-checkboxes.md#local-prototype).

Checked items exist today. For each new check, link the implementation, test
or published result in the same change. M1–M2 and M3 can proceed in parallel.
M4 builds on M3; M5 needs the shared room contract, not a finished instrument.

## M1 — Make the first example easy to find

- [x] Explain the same inbox [on the home page](https://dstar.nocode-to-knowcode.com/) and let visitors [break it in the lab](https://dstar.nocode-to-knowcode.com/explained/lab).
- [ ] Link the live examples, lab and testing guide from the library README and HexDocs. Link back to the relevant API from each demo.
- [ ] Ask a new Phoenix developer to find a working interaction and its handler from the package page in under five minutes. Record where they hesitate.

## M2 — Teach with a [cookbook](docs/projects/cookbook.md)

- [x] List every demo in [one showcase](lib/dstar_demo_web/pages/showcase_page.ex), named for [what people build](lib/dstar_demo_web/showcase.ex).
- [ ] Move every demo to the [layout that shows its wire and handlers](lib/dstar_demo_web/components/xray_components.ex). Search and the long job are done.
- [ ] Publish five recipes with runnable code, a test and a trace of one interaction.
- [ ] Add a Plug-only example and a browserless feature-test walkthrough.

## M3 — Release [One Billion Checkboxes](docs/projects/one-billion-checkboxes.md)

- [x] Publish the [flagship source](https://github.com/ricotrevisan/one-billion-beats). The [browser check](https://github.com/ricotrevisan/one-billion-beats/blob/main/test/browser.sh) verifies shared editing and room isolation.
- [x] Cover boundary IDs, concurrent edits, reconnects and restart behaviour with [domain tests](https://github.com/ricotrevisan/one-billion-beats/blob/main/test/rooms_test.exs) and [HTTP/SSE tests](https://github.com/ricotrevisan/one-billion-beats/blob/main/test/http_test.exs).
- [x] Publish [write and storage limits](https://github.com/ricotrevisan/one-billion-beats/blob/main/docs/storage.md), a [slow subscriber and proxy check](https://github.com/ricotrevisan/one-billion-beats/blob/main/docs/proxy-check.md) and [hot and distributed room measurements](https://github.com/ricotrevisan/one-billion-beats/blob/main/docs/http-benchmark.md).
- [x] Launch [One Billion Beats](https://beats.nocode-to-knowcode.com/rooms/42). The production check added a note via Dstar, cleared it via LiveView and rejoined the room with the original pattern.

## M4 — Turn the grid into [One Billion Beats](docs/projects/one-billion-beats.md)

- [x] Play existing patterns locally. The [player](https://github.com/ricotrevisan/one-billion-beats/blob/main/priv/static/audio.mjs) schedules eight voices; [tests](https://github.com/ricotrevisan/one-billion-beats/blob/main/test/audio.test.mjs) check timing and cleanup.
- [ ] Verify a phone and a desktop can edit the same loop via a shared link.
- [x] Link the live instrument to [the Elixir handlers](https://beats.nocode-to-knowcode.com/source) from **Inspect this room**.
- [ ] Publish a short recording.

## M5 — [Compare LiveView and Dstar](docs/projects/liveview-comparison.md)

- [x] Provide a [reproducible inbox benchmark](bench/README.md) and [recorded runs](bench/results/).
- [x] Let a LiveView tab and a Dstar tab edit the same room. Open **Inspect this room** in [the live room](https://beats.nocode-to-knowcode.com/rooms/42) for the event log and source.
- [x] Publish [matched workloads, results and limitations](https://github.com/ricotrevisan/one-billion-beats/blob/main/docs/matched-benchmark.md), [raw samples](https://github.com/ricotrevisan/one-billion-beats/blob/main/docs/matched-sparse.jsonl) and an [invitation to rerun and review](https://github.com/ricotrevisan/one-billion-beats#help-check-the-comparison). Optimised LiveView won on latency in the recorded local run. Dstar sent fewer application bytes, excluding HTTP headers.
- [ ] Later: compare streaming compression and encoding identical patches once per broadcast. Keep these experiments separate from the published baseline.

## M6 — Share the work

- [ ] Publish a technical walkthrough with each playable release using the [publishing plan](docs/strategy/content-strategy.md).
- [ ] Run a live audience session with a QR code and a recorded fallback. Publish what worked and what broke.
- [ ] Submit a conference talk with a reproducible example and the comparison results.

## M7 — Help others ship

- [ ] Collect setup problems from first-time users. Turn the most common one into a tested guide or starter app before considering an installer.
- [ ] Document how to contribute a recipe and invite a contributor to try it.
- [ ] Review [adoption evidence](docs/strategy/success-metrics.md) and use it to select the next recipes and fixes.
