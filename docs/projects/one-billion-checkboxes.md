# M3 — One Billion Checkboxes

[Roadmap](../../ROADMAP.md) · [Next release: One Billion Beats](one-billion-beats.md)

**First milestone of [One Billion Beats](https://github.com/ricotrevisan/one-billion-beats).**
Open a room without signing in, tick a box and send the link to a friend.
They can change the same grid. A curious developer can inspect the request,
the room event and the patch that reached the other browser.

## Local prototype

In the separate `one-billion-beats` checkout, run `mix setup` and
`mix phx.server`, then open [room 42](http://127.0.0.1:4042/rooms/42).
Run `mix check` for domain and HTTP/SSE tests. `bash test/browser.sh`
exercises three tabs against a fresh local server. The current version adds local audio and a LiveView switch. One writer
persists checked patterns under `data/`. Use `MIX_ENV=test mix run bench/http.exs`
for a disposable 16-viewer HTTP/SSE run. It is not a LiveView comparison.
The [matched comparison](https://github.com/ricotrevisan/one-billion-beats/blob/main/docs/matched-benchmark.md) is separate. [Play the hosted version](https://beats.nocode-to-knowcode.com/rooms/42).

## First working example

Open `/rooms/42` in tabs A and B and `/rooms/43` in C. In A, set the first
box. B should reflect the change without refreshing. C should receive no room
42 updates. Disconnect B, clear the box in A, then reconnect B. Both tabs
must show the current state, even if nobody clicks again.

Start with that test, one Phoenix node and an in-memory store. Do not build
a billion DOM nodes or start a process for every possible room.

## Proposed room contract

- Use rooms 1 through 7,812,500, each with eight rows and sixteen columns.
  Within a room, use zero-based row and step indices. The cell offset is
  `16 * row + step`. Global ID `128 * (room - 1) + offset + 1` runs from
  1 to 1,000,000,000. Test IDs 1, 128, 129 and the last ID in both directions.
- Read a snapshot containing the room ID, revision and 128 bits. Untouched
  rooms read as all zeroes. Allocate storage on the first actual change.
- Send **set cell to true/false**, not “flip”. Serialize accepted writes per
  room. The last accepted value wins. Repeating the current value changes
  nothing. On a stale write, refresh rather than blindly retrying an old edit.
- Give each change a new revision. Publish the room, revision, offset and
  resulting value on a room-specific Phoenix.PubSub topic. Neither HTML nor
  transport details belong in the domain event.

## Following a click

1. Render the grid with stable cell IDs. A Dstar event handler accepts a
   POST through the Phoenix browser pipeline. Validate the room, offset,
   value and expected revision. Keep CSRF protection and bound edit rates.
2. The room owner updates the state and broadcasts. Acknowledge the request;
   use the room stream for authoritative changes, including the sender's.
   Reconcile rejected edits with the latest snapshot.
3. On each stream connection, subscribe **before** reading a fresh snapshot.
   Patch that snapshot, ignore already covered revisions, then patch changed
   cells. On a revision gap, resnapshot. An owner restart must invalidate
   old subscriptions or force a fresh snapshot even if the revision resets.
4. Bound the work for slow subscribers. Prefer a fresh snapshot over an
   unbounded backlog. Leave the old topic when changing rooms.

## Release checks

- [ ] The three-tab scenario passes. Late joins, stale edits and two writers
  targeting the same cell converge on the authoritative snapshot.
- [ ] Invalid IDs and values never mutate a room. Keyboard and touch users
  can identify and change a cell, including on a 320px-wide phone.
- [ ] Room links, previous/next navigation and a random room work. Show the
  room's checked count and connection state, not invented global activity.
- [ ] Decide and publish the retention policy before launch. Test owner
  failure and deploy recovery against it. If state is ephemeral, say so
  before people share a room. Preserve shared patterns before adding music.
- [x] Publish [source and a local run guide](https://github.com/ricotrevisan/one-billion-beats) and the [load-test conditions](https://github.com/ricotrevisan/one-billion-beats/blob/main/docs/http-benchmark.md).

## Experiments and follow-ups

A billion packed bits require 125,000,000 bytes. That is **not** a BEAM memory
estimate. Compare a sparse ETS table with packed chunks at several occupancy
levels. Record memory, update cost and room count. For a busy room, compare
per-cell patches, pre-rendered patches and batched snapshots. Measure latency
and queue growth before adding partitions or multiple nodes.

Use the results for “What does a billion-bit application cost?” Defer the
world map, exact global counts and popular-room discovery until the basic
room remains responsive under load.
