# Dstar demo roadmap

Help a Phoenix developer try Dstar, inspect a real interaction and decide
whether to use it. The flagship prototype turns a shared checkbox grid into
a collaborative drum machine. **One application, two milestones.**

[Vision and repository boundaries](docs/strategy/vision.md) ·
[How we compare with LiveView](docs/strategy/positioning.md) ·
[Publishing plan](docs/strategy/content-strategy.md) ·
[How we measure adoption](docs/strategy/success-metrics.md)

## Where to start

- **Trying Dstar?** [Run the demo](README.md) or [try active search](https://dstar.nocode-to-knowcode.com/search).
- **Contributing a small change?** Bring active search up to the [cookbook standard](docs/projects/cookbook.md) first.
- **Testing the flagship?** Compare two tabs in room 42 using the [local run guide](docs/projects/one-billion-checkboxes.md#local-prototype).

Checked items exist today. For each new check, link the implementation, test
or published result in the same change. M1–M2 and M3 can proceed in parallel.
M4 builds on M3; M5 needs the shared room contract, not a finished instrument.

## M1 — Make the first example easy to find

- [x] Explain the same inbox [on the home page](https://dstar.nocode-to-knowcode.com/) and let visitors [break it in the lab](https://dstar.nocode-to-knowcode.com/explained/lab).
- [ ] Link the live examples, lab and testing guide from the library README and HexDocs. Link back to the relevant API from each demo.
- [ ] Ask a new Phoenix developer to find a working interaction and its handler from the package page in under five minutes. Record where they hesitate.

## M2 — Teach with a [cookbook](docs/projects/cookbook.md)

- [x] Separate [interactive demos](lib/dstar_demo_web/pages/showcase_page.ex) from [copyable patterns](lib/dstar_demo_web/pages/examples_page.ex).
- [ ] Publish five recipes with runnable code, a test and a trace of one interaction.
- [ ] Add a Plug-only example and a browserless feature-test walkthrough.

## M3 — Release [One Billion Checkboxes](docs/projects/one-billion-checkboxes.md)

- [x] Create the local `one-billion-beats` prototype. Its `test/browser.sh` verifies two-tab editing and room isolation. See the [local run guide](docs/projects/one-billion-checkboxes.md#local-prototype).
- [x] Cover boundary IDs, concurrent edits, reconnects and restart behaviour in `test/rooms_test.exs` and `test/http_test.exs` in the flagship repository.
- [ ] Publish the playable grid, source and measurements for sparse rooms and one busy room.

## M4 — Turn the grid into [One Billion Beats](docs/projects/one-billion-beats.md)

- [x] Play existing patterns locally. The flagship’s `priv/static/audio.mjs` schedules eight voices; `test/audio.test.mjs` checks timing and cleanup.
- [ ] Verify a phone and a desktop can edit the same loop via a shared link.
- [ ] Publish the instrument with a short recording and a route from a note to its source.

## M5 — [Compare LiveView and Dstar](docs/projects/liveview-comparison.md)

- [x] Provide a [reproducible inbox benchmark](bench/README.md) and [recorded runs](bench/results/).
- [x] Let a LiveView tab and a Dstar tab edit the same room. Open **Inspect this room** in the [local prototype](docs/projects/one-billion-checkboxes.md#local-prototype) for the event log and source.
- [ ] Publish matched room workloads, raw results and limitations. Invite independent reruns and LiveView review.

## M6 — Share the work

- [ ] Publish a technical walkthrough with each playable release using the [publishing plan](docs/strategy/content-strategy.md).
- [ ] Run a live audience session with a QR code and a recorded fallback. Publish what worked and what broke.
- [ ] Submit a conference talk with a reproducible example and the comparison results.

## M7 — Help others ship

- [ ] Collect setup problems from first-time users. Turn the most common one into a tested guide or starter app before considering an installer.
- [ ] Document how to contribute a recipe and invite a contributor to try it.
- [ ] Review [adoption evidence](docs/strategy/success-metrics.md) and use it to select the next recipes and fixes.
