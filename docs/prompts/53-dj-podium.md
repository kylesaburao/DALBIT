# Brief 53: the stadium's DJ podium for 4 DJs, two CDJ sets

The user, 2026-11-07: "rescale the dj podium for 4 djs. determine how much smaller to make it". A read-only study (the director's helper) found the podium's size is set by the deck's centre opening (s5's spiral stair and lift head, up to 6.42 m, allowance 7.0 m) plus the DJs' walkway, not by the station count: today STAGE_R 12.0 archive metres (1 stud = 0.3 m), 10 counters at 36 degrees, 4 DJs on stage at once (Kit OnStage 4), counters at 10.15 to 11.52 m, DJ stand ring 9.59 m.

## The user's answers (2026-11-07)

1. **Two CDJ sets, 180 degrees apart** (the user's own answer): "there are 2 large CDJ sets positioned 180 degrees from each other. One of them is positioning to align with the main front stadium entrance. The group of DJs swaps between the sides every few songs". The main set sits on the entry plaza's axis (the boulevard's end, west of the drum), its DJs facing the entrance; the second set is opposite, east. The ten counters and their reveals go.
2. **Size:** "10.5 m radius" (STAGE_R 10.5 archive metres, from 12.0).
3. **Where the DJs play:** "All 4 at one set" (the rec): the whole group plays back to back at the active set; the other set stands ready, lit low, until they swap.
4. **Swap timing** (the user's own answer): "randomly between [1,4]": the group moves to the other set after a number of tracks drawn from 1 to 4 each time, walking across the deck together in the gap between tracks.
5. **Each set:** "4 players + mixer, one long counter" (the rec): room for 4 DJs side by side, 4 CDJs with a mixer in the middle, laptops and headphones, about 5 m along the deck's edge; ECLIPSE's gear in Kit.Detail's sizes.
6. **If 10.5 m is too tight for the walk:** "Move the stair to fit 10.5" (against the rec, 11.0 m): s5's spiral stair and lift head are recentred under the stage (a Below rebuild) so that 10.5 m holds.

## What follows from it (the director's list, for the builder)

7. Everything sized from STAGE_R or the station count follows: the parapet and reveal (one per set, or a continuous reveal: the builder proposes with a plan render), the floor's inner edge and its bands and joints, `Blasts.ParapetR` and the jets (one per reveal today), `Spread.Inner`, the DJ front lights, the Approach lanes, DjRotation and DjSwaps (two sets, the group swap of item 4), and the deck laser ring of brief 51 (items 43 and 75: held; its count and positions are re-planned on the new deck between the two sets' walks).
8. The archive's stage and dj_location data are the source of the station count and radii; the change goes through the generator with a named override or the archive chunks, at the builder's proposal to the director.
9. Stadium and fixture changes follow the saved movement-data procedure (`docs/detail-notes/45-precomputed-shows/README.md`). Rebuilds: Stadium, Production, and Below if the stair moves, after the roof's turn.
10. Checks: the stage's own checks, the walkway clearance from the opening per lane, the clearance check of brief 51, and a Play run of a swap.

Owner: b3 (the stadium shell and stage, s2's files), after brief 52's turn; the director's call.

## b3's survey (2026-11-07; render `<scratchpad>/s53/deck-10.5-two-sets.png`)

11. 10.5 m fits with the stair where it is: the opening is a U reaching 6.42 m only at its north-east corner, away from both sets (main set clear by 2.95 m, second 4.95 m, walks 4.13 and 3.32 m, against CLEAR_AISLE 1.8). Item 6 (moving the stair) isn't triggered; no Below rebuild. The main set sits at archive 270 (plan yaw 180, on the boulevard axis toward the entrance), the second at archive 90. The change is a named override in s2's files (seoul_stadium_dims: STAGE_R 10.5, the parapet and reveal radii derived from it, DJ_SETS), published through `interfaces()`, not edits to the archive chunks.
12. **Floor bands** (the user, 2026-11-07): "Keep the bands where they are" (the rec). The floor's bands and joints stay anchored where they are today (a named constant for today's 12.0 m), so only the podium's edge moves.
13. **The director's calls, for the user to overrule:** the DJs' walk between the sets runs along the stand ring and the 180 side (4.13 m clear), not VenueGeometry's ring at the lane share (0.81 m from the guard at 10.5); one reveal per set; each set spans 36 degrees (six 6-degree facets, a 5.35 m counter); the hand literals `Blasts.ParapetR`, `ParapetTop` and `Spread.Inner` become derived values; brief 51's deck laser ring is re-planned by its owner in the two walk sectors outside the walkway ring.
14. **The roster with two sets** (the user, 2026-11-07): "Keep the swaps" (the rec). The 7-DJ roster stays. The 4 on stage play at the active set, and between tracks one hype DJ still swaps out through the green room, as today. All 4 walk to the other set after a random 1 to 4 tracks. Within a set the DJs keep their stands, and the one playing is the lit DjFront, the role passing back to back. ECLIPSE doesn't change.
15. **Gear on the curved counter** (the user, 2026-11-07): "Angle the items in the set to follow the table". Each set keeps its 36-degree counter, and its gear stays at Kit.Detail's sizes (answer 5). The players, mixer, laptops and headphones are laid along the counter's arc, each turned to face the arc's centre where it sits, rather than lined up straight. If Kit-sized gear still can't fit along the arc with both ends' laptop and headphones, b3 reports the shortfall to the director rather than shrinking anything.
16. **Set span 42 degrees** (the director's call, 2026-11-07; item 13's 36 degrees was the director's, not the user's). Along the arc, Kit.Detail-sized gear with Kit's gaps needs 20.68 studs per set, against 19.25 at 36 degrees. Each set becomes 7 facets, 42 degrees, so sizes and gaps stay whole (items 5 and 15). The walks between the sets stay over CLEAR_AISLE. The deck lasers' slots (brief 51 item 84) follow from the sets.
