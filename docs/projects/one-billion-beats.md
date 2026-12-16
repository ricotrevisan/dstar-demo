# M4 — One Billion Beats

[Roadmap](../../ROADMAP.md) · [Room contract](one-billion-checkboxes.md) · [Two frontends](liveview-comparison.md)

**[Play room 42](https://beats.nocode-to-knowcode.com/rooms/42)** or join it [with LiveView](https://beats.nocode-to-knowcode.com/rooms/42?view=live). Press Play.
Each row becomes an instrument. Each checked box plays that instrument when
the playhead reaches its column. A friend can add a snare without stopping
your loop. No signup, music upload or server-side audio mixing.

## First playable loop

1. Reuse the checkbox URL and all 128 bits. Label the eight rows with a
   fixed instrument set. Group the sixteen steps into four beats.
2. Start at 120 BPM with four sixteenth notes per beat. Each step lasts
   125 ms and a full bar lasts two seconds. Try a kick on steps 1, 5, 9
   and 13 and a snare on 5 and 13 (labels are one-based).
3. Start audio only on an explicit user gesture. Provide local play, stop,
   mute and volume controls. Share the room URL, never another user's volume
   or playback state. A shared URL points to a mutable pattern, not a recording.
4. Keep the silent grid usable without audio. Offer a clear retry if the
   browser suspends playback. Use labelled cells, visible keyboard focus and
   a playhead that does not rely on colour alone. On small screens let users
   move through groups of steps without shrinking the targets.

## Where the clock lives

| Owner | Responsibility |
| --- | --- |
| Elixir room | Authoritative pattern, revision, retention and edit ordering from M3 |
| Dstar page | Initial HEEx, edit requests, room subscription, note patches and reconnect feedback |
| Browser audio module | Local pattern mirror, Web Audio scheduling, gain and cleanup |
| Browser display | Show the current step from the audio clock, independently of network latency |

Both frontends share [one browser audio module](https://github.com/ricotrevisan/one-billion-beats/blob/main/priv/static/audio.mjs).
It reads the committed grid as each note is scheduled. Keep it alive
across cell patches. Schedule a short distance ahead on the audio clock;
a late edit affects the next unscheduled occurrence. Stop and release old
sources on room changes. Avoid a server round trip for every beat.

The first release shares **the score, not the playhead**. Two devices may
start at different points in the bar. Measure drift and decide whether a
shared start time is worth the extra complexity before promising sync.

## Release checks

- [ ] Test the step mapping, wraparound and edits on both sides of the
  scheduling boundary with a controllable clock. Verify sound on real devices.
- [ ] A phone and desktop can edit the same pattern. Stopping one player
  does not affect the other. Opening an old checkbox link preserves its notes.
- [ ] An unchanged loop generates no per-step network events. Editing does
  not restart the clock. Repeated play/stop and navigation leave no extra loops.
- [ ] During a disconnect, mark the pattern stale and disable shared edits.
  Reconnect to a snapshot without starting a second audio scheduler.
- [ ] Link a note to its handler, document sound sources and licences, and
  record a short two-device session with captions.

## After the first performance

Try forking a pattern into an independent room, finding recently active
rooms, presence and an activity map. Would shared tempo help more than a
synchronised start? Ask players before adding either.

For the article “Who keeps time in a collaborative drum machine?”, show what
keeps working when the network pauses. Acknowledge [LiveBeats](https://github.com/fly-apps/live_beats),
[Gems](https://github.com/nbw/gems) and [Loops with Friends](https://github.com/jeffcole/loops_with_friends)
as prior work on music and collaboration in Elixir.
