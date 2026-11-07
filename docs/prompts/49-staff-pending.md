# Brief 49: a STAFF panel button shows when it's waiting on the server

The user, 2026-11-06: "in the staff menu buttons where I assume it requires a service ACK because server state is modified, add a flashing animation over a button that is in the pending state (such as changing music, changing time, changing dj set animation)".

The panel's buttons send a one-way request on SkySync's Request RemoteEvent (`ui.ask`), and the panel updates when the server's new state comes back on attributes. There is no separate acknowledgement: pending runs from the press until that state changes.

## The user's answers (2026-11-06)

1. **Which buttons:** "All that change a state" (the rec): time, rain, drones, music (track, skip, pause), crowd, event, lights and visit, in the stadium and venue rows as well. Banner and teleport are left out: a teleport moves only the presser and the banner is a text send, so neither has a state to wait for.
2. **"DJ set animation":** "LIGHTS row". That row is what the user meant by it, and no separate control is added.
3. **Look:** "Pulse only its outline": the fill stays as it is and the pressed button's edge pulses, fading about twice a second.
4. **No answer:** "Stop after 5 s, go back" (the rec): the pulse ends after 5 seconds and the panel shows the real current state, with no new error look.

## The director's calls, within those answers

5. REDUCE MOTION holds the outline steady instead of pulsing, under the same 5 seconds.
6. Pending ends on any change of the state that control waits on, including one made by another staff member or a chat command. A new press on a row replaces that row's pending button.
7. A press that asks for the state already in force doesn't start a pulse, since nothing would come back.
8. The pulse stays under the flash notice's concern only as a small outline on one button; it's still gated by REDUCE MOTION as in 5.
9. The rate and the 5 seconds are named values in Kit. One owner holds the pending rule, and the shared HUD components draw the outline; no section module carries its own copy. Pure rules get an offline test, as the other panel rules do.
10. No new remote and no server change: the panel reads the states it already reads. If a listed button has no state to read, that comes to the director.
