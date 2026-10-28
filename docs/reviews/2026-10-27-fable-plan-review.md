# Independent plan review, 2026-10-27

- **Reviewer:** a subagent running on the Fable model, launched at the user's
  request ("Have a fable agent review the design image and have it judge").
- **Input:** `plans/sky-junction-c3.png` and `plans/render_plan.py` as they
  stood before the fixes, plus a brief of the client's decisions and spacing
  standard. The reviewer measured from the script's geometry with its own
  measuring script, independent of the author's self-check. It edited no
  project files.
- **Outcome:** NOT READY → all findings fixed the same day (resolution table
  below). The fixed version has not been re-reviewed.

## Report (verbatim)

**Verdict: NOT READY.** As drawn, the wind portal and east wing have no way in, and the lower floor has no 12-wide route from the stair to the club, counter or private rooms; both are geometry fixes, not drafting.

All figures are measured from `/Users/kyle/Desktop/k-bbq-roblox/plans/render_plan.py` constants and registered footprints with my own scratch script (independent of the author's self-check) unless marked *inferred*.

**Blocker**
1. **Portal + east wing sealed off** (main floor, glass lines x=144 and x=200, y 3–237). Lines 472–479 draw both as continuous lines with mullion ticks; the portal's north/south ends are railings. No opening is drawn or registered, so 7 terrace grills, lawn/cabanas, garden lounge and 8 wing tables (~90 seats) are unreachable. The self-check cannot see this (it only measures registered pairs). Not a one-line fix: the only clear window on x=144 is y 85.8–149.2 (south-dining and core-side end tables sit 2 studs off the glass); the terrace-grill row is 8.2 off the glass at 20 pitch with 8 gaps; on the east side lawn→planter is 3, planter→wing glass is 2, planter gaps are 6. Fix: ≥12-wide sliding openings at x=144 (y ≈92–104, aligned with the 12 lane between void top and the cross arm), drop the terrace grill at cy 104, widen one planter gap to ≥12, and put a wing door at y ≈100–140 between the cy 94/146 tables (C2 is 12 off that glass).

**Major**
2. **Lower floor: no 12 route north past the bar-lounge band** (y 147–161). Core east face 92 → group (108,154) bbox 101.2 = 9.2; between groups 114.8→123.2 = 8.4; group → club wall 144 = 7.2; cross-arm top 136 → group bottoms 147.2 = 11.2. Every path from the stair foot/core to the communal counter, north private rooms, club flush door and speakeasy squeezes below 12; the only alternative is the 8-wide west lane (x 36–44) shared with the service lift. Core→wall is 52 studs, so two 13.6-wide groups cannot leave two 12s: remove one group from that row or stack them N–S.
3. **Main-floor lounge is a dead-end bay with sub-6 entries** (x 3–32, y 6–98). The west channel (y 6–92) leaves 3 to the glass at its south end, so entry is from the north only, past the sofa at y 94–98 spanning x 7–27: 4 on the glass side, 5 on the channel side. Below the aisle minimum, and it is the waiting lounge 60+ studs from the host desk. Fix: shorten/rotate the sofa groups to give ≥6 (ideally 12 beside the water) or bridge the channel.
4. **Terrace-grill lane** (x 144–152.2): once a portal door exists, arrivals land in an 8.2-wide lane along 7 tables' chair backs. Covered by fix 1 (drop one grill, or shift the row 4 east onto the lawn edge).

**Minor**
5. Club DJ booth x 220–226, wall at 235: 9 studs behind it; brief says at the façade wall and players will loop behind. Push to x 229–235.
6. "VIP raised ledge" and "sunken · 2 steps down": no heights or risers anywhere; rail gaps are 6 wide. State heights (check humanoid step-up) or draw steps. *Inferred risk.*
7. Notes say "doors 10 × 6"; drawn widths are 12 (core, bar), 8 (club flush), 7 (svc), 6 (hidden).
8. Datum mix: plan "OAK RAFT +24" (main FFL datum), section "+44 rafts" and legend "light shaft +0 → +68" (lower FFL datum).
9. Section A–A is marked on the main plan only; the cut (y=76) passes through two bar-lounge groups that are not shown in the section.
10. Lower plan hatches the +10 landing as cut structure so it reads solid; this matters because the bar door (62–74, y 40) is ~50 studs around the void from the actual stair foot (east flight 76–88, arriving at y 92). "Glass bar at the stair foot" is loose. Show the underside as walkable (10 headroom) or move the door to the north face.
11. Kitchen has no door drawn to the SVC-lift lane (*inferred*); lower SVC door faces the y 136–166 private-room screen across the 8 lane.
12. Portal ends are railing-only at 600 m; the build needs an invisible wall or kill plane (*inferred*).

Verified OK against the brief: all furniture/room-wall → column clearances ≥6 (774 pairs, tightest 6.0); grill tables seat 6, private tables 4; 2-stage club door (8-wide flush door → 14-wide vestibule → inner door, 12 to the pit); pit centred on the entry axis with 6 to C2/C3; hidden speakeasy door reachable from a 20-wide club lane; bar-lounge seats on all four sides; channels end at the void's top edge (y 92); spawn→lobby door (12 wide)→hall (24 clear to the void)→12-wide DN flight; 1:3 stair slope with 1-stud risers.

## Resolution (all applied in `plans/render_plan.py`, README updated)

| # | Fix applied |
|---|---|
| 1 | 14-wide sliding opening interior → portal (x 144, y 90–104) and portal → east wing (x 200, y 104–118). Terrace grill at y 104 removed; planter row breaks from y 84 to 120 opposite both openings. |
| 2 | Bar-lounge north row reduced to one table at (118, 154): 19 to the core and 19 to the club wall. |
| 3 | Lounge sofas turned north–south (sofas x 6–9 and 17–20 around an oak table), leaving a 12-wide lane along the water. |
| 4 | Terrace grill row moved to x 162: 12 clear of the glass; lawn moved to x 174–188 and cabanas with it. |
| 5 | DJ platform x 223–235 against the façade wall: console in front, DJ behind it, speakers closing both sides. |
| 6 | Dance pit −2 (two 1-stud risers), VIP ledge +1 (one riser at the rail gap), labelled on the plan and stated in the notes. |
| 7 | Notes list door widths: 14 sliding, 12 double, 8 (club, service, kitchen), 6 hidden; service lift door widened 7 → 8. |
| 8 | Single datum (lower floor ±0) everywhere: raft labels +44, soffit +68. |
| 9 | Section A–A marked on the lower plan; the section draws the two cut bar-lounge groups. |
| 10 | Under the west flight and the +10 landing is drawn as walkable (headroom 9+), so the bar is reached by walking under the stair. |
| 11 | Kitchen door to the service-lift lane added; on the lower floor the service lift opens north toward the communal counter. |
| 12 | Plan labels and README specify a glass balustrade plus an invisible wall up to the soffit at both open ends. |

**Blind spot closed:** the script now also runs a walkability check. It
rasterises each floor at 1 stud and flood-fills from the arrival point at 6
and 12 widths; every table, room, door and zone is a target. Tested by putting
the old bugs back: the sealed portal made 21 targets unreachable, and the old
bar-lounge row blocked 3 primary routes. Final result: 54/54 main and 31/31
lower targets reachable; 0 of 792 column pairs below 6.
