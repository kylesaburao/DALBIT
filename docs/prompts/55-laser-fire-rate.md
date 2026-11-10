# Brief 55: lasers fire far more often, in both venues

The user, 2026-11-09, after their own playtest: "it seems like the lasers fire only 5% of the time. While previous
research indicated lasers to be relatively rare and on special events, this isn't exciting enough for a video game.
Interview on increasing the fire rate."

Brief 51 item 25 set lasers on for about two-thirds of a hard track, so 5% is also far below the design: part of the
gap is likely a fault (candidates: item 92's latch darkening a laser and its mirror for the rest of a shape, item 72's
shared flash budget, item 89's windows). The first step measures where the time goes.

## The user's answers (2026-11-09)

1. **Where:** "Both": the stadium (Hanmadang) and ECLIPSE both feel too sparse.
2. **High-energy fire rate:** "Nearly always" (the rec): on through every build-up and drop and moving in most other
   sections; dark only for short beats in breakdowns, like item 23's dark beat before a drop. Replaces item 25's "on
   for roughly two-thirds of a hard track" and its "lasers dark in some quiet stretches".
3. **Calm sections** (breakdowns, intros, item 25's rest after about 16 bars of high energy): "Slow, soft shapes" (the
   rec): fewer beams, slow venue-wide sheets or halos, so something is always in the air.
4. **Tracks:** "Every track" (the rec): all tracks get lasers; softer tracks use calmer shapes and fewer beams.
5. **ECLIPSE:** "Bring the rebuild forward" (the rec): ECLIPSE moves onto the new laser engine now (its emitter
   positions are held on `b1-eclipse-emitters-2` f63097e0, brief 51 item 83's Booth and Walls rebuild), then both venues
   tune under one set of rules.
6. **Flash limit:** against the rec ("only blinks count"): "Switch flash limit to be on the individual emitter (laser
   emitter or light lamp), not a global limit". Replaces the room-wide flash budget (brief 46 item 61, brief 51 items
   61 and 72, `RoomShow`/`FlashGuard`'s shared count).
7. **Per-emitter rate:** "10 a second each" (the rec): each laser emitter and each lamp may flash at most 10 times a
   second on its own. REDUCE MOTION still shows no flashes.

## Unchanged

The beam limits (item 1: about 40 on screen in the stadium, item 51's 24 in ECLIPSE; whole-rig bursts on peak drops
stay), the clearance over the crowd (item 69), designing around the ring rig (item 46), first-hit ends (item 79), the
genre holds (item 22), bar-line changes and no random draw (item 59), the code-quality gate and the movement-data
procedure.

## Answer check

| Item | Owner | State |
|---|---|---|
| Measure today's lit time per track and where the dark time comes from | lasers and rig builder | open |
| 2 to 4 | lasers and rig builder | open |
| 5 ECLIPSE on the new engine (Booth and Walls rebuild) | lasers and rig builder, with the building-code area for the rebuild | open |
| 6, 7 per-emitter flash limit | lasers and rig builder (`RoomShow`, `FlashGuard`, `flash_cap`) | open |

## Diagnosis (2026-11-09)

b1's offline measurement on main d26cd4e8: the stadium engine lights beams for 50 to 90% of each track (72% over 33 Hanmadang tracks, 23 to 28 beams while lit); the flash budget and beam cap darken nothing. The user saw about 5% "After, in MOONLIGHT", so the gap is runtime, most likely item 92's latch on rig Steel and Pylon hits. The user: one diagnostic Play run "MOONLIGHT" (the rec): Play only, nothing written or saved, back to Edit after.
