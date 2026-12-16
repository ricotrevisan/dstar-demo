# M5 — Same room, two Phoenix interfaces

[Roadmap](../../ROADMAP.md) · [Positioning](../strategy/positioning.md) · [Room contract](one-billion-checkboxes.md)

Can a LiveView user and a Dstar user write a drum loop together? Make that
work before comparing performance. The comparison should help a developer
choose an approach, even when the answer is LiveView.

## What exists today

[One Billion Beats](https://github.com/ricotrevisan/one-billion-beats) now supports both interfaces. The
[matched report](https://github.com/ricotrevisan/one-billion-beats/blob/main/docs/matched-benchmark.md) includes the
initial result and the HEEx change that reversed it. The optimised LiveView
implementation delivered updates sooner on loopback. Dstar had fewer application
payload bytes, not necessarily fewer wire bytes. The remaining workload ideas
below are proposals, not claims about production.

The [inbox benchmark](../../bench/README.md) has a separate server and load
generator, seeded interactions, repeated runs and [published results](../../bench/results/).
Start with its README and run `cd bench && ./run.sh` from this repository.
Inspect the [LiveView](../../bench/lib/explainer_bench_web/inbox_live.ex) and
[Dstar](../../bench/lib/explainer_bench_web/inbox_page.ex) implementations.
The [interactive lab](https://dstar.nocode-to-knowcode.com/explained/lab) is a
way to explore behaviour, not a load test.

The inbox measures simulated clients on loopback, HTTP/1.1 without TLS, and
opens a new TCP connection for Dstar clicks. Its results are not browser
render times or evidence of how many musicians the flagship can support.
Keep its historical results separate from the new room runs.

## Build the comparison in the flagship

Use the same domain, PubSub events, initial room, validation rules, persistence,
visible controls and audio module. Let each implementation use idiomatic
rendering. Do not force either one to emulate the other's wire format.

- **Dstar:** send an HTTP edit and receive authoritative updates over SSE.
- **LiveView:** handle the event in the connected view and render changes
  from the same room events. Avoid applying the sender's edit twice.
- **Switch:** preserve the room ID while changing the interface. A full page
  reload is acceptable. Explain that local playback may need another gesture.
- **Inspect:** show transport, room revision, edit acknowledgement, subsequent
  update and links to both handlers. Label the measurement source. Omit values
  a browser cannot observe; never substitute estimates for measured bytes.

## Proposed experiment

| Workload | What to check |
| --- | --- |
| Idle connected viewers | Memory after warm-up, process count and server CPU per open tab |
| One editor, many spectators | Sender acknowledgement versus time for all subscribers to receive the revision |
| Many writers in one room | Accepted and rejected writes, queue growth, latency distribution and convergence |
| Same population spread over rooms | Cost per edit and absence of updates in unrelated rooms |
| Disconnect and reconnect | Time to the correct snapshot, missing updates, duplicate subscriptions and CPU |

Reuse the inbox runner's separation of client and server where practical.
Run each interface separately with identical seeds, edit rates and room
populations. Use a mixed room for interoperability, not for attributing CPU
to one frontend. Request-only Dstar is a useful inbox baseline, **not** a
substitute for live collaboration.

Fix the versions, machine, network, compression, connection reuse and instrumentation
for each run. Warm up, alternate order and repeat at least three times. Publish
parameters, raw runs, failures and median results. Report tail latency with
sample counts. Count the edit request, reply and resulting pushes separately,
then give totals at a stated measurement boundary. Distinguish bytes received
from DOM updates and audible playback. Verify final revisions and patterns;
a missing update is a failure, not a fast response.

## Ready to publish when

- [ ] Both directions of the mixed-room edit pass, including reconnect and
  a switch after another user edits. Both end on the same pattern.
- [ ] A reader can follow one real, redacted edit trace and rerun the workload
  from a clean checkout without needing the public service.
- [ ] The report explains important differences in implementation, versions
  and transport. A LiveView practitioner has been invited to review it.
- [ ] The conclusion names a workload where each approach is a good fit and
  identifies what the data cannot answer. Link corrections and external reruns.

**Follow-up:** does browser connection reuse change the result relative to
the inbox runner? Test it separately. Use the results in “Where would we
choose LiveView instead?” rather than presenting a universal winner.
