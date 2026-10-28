# Independent plan re-review, 2026-10-27

- **Reviewer:** a subagent on the Fable model. The director session launched it before phase 2 (full shell), as `docs/ROADMAP.md` schedules.
- **Input:** `plans/render_plan.py`, `plans/sky-junction-c3.png` and the design language as of commit 7569c4a. The previous review's resolutions were checked again. The reviewer measured with its own scratch script, independent of the plan's self-check, and edited no project files.
- **Outcome:** READY WITH FIXES. The user's decisions on the findings were taken by the director on 2026-10-27; b1 applies the fixes in phase 2 and fills in the resolution table.

## Report (verbatim)

**Verdict: READY WITH FIXES.** Nothing is sealed or impossible to build (the Blocker bar from last review), but the stair is unguarded in 3D on the primary route and both garden lounges sit behind sub-6 gaps that the plan's own check credits as 6.

**Method.** A scratch script imports `render_plan` and runs `build()` to fill `OBST`/`TARGETS`. It flood-fills each floor on a 0.25-stud raster with exact Euclidean distance (half-cell tolerance: exactly 6 passes, 5.5 fails), plus continuous arithmetic at pinch points and PNG crops. Author self-check: 0/792 column pairs < 6, 54/54 + 33/33 reachable. Exact raster: main 52/54 (garden lounges fail), lower 33/33.

**Finding about the check itself (Minor; explains M2 and m1):** `walk_report` takes chamfer distance between 1-stud cell centres, so a real 5.0 gap reads as 6 (~0.5 credited per side). It will keep passing 5.x-wide aisles.

### Major

**M1. Stair edges unguarded below main-floor level (primary route).** Landing +10 at x 48–88, y 52–62: S edge (y 52, over the bar walkway), W edge (x 48, west lane) and E edge (x 88, east walkway) are 10-stud open drops. West flight: treads below the slab underside (z 16) from y 62 to y 80 face the lower west lane across x 48, drops 10–16. East flight: east edge x 88 open along the whole run y 62–92, drop 10 → 0 onto the east walkway. `SHAFT` (62, 64, 74, 90) is 2 from the west flight (x 60), 2 from the east flight (x 76), 2 from the landing (y 62) and 2 from the void's north edge (y 92): a 2-stud open slot rings the shaft, 10–20 deep from the treads (R15 fitting through 2 studs is *inferred*; unguarded drop either way). The only guard drawn is the main-floor perimeter balustrade (`stair_plan("main")`, z 20–23.5). Section crop confirms flights float as cut slabs with no cheeks or rails. Fix (minimal): glass balustrade (`BALUSTRADE_H`) on both edges of both flights, the landing's S/W/E edges and its north edge between x 60–76. Alternative that also visibly carries the floating landing: extend `SHAFT` to (60, 62, 76, 92) so it meets flights and landing (makes the README's 12-wide shaft 16). No full-height cheek walls: a cheek on y 52 closes the walk-under route to the bar.

**M2. Garden lounges (both portal ends) behind sub-6 gaps.** South bench x 150–186, y 26–30: only ways past are 5.5 (glass face 144.5 → 150) and 5.0 (186 → planter 191, y 14–40). North bench (y 210–214) identical: 5.5 / 5.0. Loungers 3.9 off the glass. Exact raster fails targets (165, 22) and (165, 218) at 6 (max 5.5). Fix: benches x 156–184 (gaps 11.5 west, 7.0 east) or split each.

### Minor

- m1. Check leniency also hides north private rooms 2 and 3 (x 52–72, 72–92): 8-long table at tx 62/82 with 0.8 walls leaves 5.2 at each end, the only way to the far chairs. Fix: 22-wide rooms (take 2 from rooms 1/4) or exact-distance check.
- m2. Bar-lounge group (118, 154): bbox bottom 147.2 is 11.2 from the cross arm's north end (y 136), the direct line foot → club door; the 12 route detours west. Fix: ty 156 → 13.2 to the arm, 14.6 to the counter, core gap stays 19.2.
- m3. Slab thickness unresolved: `LANDING_SLAB = 1` drives "headroom 9+", `section()` draws flights 3 thick (`zw - 3`). Headroom under the west flight's low end / landing: 9 vs 7. Both clear 5.5; pick one constant.
- m4. VIP east booth `u_booth(192, …)` spans x 192–208; ledge is x 166–206: 2-stud overhang. Booths at 172/190 or extend the ledge.
- m5. Pit rim rail and VIP rail have no height (only `BALUSTRADE_H` exists, for glass). East rim unrailed toward the DJ (9 to console), consistent with README, *inferred* intentional. State heights.
- m6. Void balustrade 3.5 with no invisible wall (portal ends get one); default jump clears it; harmless, *inferred*. Decide.
- m7. Wayfinding: bar door (x 62–74, y 40) is off-axis from the walk-under lane: from (62, 94) 0/7 door points visible past the shaft; from the foot (82, 94) 4/7 in plan, with the rising east flight likely blocking that sliver at eye height (*inferred*). README's "straight to the bar" is an L (~25 west + ~50 south). Option: `BAR_DOOR` at x 48–60 under the west flight (7/7 visible from the lane, inside stays 12.9), or a brass mark/glow.
- m8. UMBRA door target registered at `CLEAR_AISLE` (6); a venue door is primary. Register at `CLEAR_PRIMARY` (it passes, below).
- m9. Cabana east face 187 → planters 191: 4.0; lawn → planters 3. Nothing to reach there; accept or trim planters to x 193–198.
- m10. Butcher display approached through exactly 6.0 between A2 (y 128) and the kitchen wall (y 134).
- m11. Channels 1 deep (`Z_MAIN - 1`) but registered solid: avatars step through (*inferred*); lounge is not a true dead end; if they are meant as barriers, add an edge.
- m12. "LIGHT SHAFT BASE" label at y 100.5, north of the shaft (y 64–90). Cosmetic.

### Previous review resolutions, re-measured

| # | Holds | Measured |
|---|---|---|
| 1 | Yes | `PORTAL_DOOR` 90–104, `WING_DOOR` 104–118; no grill at y 104; planter break 84–120; wing door clear of tables (99.8 / 140.2) |
| 2 | Yes | (118,154): 19.2 to core, 19.2 to wall, 16.6 to counter (see m2) |
| 3 | Yes | sofa east 20 → channel 32: 12.0 lane; bay still a 12-wide, 90-long dead end |
| 4 | Yes | terrace bbox west 156.2 → glass: 12.2; grill → cabana 7.2 |
| 5 | Yes | `DJ_PLATFORM` 223–235 flush to wall 235; speakers y 150–156 / 184–190 |
| 6 | Yes | pit −2, VIP +1 labelled and in notes; rail heights still missing (m5) |
| 7 | Yes | notes 14/12/8/6; core 12, bar 12, club 8, hidden 6, SVC 8 |
| 8 | Yes | `Z_RAFT` 44 everywhere, legend +0 → +68, notes datum ±0 |
| 9 | Yes | `sec_y` 76 on both plans; section draws groups 108/130 |
| 10 | Yes | west flight and landing dashed + "walk under · headroom 9+" (crop); only east flight and shaft registered as lower obstacles |
| 11 | Yes | kitchen door x 36 y 152–160 opposite SVC west door x 44 (lane 8); lower SVC north door x 48–56 → counter 13.4 |
| 12 | Yes | "glass balustrade + invisible wall" labels at both ends (crop), README names it |

### UMBRA door (x 144–146, y 27–33)

12-wide approach from the stair foot exists (max flood width at (138, 30): 13.5). Pocket east of B1: column edge x 128 → wall 144 = 16 wide, y 5–53.2. B1 surface to jambs: 17.0 (y 27), 18.0 (y 30), 19.3 (y 33). 50 east of the bar's east glass, 20 south of the (130, 60) group. Inside: 17.6 band between booths (y ≤ 22) and armchairs (y ≥ 39.6); 5 from the south jamb to the first booth corner, 6 wall-to-booth. Wall-hugging HWA → UMBRA → ECLIPSE walk: 7.2 at the (130, ·) groups, 8 at the cross arm's east end: an aisle, not primary.

### Verified OK

- Stair: run 30 per flight, rise 10 → 10 × 1-stud risers at 3-stud treads; west flight flush at y 92 / z 20; landing 10 deep; flights 12 wide; all inside the void.
- Doors 10 high vs lower clear 16 and 48 under the soffit.
- Column clearances 792 pairs, tightest 6.0 (A3/B3 banquette tables, B3 private table, A2 kitchen).
- Routes at exactly 12 with no slack (do not thicken anything here): channel ↔ void lanes (x 36–48, 88–100), core ↔ cross arm (92–104), club flush-door approach, communal-counter south side, bar door 12 / inside 12.9, inner door → pit 12.
- Pit floor x 182–208, y 140–200 at −2; rail gaps 12 on axis and N/S; rim → console 9. VIP rail → rim 6.8; SW corridor 20; ledge → C2 6.
- Club 2-stage door: 8 → vestibule 16 × 24 → 8 → 12 lane; dance floor max width 8 (door-limited, by design).
- Lower core door 12 wide, 24 to the void edge; staff lane 8.
- K1 heights match constants: `TABLE_TOP_Z` 2.1 + `TABLE_TOP_T` 0.5 = 2.6, `SEAT_Z` 1.2, hood 8.2–12.2, vent 4.3.
- Single vertical route (one 12-wide stair) is by design; core lifts/fire stair exist if a second route is wanted.

## Decisions (user, via the director, 2026-10-27)

| Finding | Decision |
|---|---|
| Check leniency | Switch `walk_report` to exact distance. |
| M1 | Glass guards on every open stair edge and shaft gap; landing extended between the flights to the shaft face (y 64), user's answer to b1's S1. |
| M2 | Benches shortened to x 156–184 at both ends. |
| m1 | North private rooms 2 and 3 widened to 22, taking 2 each from rooms 1 and 4. |
| m2 | Bar-lounge group moved to ty 156 (director). |
| m3 | Section drawing uses `LANDING_SLAB` (waist 1). |
| m4 | Phase 4: move the booth or widen the ledge. |
| m5 | Pit rim and VIP rails at `BALUSTRADE_H` (director). |
| m6 | No invisible wall above the void balustrade (director). |
| m7 | `BAR_DOOR` moved under the west flight, x 48–60. |
| m8 | UMBRA door targets registered at `CLEAR_PRIMARY`. |
| m9, m10, m11 | Accepted, or deferred to fit-out (m11 with F2). |
| m12 | Label moved onto the shaft. |

## Resolution (filled in by b1 in phase 2)

| Finding | Applied | Check result |
|---|---|---|
| Check leniency | `walk_report` measures exact Euclidean clearance on a 0.5-stud point grid (`WALK_STEP`); a target is reached when a grid point around it is. Table targets now count each seated side separately (README §4: every seat reachable). | With the pre-fix geometry the check fails on both garden lounges and the far side of north rooms 2 and 3, as the review predicted; after M2 and m1 it passes: main 90/90, lower 42/42. The exact check also found the service-bar target 2.9 from the stools; it moved to the stools' edge + 3. |
| M1 | Glass guards on both edges of both flights (sloped, outside the 12-wide flights), the landing's S, W and E edges, and across both slots beside the shaft at the landing; the void balustrade (main floor) covers the slot at the shaft's north end. Landing runs to the shaft face (`LANDING_N` = 64). No cheek walls. | Built: flights 12.00 clear, landing 12.00 deep between the flights, headroom 9.0 under the landing (10.7 at y 70, 14.0 at y 80). Avatar walked spawn → stair → landing → foot → under the landing → bar. |
| M2 | `BENCH_X` (156, 184) at both ends. | 11.5 west, 7.0 east; garden lounges reachable at 6. |
| m1 | `NORTH_ROOMS` (5, 50, 39), (50, 72, 61), (72, 94, 83), (94, 144, 102). Room 1's table moved 40 → 39 to keep 6 to its new wall. | Rooms 2 and 3: 6.2 at each table end (built inside width 20.40). Room 1: 7.0 to A3, 6.2 to the wall. Room 4: 6.0 to B3 but 3.2 to its new west wall (no position gives 6 to both with B3 there); its north side is reached past the east end (6.0). 0 column violations. |
| m2 | `LOUNGE_GROUPS` (118, 156). | Lower walkability passes. |
| m3 | Section draws both flights `LANDING_SLAB` thick. | SVG changed as intended. |
| m4 | Not changed (phase 4). | Recorded in README §19. |
| m5 | Pit rim rail and VIP rails: glass balustrade to `BALUSTRADE_H` above the floor they guard. | Built. |
| m6 | No invisible wall over the void balustrade. | Built. |
| m7 | `BAR_DOOR` = `FLIGHT_W[0]` (48, 60); targets and staff route follow. | Built clear width 12.00; 12.9 to the stools as before. |
| m8 | UMBRA hidden door (outside) target at `CLEAR_PRIMARY`. The inside target stays at `CLEAR_AISLE`: the door itself is 6 wide, so nothing passes it at 12. | Outside passes at 12; inside passes at 6; pathfinding at radius 6 through the door correctly fails. |
| m9, m10, m11 | Deferred to fit-out. | — |
| m12 | "LIGHT SHAFT BASE" drawn on the shaft. | SVG changed as intended. |
