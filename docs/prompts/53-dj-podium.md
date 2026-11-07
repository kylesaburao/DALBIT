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
