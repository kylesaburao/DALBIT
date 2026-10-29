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
| 5 | Context, lighting, sound | Split in two (the user's choice). **5a** context: the skyline (10 signature towers in 11 slots), Dalbit's own tower above and below the junction, air taxis. **Done 2026-10-28; director review: pass.** **5b** lighting (per zone, plus the context's lit elements) and zoned sound: built 2026-10-28 (Realistic, 201 lights, zoned sound with the club muffled outside its doors, music-driven ECLIPSE strips). **Done 2026-10-28; director review: pass.** | Captures at each zone; one warm colour temperature; frame budget holds. |
| 5c | Detail refinement | A high-detail pass before gameplay (the user's request, 2026-10-28): every piece of furniture refined with generous extra block detail ("the furniture looks extremely simple"), better table placement, added furniture and props in every zone, the lower floor's BBQ seating denser and lit, the club's moving-head rig, subtle door lights, restrooms, signage and effects. Brief: `docs/prompts/08-detail-refinement.md`. Run as three phases (the user's choice), each reviewed and committed: **5c1** ECLIPSE (BA2; **paused 2026-10-29 after W3**, see DIRECTOR-HANDOFF "Pause"; to do (the user, 2026-10-29): remove the item 12 kinetic sine-wave light lines, "the current visual look is too crowded", and investigate other options for the ceiling); **5c2** HWA lower and UMBRA (BA1, after 5s); **5c3** the main floor and everything else (BA2). | Both plan checks pass; captures per zone against the phase 3 and 4 cameras; total parts (Dalbit + context) at most 80,000 (the user's cap, 2026-10-28). |
| 5s | Structural lock and lean snapshots | A quick phase between 5c1 and 5c2 (the user's request, 2026-10-28). The building's shell (floors, slabs, columns, walls, façades, glass, stairs, core) and the context towers are `Locked` at build time by one Kit rule, so they can't be dragged by accident in Studio; furniture, props, lights and moving pieces stay selectable. Snapshot gates become per-model count and checksum rows computed in Studio, with any diff also done in Studio against the backup copy; the repo keeps checksum tables instead of the full snapshot text. Brief: `docs/prompts/09-structural-lock.md`. Builder: BA1. | The locks gate passes; the new checksum totals equal the old full snapshots; the per-model checksums don't change across the lock rebuild; the slice is exact. |
| 5d | Atmosphere: sound, time of day, weather | After 5c3 (the user's choice, 2026-10-28), over the finished furniture. Features: zone playlists (3–5 library tracks each, server-timed so every player hears the same moment), built so a phase 6 player DJ can skip and pick in the hall and ECLIPSE; a sizzle at every grill table; crowd walla; door and object sounds (swing doors, bookcase creak, lift ding, chairs); material footsteps; kitchen bustle; the city at the portal (air-taxi hums with the taxis, far traffic, gusts); ECLIPSE's bass felt quietly in HWA and UMBRA; UMBRA's fire and record crackle. Bugs to test and fix: phasing and clipping where one track plays on several emitters (walk-listen each zone); leaks between floors; late-join sync of track position, muffle and door state; muffle edge cases (vestibule, doorway, respawn, rapid door cycling); a known leak the user heard (2026-10-28): "I can hear club music in the outdoor hallway section". Locate the spot with the user, trace which emitter reaches it and why the muffle misses it, then fix it and add the spot to the walk-listen; a dead spot the user found (2026-10-29): "south west corner of club has no speaker and is muted". Give ECLIPSE's SW corner a source (a speaker fitting and an emitter, in the club's design) so the music reaches it at club level, and add the corner to the walk-listen; emitters under streaming (with phase 7). Player volume sliders come with the phase 6 UI. Time of day and weather (the user's choices, 2026-10-28; they change the frozen Lighting with the user's yes): a slow dusk-to-night cycle (golden hour → blue hour → night over about 30–45 minutes, then a short skip back), server-shared with a staff override for events; through dusk the city's lights come on, interior lights adapt, and exposure, ambient and haze follow the time; clouds below the junction and occasional rain on the glass. | Walk-listen per zone with notes; every leak and sync test passes; snapshot audio lines traced. |
| 6a | NPCs | The user's gameplay interview (2026-10-28) is the design; phases run NPCs first (the user's choice). Roblox R15 humanoid NPCs dressed in free catalog clothing and accessories, no uploads (an exception to the built-in-only rule, for avatar items only); every outfit's intended look is judged visually by a Sonnet subagent (the user's rule). Customers fill the place to feel busy (up to about 30–40, fewer as real players arrive so players always get seats): they arrive by lift, are seated, eat, chat, pay and leave, some dance in ECLIPSE and sit in UMBRA. Staff: host and servers, grill cooks and kitchen, bartenders, DJs and club staff, in brand uniforms. Pathing uses the navmesh at radius ≤ 5 across floors (G1). | NPCs run a full evening without getting stuck; captures; server frame time measured. |
| 6b | Food loop | A tablet menu at the seat (meat sets, banchan refills, rice and stews, drinks, desserts) sends orders to the kitchen's ticket rail; staff carry trays to the table; raw meat is grilled by the player (browns, flips, burns); food and drinks are held and eaten with animations; pouring and a group toast; free banchan refills. Food is free. | A playable order → deliver → grill → eat loop in Play mode with NPC and player staff. |
| 6c | Roles, progression, social | Simple player staff shifts (clock in as server, cook, bartender, host or DJ; uniform; task prompts) replacing an NPC of that role; moon points for meals, shifts and visits, spent on cosmetics only; DataStore saves points, cosmetics and stats; UMBRA discovery badge and secret cocktail list; party seating and private-room booking; club dance emotes on the beat; photo mode; music sliders. | Multi-player test of shifts, saving and social features. |
| 7 | Performance, playtest, publish | Part count and draw budget, streaming, multi-player playtest, fixes, publish. | User sign-off. |

## Between phases

- An independent Fable re-review of the fixed plan, before phase 2 locks the
  geometry.
- Builder prompts saved as `docs/prompts/NN-<phase>.md`.
