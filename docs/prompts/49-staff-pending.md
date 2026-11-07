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

## Answer check

Read at main fc83bc81 (b1, 2026-11-07, brief 50 item 5), from the code, not earlier reports. Live: read working in the code, naming what drives it; the sha is where it landed on main, and for `studio/build` or `studio/context` the delivery that took it to MOONLIGHT. A decision is live at the sha that enacted it. The last column is what a Play run still has to show (none where offline tests or the code read show it, or where it was seen in Play).

| Item | What | Status | Sha | How read working | Play |
|---|---|---|---|---|---|
| 1 | Every state-changing button; banner and teleport left out | live | c69e6e0f | `ui.pending` called by `PanelTime.luau:35`, `PanelRain.luau:30`, `PanelDrones.luau:35`, `PanelMusic.luau:81, 87, 98`, `PanelCrowd.luau:64`, `PanelVenueCrowd.luau:47, 80`, `PanelLights.luau:97`, `PanelVisit.luau:71, 84`; none in `PanelBanner` or `PanelTeleport`. | N |
| 2 | "DJ set animation" is the LIGHTS row | live (decision) | c69e6e0f | LIGHTS waits on `At`, `FogAt` or `ConfettiAt` across the venue Configurations (`PanelLights.luau:82-90, 97`). | N |
| 3 | Pulse only the outline, about twice a second | live | c69e6e0f | `HudPulse.ring` tweens only the stroke's Transparency, half a period each way, looping (`HudPulse.luau:28-36`), from `Kit.Display.PendingPulsePeriod`. Seen in Play. | N |
| 4 | Stop after 5 s, go back | live | c69e6e0f | `task.delay` then `PendingRules.finish` (`PanelPending.luau:49-50`) with `Panel.PendingSeconds` (`PanelUi.luau:370`); the chip's ring paint restored (`HudChips.luau:268-272`). | Play: a refused VISIT press, or SKIP on a one-track list, ends at 5 s showing the state in force |
| 5 | REDUCE MOTION holds the outline steady | live | c69e6e0f | `HudPulse` returns before the tween when still (`HudPulse.luau:24-26`); REDUCE MOTION read at the press (`SkyPanel.client.luau:93-95`, `PanelPending.luau:56, 61, 66`). | Play: REDUCE MOTION on, press TIME: a steady outline that ends by 5 s |
| 6 | Pending ends on any change of the waited state | live | c69e6e0f | Each section's attribute signal runs the shared refresh, which sweeps first (`SkyPanel.client.luau:109-110`); `PendingRules.luau:47-52` ends an entry whose read differs, `:36-40` replaces a row's entry; `studio/sky/tests/pendingrules.luau`. | N |
| 7 | A press for the state in force doesn't pulse | live | c69e6e0f | A selected tab doesn't fire (`HudTracks.luau:236`); lists only through `listPress` unless `repress` (`HudLayout.luau:247-248`); LIGHTS by `LightsRow.pends` (`LightsRow.luau:37-38`). | N |
| 8 | Allowed under the flash notice, gated by REDUCE MOTION | live (decision) | c69e6e0f | One stroke per pressed control, with item 5's gate. | N |
| 9 | Named Kit values, one owner, shared drawing, offline test | live | c69e6e0f, 4c36a8a6 | `Kit.luau:294-295` read by `HudPulse.luau:29, 35` through `HudLook`; `Kit.luau:1604` at `PanelUi.luau:370`; `PendingRules` the only owner; `HudChips.pending`, `HudTracks.pendingTab/pendingOption` draw. | N |
| 10 | No new remote, no server change | live | c69e6e0f | The commit touches only client, Kit, README, docs and test files. | N |
