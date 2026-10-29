# Roadmap

The order of work from the vertical slice to a published game. Each phase
runs in its own builder session, started from a prompt written by the
director session; the director reviews the result before the next phase
starts. Binding rules are in `HANDOFF.md` and `Workspace.README`.

## Every phase

1. The director writes the phase prompt (kept in `docs/prompts/`).
2. The builder session reads `HANDOFF.md` and the full `Workspace.README`,
   then confirms its plan with the user before modifying the place.
3. Layout changes go through `plans/render_plan.py` first; both checks must
   pass (column clearance and walkability), then `plans/export_luau.py`
   regenerates `studio/build/Plan.luau`. Generated files are never edited by
   hand.
4. The builder reports: captures, measured clearances in the built geometry,
   instance tree and part count, new or changed values, README and mirror
   checksums.
5. The director reviews:
   - re-runs `render_plan.py` and `export_luau.py` and diffs the outputs
     against the repo;
   - compares length and checksum of every place script with its repo mirror
     (`Workspace.README`, `ServerStorage.DalbitBuild.*`);
   - inspects the place's instance tree and measures key clearances;
   - judges the captures against the design language;
   - checks `DECISIONS.md`, `HANDOFF.md` and `SESSION-LOG.md` are current.
6. The director gives a verdict: pass, or numbered fixes sent back to the
   builder (repeat 4–6).
7. The builder commits after the user approves.

## Phases

| # | Phase | Scope | Gate |
|---|---|---|---|
| 0 | Vertical slice | Bay x 104–200, y 0–104 plus the portal strip to y 112: column B1, decks above and below, façade fins and glass, oak raft with two 6-seat grill tables, portal opening, terrace grill, lawn, cabana, lighting. Plan data exported to `Plan.luau`; palette and slice details in `Kit.luau`. | Director review passes; user approves the look. |
| 1 | Kit lock | Turn slice pieces into templates; promote approved `Kit.Detail` values into `render_plan.py` constants; settle table-top and seat heights for R15 (README §19); draw the fins in the plan the way they are built; reconcile kit inconsistencies (mullion depth, light-carrier thickness); one builder places everything from `Plan` + `Kit`; freeze palette and Lighting after those decisions. | **A:** the builder, reading only `Plan` + `Kit`, rebuilds the slice beside the original with an identical snapshot (every part and light). **B:** after the approved changes, the snapshot diff against A contains only changes traceable to the changed constants. |
| 2 | Full shell | Whole plate, both floors: columns, cruciform, decks, core, lifts, stair and void, light shaft, façade, glass lines, portal openings, portal-end balustrades and invisible walls, partitions, room walls. Also done here (user's choices): the portal soffit light lines for the full length, the lower-floor lift lobby. **Done 2026-10-27.** | Avatar walk from spawn to every walkability target; built clearances match the plan. |
| 3 | Main floor fit-out | Hall, host desk, DJ, water channels, lounge, dining rafts and tables, terrace grills, lawn, cabanas, garden lounge, east wing, kitchen. **Done 2026-10-28; director review: pass.** | Walk test; captures per zone; checks pass. |
| 4 | Lower floor fit-out | Glass bar, communal grill, bar lounge, private rooms, club (two-stage door, sunken pit, DJ platform, VIP ledge), speakeasy and hidden door. Scope changes (the user's, DECISIONS U1–U17): UMBRA redesigned dense, teal and gold (round tables, coffers and chandeliers, rugs, 3-wide aisles, organic clusters of 4 × 4 lounge chairs); the lower facade along ECLIPSE (north, east) and UMBRA (east, south) opened to black-tinted EclipseGlass with no wall behind; the ECLIPSE strips' loop motion and working swing doors built now. **Done 2026-10-28; director review: pass.** | Walk test including pit and VIP risers; captures per zone; checks pass. |
| 5 | Context, lighting, sound | Split in two (the user's choice). **5a** context: the skyline (10 signature towers in 11 slots), Dalbit's own tower above and below the junction, air taxis. **Done 2026-10-28; director review: pass.** **5b** lighting (per zone, plus the context's lit elements) and zoned sound: built 2026-10-28 (Realistic, 201 lights, zoned sound with the club muffled outside its doors, music-driven ECLIPSE strips); awaiting the director's review. | Captures at each zone; one warm colour temperature; frame budget holds. |
| 5c | Detail refinement | A high-detail pass before gameplay (the user's request, 2026-10-28): refine all furniture, chairs first, with generous extra block detail ("the furniture looks extremely simple"); improve table placement on both floors; make the lower floor's BBQ seating (HWA lower: communal grill, bar lounge, private rooms) denser, since it still feels sparse. Lights that move with tables follow. | Both plan checks pass; captures per zone against the phase 3 and 4 cameras; total parts (Dalbit + context) at most 4 × the count at the 5b commit (the user's cap, 2026-10-28). |
| 6a | Gameplay design | Interview with the user: ordering, cooking, staff roleplay, seat reactions (terrace vent rise), UI, motion. Starts after the physical construction (phases 2–5c), at the user's direction. | Decisions recorded in `DECISIONS.md` and the README. |
| 6b | Gameplay build | Implement 6a. | Playable order → cook → eat loop in Play mode. |
| 7 | Performance, playtest, publish | Part count and draw budget, streaming, multi-player playtest, fixes, publish. | User sign-off. |

## Between phases

- An independent Fable re-review of the fixed plan, before phase 2 locks the
  geometry.
- Builder prompts saved as `docs/prompts/NN-<phase>.md`.
