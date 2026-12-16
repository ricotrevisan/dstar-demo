# Publish one interaction at a time

[Roadmap](../../ROADMAP.md) · [How we measure adoption](success-metrics.md)

Each article should answer a question a developer could ask without knowing
Dstar exists. Start with a working link or a short recording, trace the
smallest relevant piece of code, then give the reader an experiment to run.

## Editorial calendar

Publish when the evidence is ready. These are pitches, not announcements.

| Trigger | Working title | What readers can verify |
| --- | --- | --- |
| Inbox and lab | What happens when you click a button in Phoenix? | Compare the two inbox flows, then disconnect a tab. |
| First [recipe](../projects/cookbook.md) | Does active search need a persistent connection? | Type, inspect the request and find the patch target. |
| Tested form | Testing Datastar interactions without a browser | Run a failing validation case, fix the input and rerun it. |
| Inbox rerun | How many tabs did we actually measure? | Repeat the [benchmark](../../bench/README.md) and identify a limitation. |
| Grid storage experiment | A billion bits fit in 125 MB. What does the application cost? | Compare packed bits with measured process, table and index overhead. |
| Checkbox release | What happens when everyone edits room 42? | Reproduce a concurrent edit and a reconnect. |
| Instrument release | Who keeps time in a collaborative drum machine? | Keep playing locally while network updates pause. |
| Matched room comparison | Where would we choose LiveView instead? | Inspect both handlers and rerun the same workload. |
| Audience session | What broke when the audience joined? | Follow a real failure from observation to regression test, or report the limits of the trial. |

## Give each release a different invitation

1. **Checkboxes:** invite people to open two tabs, check a box and try to
   make the tabs disagree. Ask ElixirForum for feedback on recovery and the
   Datastar community for feedback on the patch strategy.
2. **Beats:** share a room with a simple kick pattern. Ask the next player
   to add a snare. Record a captioned, one-minute walkthrough that shows two
   devices, the edit and the handler. Link to the source from the room.
3. **Comparison:** invite a LiveView practitioner to improve that version
   before publishing. Include raw results, corrections and a rerun guide.

Submit a useful walkthrough to Elixir Weekly. Use a short clip for social
channels and a playable, no-login link for Show HN. Link back to one canonical
article instead of posting identical announcements across communities.
Credit the examples that inspired each piece and check licences before reusing code.

## Talk: One Billion Beats — two ways to share a drum loop in Phoenix

Show a QR code and a short URL. Ask half the room to add kicks and the rest
to add snares. Trace one change through Dstar, then make the next change
from LiveView. Disconnect, rejoin and show how both recover. Rehearse with
sound off and keep a local recording in case the venue network fails.
