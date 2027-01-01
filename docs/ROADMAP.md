# Roadmap

## Brief 93, Private Residence 1
[Items 64–116](prompts/93-residence-detail.md) were saved and published by the owner. The owner also published items 117–126 with the mirror issue open. These cover the exterior blackouts, private doors, mirrors, media defaults, cleaning routes and the Studio A wall.
The [director handoff](DIRECTOR-HANDOFF.md) tracks installation and review.
The new work includes the upper library, pool, hall, bedrooms, curtains,
sound, service robots and game-wide desktop walk-on seating.

Items 60–61 cover the third residence detail pass and removal of apartment
pickups. [Brief 88 item 15](prompts/88-hud.md) keeps a fixed margin between
visible controls on the right side of the HUD.

[Brief 93](prompts/93-residence-detail.md) is installed in MOONLIGHT Edit.
Four galleries and a continuous 4 m route connect the five suites, east
winter garden, library, spa, dining and screened entertainment rooms.
The garden bridge, library gallery and primary retreat sit beneath the
retained roof. The west bathing court has a recessed 25 m pool, hot tub
and cold plunge. [Brief 92](prompts/92-residence.md) supplies the original
structure and hall.

The lift displays use 167 for the existing landing. The camera follows
the cabin transfer. [Lift review](reviews/93-lifts.md) and
[interaction review](reviews/93-runtime.md) passed offline after corrections.
The [interior review](reviews/93-interior.md) covers the second pass,
including room approaches, carved furniture, floor borders, artwork,
and roof collision. Item 56 authorizes Play after installation.

[Items 58–59](prompts/93-residence-detail.md) passed Play. The owner reported publication.
Matching floor pieces removed 4,506 active parts. The [independent review](reviews/93-optimizations.md)
covers prompt, door and mirror updates, planter and curved seat construction
and the unchanged lighting.

## NARAE follow-up, 29 December 2026

[Brief 91 item 43](prompts/91-data-centre.md) covers the 3,388 small fibre fittings.
The [Play comparison](reviews/91-rack-play.md) supports activation on the client.
The [geometry review](reviews/91-rack-rendering.md) identifies separate opportunities
for Edit and Play. The saved rack geometry stays intact.

The [matched night comparison](DIRECTOR-HANDOFF.md) confirmed that the rack
aisle appeared brighter in TestPlace2. Both test places received the
53 checked MOONLIGHT lighting fields in Edit. Follow [place setup](ops/place.md#approval-and-saving)
for every future test place. TestPlace2 also matches 100 nearby GUST lights.
TestPlace3 has the data centre for door tests but lacks the surrounding GUST
assemblies. The [door change](reviews/91-door-distance.md) landed at
6c99695a8 with 84 passing suites.

The owner confirmed saving MOONLIGHT after the [targeted lighting](reviews/91-staff-light.md)
and door update, then again after the three illuminated [sand tables](reviews/91-tables.md)
and staff were installed.
The ambient staff scripts place three [humans](builders/routines.md)
and twelve [robot inspectors](reviews/91-robot-sol.md).

## GUST data centre

[Brief 91](prompts/91-data-centre.md) covers construction, passenger stop
152 NARAE, the local rack lift and automatic operations doors. The owner
confirmed publication of the [overhead network](reviews/91-grade-10.md)
and later the four grounded zones with 12 automatic crossings. See the
[director handoff](DIRECTOR-HANDOFF.md#brief-91-delivery) for MOONLIGHT
delivery. In-game AI and drink interactions stay deferred.

## Priority one for the next session

Plan, implement and verify fixes for the [26 December engineering audit](reviews/astra-persistent-4437a1708-20261226T054101Z/summary.md)
before resuming other roadmap work. See the [director handoff](DIRECTOR-HANDOFF.md#priority-one-for-the-next-session)
for scope and evidence. [Brief 90](prompts/90-audit.md) is in progress.
The [register](reviews/astra-persistent-4437a1708-20261226T054101Z/remediation.tsv)
preserves original IDs and separates planned changes from verified fixes.
The [impact ranking](reviews/astra-persistent-4437a1708-20261226T054101Z/triage.md) covers all 525 findings. Prioritize
progress, earnings and blocked gameplay, then recurring runtime costs ahead
of minor bugs. Keep the goal writer and DJ settlement activation on hold.
The fourth batch covers repeated sky-car, guard, rain, dining, HUD and profile work,
legacy gift recovery, purchase refusals, DJ earnings and listener reads and safer construction procedures.
[Retry evidence](reviews/astra-persistent-4437a1708-20261226T054101Z/grant-replay.md)
shows why overlapping writers and lost replies still block activation.
See [offline comparisons](reviews/astra-persistent-4437a1708-20261226T054101Z/performance-ideas.md) for measured work counts.

The order of work from the vertical slice to a published game. Each phase
runs in its own builder session, started from a prompt written by the
director session; the director reviews the result before the next phase
starts. Binding rules are in `HANDOFF.md` and `Workspace.README`.

## Every phase

1. The director writes the phase prompt (kept in `docs/prompts/`).
2. The builder session reads `HANDOFF.md`, `BUILDER.md` and the full
   `Workspace.README`; its questions go through the director, and an answered
   brief is a standing yes within its scope.
3. Layout changes go through `plans/render_plan.py` first; both checks must
   pass (column clearance and walkability), then `plans/export_luau.py`
   regenerates `studio/build/Plan.luau`. Generated files are never edited by
   hand.
4. The builder reports: a few showcase captures, measured clearances in the
   built geometry, snapshot rows against the `.sums`, the gates (locks, joints
   and coplanar), new or changed values, and the commit hash.
5. The director reviews:
   - re-runs `render_plan.py` and `export_luau.py` and diffs the outputs
     against the repo;
   - reads the place independently (a Sonnet subagent): snapshot rows against
     the `.sums`, the locks gate, unanchored parts, the joints and coplanar gate;
   - judges the captures against the design language;
   - checks `DECISIONS.md` and `HANDOFF.md` are current
     ([`ops/review.md`](ops/review.md)).
6. The director gives a verdict: pass, or numbered fixes sent back to the
   builder (repeat 4–6).
7. The builder commits, merges into main and pushes as it goes (the standing
   yes); the director records the verdict in the phase's row.

## Phases

| # | Phase | Scope | Gate |
|---|---|---|---|
| 0 | Vertical slice | Bay x 104–200, y 0–104 plus the portal strip to y 112: column B1, decks above and below, façade fins and glass, oak raft with two 6-seat grill tables, portal opening, terrace grill, lawn, cabana, lighting. Plan data exported to `Plan.luau`; palette and slice details in `Kit.luau`. | Director review passes; user approves the look. |
| 1 | Kit lock | Turn slice pieces into templates; promote approved `Kit.Detail` values into `render_plan.py` constants; settle table-top and seat heights for R15 (README §19); draw the fins in the plan the way they are built; reconcile kit inconsistencies (mullion depth, light-carrier thickness); one builder places everything from `Plan` + `Kit`; freeze palette and Lighting after those decisions. | **A:** the builder, reading only `Plan` + `Kit`, rebuilds the slice beside the original with an identical snapshot (every part and light). **B:** after the approved changes, the snapshot diff against A contains only changes traceable to the changed constants. |
| 2 | Full shell | Whole plate, both floors: columns, cruciform, decks, core, lifts, stair and void, light shaft, façade, glass lines, portal openings, portal-end balustrades and invisible walls, partitions, room walls. Also done here (user's choices): the portal soffit light lines for the full length, the lower-floor lift lobby. **Done 2026-10-27.** | Avatar walk from spawn to every walkability target; built clearances match the plan. |
| 3 | Main floor fit-out | Hall, host desk, DJ, water channels, lounge, dining rafts and tables, terrace grills, lawn, cabanas, garden lounge, east wing, kitchen. **Done 2026-10-28; director review: pass.** | Walk test; captures per zone; checks pass. |
| 4 | Lower floor fit-out | Glass bar, communal grill, bar lounge, private rooms, club (two-stage door, sunken pit, DJ platform, VIP ledge), speakeasy and hidden door. Scope changes (the user's, DECISIONS U1–U17): UMBRA redesigned dense, teal and gold (round tables, coffers and chandeliers, rugs, 3-wide aisles, organic clusters of 4 × 4 lounge chairs); the lower facade along ECLIPSE (north, east) and UMBRA (east, south) opened to black-tinted EclipseGlass with no wall behind; the ECLIPSE strips' loop motion and working swing doors built now. **Done 2026-10-28; director review: pass.** | Walk test including pit and VIP risers; captures per zone; checks pass. |
| 5 | Context, lighting, sound | Split in two (the user's choice). **5a** context: the skyline (10 signature towers in 11 slots), Moonlight's own tower above and below the junction, air taxis. **Done 2026-10-28; director review: pass.** **5b** lighting (per zone, plus the context's lit elements) and zoned sound: built 2026-10-28 (Realistic, 201 lights, zoned sound with the club muffled outside its doors, music-driven ECLIPSE strips). **Done 2026-10-28; director review: pass.** | Captures at each zone; one warm colour temperature; frame budget holds. |
| 5c | Detail refinement | A high-detail pass before gameplay (the user's request, 2026-10-28): every piece of furniture refined with generous extra block detail ("the furniture looks extremely simple"), better table placement, added furniture and props in every zone, the lower floor's BBQ seating denser and lit, the club's moving-head rig, subtle door lights, restrooms, signage and effects. Brief: `docs/prompts/08-detail-refinement.md`. Run as three phases (the user's choice), each reviewed and committed: **5c1** ECLIPSE (b2; **done 2026-10-29, 5839c3a; director review: pass**: the corona ceiling, blue lasers on bursts, table pucks, the violet/blue wash with haze and mist; brief 08 items 6–17); **5c2** HWA lower and UMBRA (b1; **done 2026-10-30, 802f7c6; director review: pass**: plan columns 2097/0, rings 324/0, walkability 102/102 and 169/169, SVG and Plan.luau identical; live Building 27785 / 107815809 and Context 8930 / 717132973 row for row equal to the .sums; locks 4200/4200 and 8794/8794; 0 unanchored; follow-ups in brief 08 item 25); **5c3** the main floor and everything else (b2; **done 2026-10-30, 98dba58, rows b816e3c; director review: pass**: live Building 51347 / 904244168 row for row equal to building.sums; locks 5745/5745 and 8794/8794; 0 unanchored; joints 0 open and coplanar 0 open in Studio; lift lobbies free of menu and restroom signs; UMBRA teal and royal clusters; brief 08 items 22–29, items 30 and 31 live at 9df3cd7; item 32 (room 4's east-bay light, one exit-sign style, the fins trimmed; the I10 note closed as code-only) live at 4abef10, rows 51566 / 5952460, joints 0, coplanar 0, locks 5,905/5,905 in Studio). | Both plan checks pass; captures per zone against the phase 3 and 4 cameras; total parts (Moonlight + context) at most 80,000 (the user's cap, 2026-10-28); raised to about 250,000 with streaming for 5o (the user, 2026-10-30). |
| 5p | Preview publish | **Skipped for the first release (the user, 2026-10-29: "Skip prep, publish now"; against the rec of b2 running brief 10 first): the user publishes 5c1's place as is, and brief 10's cleanup and checks run later as an update.** The user, 2026-10-29: "I said build for deploy because I want to publish ASAP". Right after 5c1's commit and the director's review (the user's answers: 5c1 then publish (rec); **public right away** (against the rec of a private test first); clean up (rec)). Remove the build leftovers from the place (the ServerStorage `Building_*` backups, the Rojo session lock, test attributes and test-only instances), check the publish settings and the client (spawn, streaming, console errors, a frame check), and hand the user a short publish checklist; the user publishes from Studio. 5s, 5c2 and later phases continue afterwards and ship as updates. Brief: `docs/prompts/10-preview-publish.md`. | Leftovers removed and the snapshot unchanged; a clean Play run with no errors from the place; the user has published. |
| 5j | Joints and trim alignment | (the user, 2026-10-30: "Add in a phase to correct these trim misalignments or parts not connecting. Things like glass side rails and glass divider walls are not actually meeting at corners or angles, leaving gaps or weird misalignments. Also ensure a rule that this issue doesn't happen again".) Every linear member (glass side rails, glass dividers, walls, trims, nosings, LED strips, cove lips, edges) meets flush at its corners and ends. A Kit joint helper builds runs from corner points, and a joints gate (`studio/gates/joints.luau`) fails end gaps and out-of-plane offsets. Audit the whole Building and fix the offenders through their constructors. Gate and helper written offline now (b2); place work after 5c2's commit and before 5c3's build. Brief: `docs/prompts/12-joints.md`. Builder: b2. **Done 2026-10-30 with 5c3 (98dba58); director review: pass** (joints 0 open of 3518 members in 184 families, coplanar 0 open, read independently in Studio; DECISIONS 5j-17 to 5j-48). | joints.luau 0 offenders; locks gate passes; snapshots at the phase start and end; showcase captures of the fixed corners. |
| 5s | Structural lock and lean snapshots | A quick phase between 5c1 and 5c2 (the user's request, 2026-10-28). The building's shell (floors, slabs, columns, walls, façades, glass, stairs, core) and the context towers are `Locked` at build time by one Kit rule, so they can't be dragged by accident in Studio; furniture, props, lights and moving pieces stay selectable. Snapshot gates become per-model count and checksum rows computed in Studio, with any diff also done in Studio against the backup copy; the repo keeps checksum tables instead of the full snapshot text. Brief: `docs/prompts/09-structural-lock.md`. Builder: BA1. **Done 2026-10-30 (127e721, b1); director review: pass** (live, read-only: Building 13551 / 766342801 and Context 8930 / 717132973 row for row equal to the .sums tables; locks gate 2983/2983 and 8794/8794 locked and anchored, 0 non-structural locked; 0 unanchored). | The locks gate passes; the new checksum totals equal the old full snapshots; the per-model checksums don't change across the lock rebuild; the slice is exact. |
| 6e | ECLIPSE life | Right after 5s, alongside 5c2 (the user, 2026-10-29). 12 club NPC dancers and Hina the NPC DJ, always present, cycling dance pit (2–4 min) and seats (1–2 min), in unique Roblox-made looks; 8 keyframed dances and Hina's loops as uploaded animations (an exception to the built-in-only rule; Claude constructs them, the user uploads); player dancing in ECLIPSE only (HUD button, move picker, 0.5×–2× speed slider); camera shake in the club, strongest in the pit, on the beat and drops, with an on/off switch. Pulled forward from 6a (club NPCs, ECLIPSE dancers) and 6c (club dance emotes). Brief: `docs/prompts/11-eclipse-life.md`. **Done and published 2026-10-30 (e18ea0b; record `docs/detail-notes/6e.md`); the gates pass in Play; code-reviewed (standards and spec), corrections applied.** The user's changes in Play (DECISIONS 6e-16 to 6e-28): NPCs 1.2×, dancers drift and are pushable, walking keeps a dance. | `luau-analyze` clean; the 13 `.rbxmx` files import and play on R15; one short Play: 13 NPCs in their looks cycling pit and seats, none stuck long, Hina at the decks, the HUD only inside the club and every move at 0.5×, 1× and 2×, the shake strongest in the pit and absent outside; console free of errors from these scripts; the Building snapshot unchanged. |
| 5o | Ground city, elevators, Sky Garden | The user's interview (2026-10-30): a ground-level base district with original 2100 EVs and pedestrian NPCs; all 11 towers and the own tower at full detail down to the ground; all 6 passenger lifts working (call buttons, per-car floor displays, shared dispatch, a short seamless ride, a black-and-brass HUD) to G, 150, 151 and 181; JunctionAbove becomes the Sky Garden and observatory at high detail. The part cap rises to about 250,000 with streaming. Offline prep by b1 now; place work after 6a. Brief: `docs/prompts/15-outdoors.md`. **Offline work done 2026-10-30 (b1, branch `5o`; DECISIONS 5o); a test build in TestPlace2 about 147k parts; the place work pending after 6a** (`docs/detail-notes/5o/place-runbook.md`). **Done 2026-10-30, a3cd660 (b1; brief 15 items 1–17, the lean gate); director review: pass** (b3's release-check §0, independent of b1): Building rows byte-identical to building.sums (51566 / 5952460); locks pass on the Building, the Context and the District; 0 unanchored; 147,590 parts of the 250k cap; FallenPartsDestroyHeight −2040 and streaming on; no leftovers; the one-player release Play run passes (lifts flush, the HUD, the street and the garden, NPCs riding the lifts). Open: brief 15 item 17 (b4). | Plan and context checks pass; the locks gate; the Building's joints and coplanar gate offline; one short Play run (ride G, 181, 150, 151 with the HUD, the street and the garden, the console); three showcase captures (DECISIONS 5o-29). |
| 5g | Ground level polish | After the publish (the user, 2026-10-30: "I would like to get the game in publish state, then we resume on further development and fixes. I would like to bring the ground level up in detail and polish as is observed in HWA"). Bring the G street district, the tower bases, the shops and the G lobby up to HWA's level of detail and finish. Design by interview after the publish. Also queued for after the publish: ECLIPSE's lights lagging the music's transitions (b3 measured about 530 ms on the old live ClubRig drop detector's 0.6 s / 4 s averages; that detector is replaced: mapped tracks read per-track cue maps against the player's TimePosition and the heads read TrackCues from TrackData; brief 61 item 237 measures the current lag), b2's optional exit-sign questions; and the Sky Garden's lit ceiling art (the user, 2026-10-30, with a reference photo, `reference-images/sky-garden-lit-ceiling-art.png`: "bright visual art decor on the ceiling of a tower ... I would like something like this in the Dalbit tower garden upper junction"): a large backlit painted ceiling over the Sky Garden at 181, glowing at night over the columns and guards. It is an exception to README §1's no-neon and one-warm-colour rules, The user's answers (2026-10-30): on the **soffit over the Sky Garden** (the underside of the structure above the garden at 181, over the terrace edge and the observation deck, glowing out over the city); a **Korean ink landscape** (sansuhwa mountains and mist in ink washes with a few warm accents; against rec: painted maple branches); **glowing at night with a slow drift** (a softly lit painted ceiling by day, glowing from dusk with the city lights, its colours breathing over minutes); built as a **parts mosaic** (a grid of thin glowing tiles, no uploads). | Set at the interview, lean (one Play run, a few captures). **Done 2026-10-31 (live from main f5de827; DECISIONS 5g-21 to 5g-25).** |
| 5q | Quality of life | The user's interview (2026-10-30), docs/prompts/18-qol.md: player settings (volume groups, reduce motion, mobile sprint), lift-hall directory boards, staff tools (music, crowd level, announcements, event mode), a loading screen, sit on any seat, an emote wheel, photo mode. b3, b4 and b2 after their current queues. **Done through brief 18 item 66 (the eighth publish, 2026-10-31); brief 19 cleared the open list.** | |
| 5d | Atmosphere: sound, time of day, weather | After 5c3 (the user's choice, 2026-10-28), over the finished furniture. Features: zone playlists (3–5 library tracks each, server-timed so every player hears the same moment), built so a phase 6 player DJ can skip and pick in the hall and ECLIPSE; a sizzle at every grill table; crowd walla; door and object sounds (swing doors, bookcase creak, lift ding, chairs); material footsteps; kitchen bustle; the city at the portal (air-taxi hums with the taxis, far traffic, gusts); ECLIPSE's bass felt quietly in HWA and UMBRA; UMBRA's fire and record crackle. Bugs to test and fix: phasing and clipping where one track plays on several emitters (walk-listen each zone); leaks between floors; late-join sync of track position, muffle and door state; muffle edge cases (vestibule, doorway, respawn, rapid door cycling); a known leak the user heard (2026-10-28): "I can hear club music in the outdoor hallway section" (the user's correction, 2026-10-30: "outdoor hallway" means the main BBQ floor's exterior section open to the outside, the open-air wind portal and terrace, on the floor above the club). Locate the spot with the user, trace which emitter reaches it and why the muffle misses it, then fix it and add the spot to the walk-listen; a dead spot the user found (2026-10-29): "south west corner of club has no speaker and is muted". Give ECLIPSE's SW corner a source (a speaker fitting and an emitter, in the club's design) so the music reaches it at club level, and add the corner to the walk-listen; a camera mute the user found (2026-10-29): "placing the camera right against the floor in general can cause the music to mute - especially noticable in the club and the dance floor". Reproduce it (zoom the camera down onto the floor in each zone, and on ECLIPSE's dance floor and pit), find whether the listener position follows the camera into or under the floor so the occlusion or muffle reads it as outside the zone, fix it (for example a listener tied to the character, or a floor-height clamp), and add it to the walk-listen; emitters under streaming (with phase 7). Player volume sliders come with the phase 6 UI. Time of day and weather (the user's choices, 2026-10-28; they change the frozen Lighting with the user's yes): a slow dusk-to-night cycle (golden hour → blue hour → night over about 30–45 minutes, then a short skip back), server-shared with a staff override for events; through dusk the city's lights come on, interior lights adapt, and exposure, ambient and haze follow the time; clouds below the junction and occasional rain on the glass. **Done 2026-10-30, d82a943 (b3; brief 13 §5 items 1–17); director review: pass**: live Building 51400 / 749058634 equal to building.sums; locks 5745/5745 and 8794/8794; 0 unanchored; the saved Lighting still the frozen golden look; listener at the Character; no bass copy, sit sound, HOLD or RESUME left; Play-tests 3 and 4 and the track-change re-check pass (docs/detail-notes/5d/playtest-3.md). For the user: the playlist, small-sound and rain auditions. | Walk-listen per zone with notes; every leak and sync test passes; snapshot audio lines traced. |
| 6a | NPCs | The user's gameplay interview (2026-10-28) is the design; phases run NPCs first (the user's choice). Roblox R15 humanoid NPCs dressed in free catalog clothing and accessories, no uploads (an exception to the built-in-only rule, for avatar items only); every outfit's intended look is judged visually by a Sonnet subagent (the user's rule). Customers fill the place to feel busy (up to about 30–40, fewer as real players arrive so players always get seats): they arrive by lift, are seated, eat, chat, pay and leave, some dance in ECLIPSE and sit in UMBRA. Staff: host and servers, grill cooks and kitchen, bartenders, DJs and club staff, in brand uniforms. Pathing uses the navmesh at radius ≤ 5 across floors (G1). **Done 2026-10-30, 86912d9 (b4; brief 14 §5 items 1–7); director review: pass**: the Building unchanged at 51566 / 5952460; locks 5905/5905 and 8794/8794; 0 unanchored; all 16 DalbitNpcs modules and the house client in place; the 12 animation ids in Kit; no NPCs saved in Edit. Play run (Sonnet, about 25 min): parties seat, eat and leave, the bench slide, staff loops, the club walk-back, 35 NPCs with one player, a clean console; the outfit look-check passed 100/100 in TestPlace. For the release check: 7 NoPath set-ontos (4 cleared by 5o's lift front spots), the long window-bench glide, two players. | NPCs run a full evening without getting stuck; captures. |
| 6b | Food loop | **Designed 2026-10-31 with design1 (`docs/detail-notes/6b-design.md`); split 6b1 (the core loop at grill tables, brief `docs/prompts/22-6b1-food-loop.md`, builder2: groundwork started) and 6b2 (the reach, extras and celebrity visits, brief `docs/prompts/23-6b2-reach-and-celebrities.md`, builder4); the gate is tested with NPC staff (decision 10).** Original scope: a tablet menu at the seat (meat sets, banchan refills, rice and stews, drinks, desserts) sends orders to the kitchen's ticket rail; staff carry trays to the table; raw meat is grilled by the player (browns, flips, burns); food and drinks are held and eaten with animations; pouring and a group toast; free banchan refills. Food is free. | A playable order → deliver → grill → eat loop in Play mode with NPC and player staff. |
| 6c | Roles, progression, social | **Designed 2026-10-31 with design1 (`docs/detail-notes/6c-design.md`); brief `docs/prompts/25-6c-progression-and-roles.md`, builder5: 6c1 saving and the shop now, 6c2 shifts and social after 6b1's jobs.** Original scope: Simple player staff shifts (clock in as server, cook, bartender, host or DJ; uniform; task prompts) replacing an NPC of that role; moon points for meals, shifts and visits, spent on cosmetics only; DataStore saves points, cosmetics and stats; UMBRA discovery badge and secret cocktail list; party seating and private-room booking; club dance emotes on the beat; photo mode; music sliders. | Multi-player test of shifts, saving and social features. |
| 6b3 | Hand-steered eating | **The first task of the next director session, after the 2026-10-31 batch closes (the user). Brief: `docs/prompts/31-6b3-hand-eating.md` (tasks 6b3-0 to 6b3-F, ready to dispatch). Runs in parallel with 6c2, in waves 0 to 2 with contracts C1 to C8 and the chokepoints listed in the brief's "Work order" section.** Spec: brief 22 item 43 (`docs/prompts/22-6b1-food-loop.md`, the user's interview of 2026-10-31) and item 42 (servers carry a visible tray). Seated, the mouse moves your arm and the hand follows with its utensil (picked by item, auto-swapped at the tool rest); click to pick, click to place, right-click returns; snapping, topmost first, a warm outline on the item under the hand and on valid spots, with a landing ghost; eat by bringing the hand to your head. Grilling: strips cut with scissors, ~20 s a side, flip by re-placing, burns, flare-ups on fatty cuts, grill sides, a dirty grate swapped by servers, stew boiling down. Drinks: hold-to-pour with spills (-5 MOON at the 3rd), straight from the soju bottle, somaek, a steel water bottle (cups, flare-ups, stew, chaser). Ordering by tapping a device on every table (no prompts), under two table classes, Assigned (members order) and Open (anyone orders), with every surface classed (brief 22 item 44). Tipsy: 4 compounding levels for players and NPCs. NPC diners run a scripted routine. CHEF +10 MOON. Everywhere food is served.<br>**Split (proposed; confirm with the user first).** Task 6b3-0 CONTRACTS, one owner (whoever owns the 6b contract at dispatch), in `docs/detail-notes/6b/interfaces.md`: (1) the Spot schema, every placeable spot with its capacity and what it accepts, your own mouth included; (2) the hand intent protocol replacing the Act remote's arguments (pick, place, return, eat, feed, pour-hold, cut, dip) and the smoothed, low-rate replication of the hand's position; (3) the held state (utensil, piece or wrap contents, dipped, fill); (4) Grill v2's piece record (strip and cuts, last placer or flipper, flare-ups, grate dirt); (5) the tipsy events and levels; (6) the new service jobs (tray carry, wipe a spill, grate swap, water bottle, scrap dish, scorched pot); (7) the MOON hooks (CHEF +10, SPILL -5, a debit in 6c1's profile). Then in parallel, each task one owner: 6b3-A HAND CLIENT: the client hand (the IK arm following the mouse, hidden cursor, snapping, glows and ghost, phone taps, a LEFT-HANDED setting); 6b3-B EAT V2: Eat v2 on the server (utensil swaps, pour-hold and spills, feeding, wraps, dip, scrap dish, food back on stand, drinks exempt); 6b3-C GRILL V2: Grill v2 and the stew (pure Luau, offline-testable); 6b3-D TIPSY: tipsy (the state machine, screen effects off under REDUCE MOTION, cheeks and walk); 6b3-E NPC DINING: NPCs (the scripted dining routine, tipsy walking, the new jobs); 6b3-F CONTENT: content (new dishes and glasses, garlic and mushrooms on the menu, a shot glass at every place, the sound and animation lists), the one task needing a MOONLIGHT turn. Dependencies: 0 before all; A and E build against 0's stubs and test against B and C; D's NPC walk joins E; F's Build waits on a MOONLIGHT turn.<br>**Bottlenecks:** the contracts block every stream; B and C are the critical path (A and E can build against stubs but test only against them); Eat, Interact, Grill and Life.server each get one owner, and other streams go through them; the user uploads the sounds (sizzle, clinks, pour, crunch, sip, hiccup, exhale) and any new animations (the user, 2026-10-31: animations are permitted, e.g. the hiccup hop, the chaser relief, the scissors cut, the tipsy wobble walk, the NPC dining routine; built as .rbxmx under studio/anim/out per the upload rule); the hand's movement itself is an IK arm (IKControl following the mouse), never an animation; SPILL waits on 6c1's turn for a MOON debit; Build changes wait on serial MOONLIGHT turns; feeding, contested grabs, pouring for another and the toast need a scripted second diner in Play; the hand's replication rate is set in the contract. | One Play run per stream on its test place with a scripted second diner; captures of the hand, glows and a full grill cycle. |
| 6d | Bugs, food tools, HUD fixes | The 2026-11-01 sessions: brief 35 (the hand follows the mouse), brief 36 (the HUD pass), then the bugs-and-tools session: HousePrompts, the deferred Play checks and the look round, the bug list, brief 37 (food and drinks as tools, tipsy as a level), living photocards, the bigger drone show, brief 38 (the booking trail), brief 39 (the build version in STAFF), the STAFF, HUD and NPC efficiency reviews and their fixes, the flying trays, lost orders. **Done 2026-11-01; published at 540a7724; brief 38 (5b3f5410) live in MOONLIGHT, not yet published.** Open items: `docs/DIRECTOR-HANDOFF.md`. | One short Play check per merge candidate. |
| 6e | Review fixes | The 2026-11-01 review-fixes session: the external review of 9b0b363f triaged with the user (14 groups picked, all fixed: cheating holes, table switch, staff jobs, ordering dead ends, MOON saves and the spend lock, rate limits on every remote, toast MOON, leaks and stalls, the grill strip, the gate's crash check), the soju and beer bottles as tools (brief 37 answers 147-153), the SkyCeiling rebuild, the hotbar picture fix. **Done 2026-11-01 at main 10bda64b.** Open items: `docs/DIRECTOR-HANDOFF.md`. | One Play check per candidate, on a test place, before main. |
| 6f | ECLIPSE show control | Brief 41 (`docs/prompts/41-show-control.md`, answers 1 to 26): every head scene (16), the lasers, halo and room through the new show core, the beat consumers, continuous song registration (analysis only), one generic venue runner for more than one venue (ECLIPSE live, the Seoul stadium `hanmadang` dormant). **Done 2026-11-03: main b954bcd0; the ClubRig build turn live in MOONLIGHT and saved (trial diff empty, rows = building.sums, FALL_Z -2085); look round approved on the 8-item TestPlace Play (answer 26).** **Item 20 done 2026-11-03 (answer 27, no Play): main 1cc0c6ce, live through Rojo.** Every ECLIPSE room family runs through the show core behind its own Kit switch, all on: lasers, halo loop, haze, CO2 and confetti, strobes, wash, LED walls, glass lines, door leak, VIP inlay; BASELINE keeps today's room. rave.sh 96/0. | None. |
| 6g | Seoul 2100 stadium and towers | Brief 42 (`docs/prompts/42-seoul-2100.md`, answers to 149): the 한마당 CONVERGENCE stadium with its three-lobed oak and steel roof, the three towers (바늘 NEEDLE, 바람 GUST, 하늘문 SKY GATE) with lobbies, terraces and sky floors, the technical levels below the street, the site and district, the stadium show on ECLIPSE settings. **First pass live and published 2026-11-03: main aebe847b; DalbitSeoul 176,027 parts (roof 49,896, towers 64,563), Workspace 376,813; locks 0/0; shipped with checks deferred (answers 148, 149).** Pass two: the post-delivery list (`docs/DIRECTOR-HANDOFF.md`). **Brief 43 live 2026-11-04 (main d837fd3b, its own DalbitSeoul rebuild): the lossless part cleanup (2,310 joined, 66 hidden), the roof lowered (edge gap over the drum halved: crown underside 117.5, centre 169.5, springs 93.4), five LED rings three times as thick with 96 new heads; DalbitSeoul 175,940, Workspace 376,726, locks 0/0. Brief 44 live 2026-11-04 (main dd53a924, through Rojo): stadium lamp cones to the floor (35 degrees, 6-beam rings) with floor patches, lasers 5x at full brightness, haze on the music's energy.** | Pass two fixes; the user's look at the cones (round, not edge-on). |
| 6h | Stadium leftovers, lasers, STAFF dashboard | Briefs 50 to 54 (2026-11-07): the leftovers (50), lasers with a geometric anchor (51, items 1 to 93), the outside fixes (52), the DJ podium for 4 DJs (53), the STAFF dashboard and Hanmadang naming (54). **Live 2026-11-07:** the roof rebuild, brief 52, the Site beds, brief 54, brief 50's runtime items, brief 51 slices 0 to 4 and 6. **Open:** brief 51 slice 5 onward, brief 53. State: `docs/DIRECTOR-HANDOFF.md`. | One Play run per venue after the laser switch; a set-swap Play for brief 53. |
| 6i | Stadium queue | Brief 59 (`docs/prompts/59-stadium-queue.md`, 2026-11-10, director-1): the crowd fills in about 2 min from the stage out (item 1); the laser clean-up, bar units on all four sets and the Edge posts (item 2); the fork foot (item 3, already live); the roof's arrival mouth mirrored about 270 with a level return onto SKY GATE's portal column (item 4); a bronze tie through the forks' 42 crossings onto the tower faces (item 5). **Live 2026-11-10, all five items.** Items 4 and 5 from ed27c03b (Seoul plan f85c90af14d0; Stadium 16,829, Towers 70,475, Roof 55,685, Production 11,728 parts). State: `docs/DIRECTOR-HANDOFF.md`. | One error-gated Play per batch: items 1 and 2 in TestPlace and MOONLIGHT; items 4 and 5 rehearsed in TestPlace2, then in MOONLIGHT, all PASS. |
| 6j | The three towers in the stadium's language | Brief 60 (`docs/prompts/60-tower-redesign.md`, 2026-11-10, director-1): the three Hanmadang towers rebuilt as bold near-black slate monoliths: GUST's pinwheel, NEEDLE's obelisk with buttresses and pagoda tiers, SKY GATE's gate. A techno-modern Korean layer (eaves, gongpo, lattice screens, red seals) in a Blade Runner 2049 palette; a shared tower kit, then the towers in parallel. Designed by massing models (`docs/ops/massing.md`). **Live in MOONLIGHT 2026-11-11** (train 37ce675e, SeoulPlan ea47fef26d93; b2 and b3): 404,613 parts; all seven sections grafted; the Play passes on the essentials (b2's playtest afd2a904); 10 Roof FAILs shipped as warnings and the code-quality gate moved to the second pass (the user). **Second pass** (deploy.md): the Roof warnings, the partial looks, the suites list, the gate. Follow-ons: the towers' interiors (item 17), MOONLIGHT's move into GUST (item 18): turn 3 live 2026-11-13, turn A (brief 67 L1+L2, the sizzle, ECLIPSE 16.3 dB down) on main 5bd096d22; the interior hall and park design v3 accepted (brief 66 answer 21.29, gust-hall-66-design 34337d6a7, about 4,065 parts), built by gust-hall in seoul-facades. | The kit's sample bay for the user's acceptance; one rehearsal and Play in a test place; one look round. |
| 6k | Monetization and player shifts | Brief 61 (`docs/prompts/61-monetization.md`, 2026-11-10, m1): MOON stays earnable; Robux passes (VIP, Double MOON, Gift Robux items, Photo extras, Bartender, Chef, DJ), developer products (MOON packs, Gift MOON, the premium line of 12, the drone show and ECLIPSE confetti moments), a STORE tab in the MOON panel, VIP booths first, photo filters and frames, and player shifts (6c2) with the skilled roles unlocked by MOON or a pass. **Paused 2026-11-11: store, shifts and roles, retention, NEW IN SHOP, tableside (offline part) and the mesh switch live, not Play-tested; MIX WIP; uploads with the user; state in `docs/M1-HANDOFF.md`.** | One Play run with test purchases, a scripted second participant and a shift in each role. |
| 6l | Briefs 70 to 81 | Session dir4 (2026-11-16/17), resumed by dir5 2026-11-17: 70 deferred review fixes and the PlayKit (quality); 71 order progress and 73 grill capacity (food); 72 table meshes (meshes; item 17 NPC bites npc-clock, item 18 drink vessels food); 74 eating depth (food, quality); 75 sky-car exit and 80 HEIGHT readout (sky-car); 76 laser patterns, 77 stadium brightness, 78 camera shake (lasers); 79 GUST park light and 81 old-site junction storey (gust). **Live:** q70 fixes through q70-batch (33983bd86). **Open:** the rest; state in `docs/DIRECTOR-HANDOFF.md` and each area file. | One Play per area batch in its test place; MOONLIGHT turns for q70-ledge/dupes/buildperf, gust and sky-car's Kit rebuild. |
| 7 | Performance, playtest, publish | **Stopped by the user 2026-11-06. Brief45 implementation delivered to MOONLIGHT via Rojo at43f0dd24; user save/publication pending.** Saved scene numerics replace expensive client warm-up. Isolated34/current168-plan preparation:91.061s baseline to4.816s envelope, zero expensive family planners; natural-arrival improvement unmeasured.44venue/track pairs,68modules,47.824MB source. Source review clear; Rave97/focused60/RaveShow19 and zero-new-debt quality pass.10unchanged geometry failures remain. Geometry/streaming unchanged. | Live current/next integration remains unverified because the MCP probe could not see active registries; follow-up canceled before Studio access. No further work without user request. |

## [Brief 89](prompts/89-dining-highlight.md) — Dining highlight

A thin brass ring follows the player's aim on their own tabletop while holding food or a drink. A placement preview hides the ring. The cue is local to the player and leaves placement, item highlights and dining actions unchanged.

Landed at `2f0ebc489`. All eight selected suites and the quality gate passed. TestPlace confirmed seated and standing aim at a grill table, preview switching, placement and individual highlights. A drink from the round booth was unavailable, so its own-table ring remains unverified.

## [Brief 88](prompts/88-hud.md) — HUD and UI redesign

[Design proposal](ui-spec/88/plan.md) and [mockups](ui-spec/88/overview.html) approved, including the typography across the full HUD. Shared controls and feature screens are implemented. Focused desktop and simulated phone Play passed in TestPlace. The user approved delivery to MOONLIGHT. See the [brief handoff](ui-spec/88/HANDOFF.md).

## [Brief 87](prompts/87-gameplay-fixes.md) — Gameplay, UI and performance

The candidate covers sky car occupancy and SKIP, saving equips, daily goal
swaps, DJ votes and pay, work prompts, VIP welcomes, champagne orders,
shared rig discovery, fan animation and NPC walking. All 356 selected
suites passed and the ECLIPSE output comparison matched. The TestPlace
menu held the tower at one after two presses. Sky car checks use
MOONLIGHT because this TestPlace has no pads or vehicle template.

## Status at the 2026-11-13 pause

- **Brief 66** (MOONLIGHT into GUST): done, every turn live and saved, plus the rain mask and the plant turn.
- **Brief 64 item 37** (the tower-foot ground): live and saved; follow-ups in the handoff.
- **Brief 68** (the sky car): live and saved (turn68_Towers); its Play checks and 7 follow-ups wait for a session the
  user picks (items 85, 90).
- **Brief 61** MOON panel: accepted for now (item 197); DJ item 198 landed, not yet played.
- **Tooling:** the slow seoul-facades tests (one test program, an optimized profile) first when the user picks it.

## Queued (not yet briefed)

- **Sky car plate and end lamps turn** (the user, 2026-11-14: "Defer (Plate + end lamps, 224 dancers on the listener
  clock) to next session"). The template rebuild for brief 69 items 16, 24, 36 and 37 (item 64), owner sky-car.
- **NPC animation on each client's clock** (the user, 2026-11-14: "Rebuild NPC animation system, but for next Claude
  session (not this one)"; deferred again with the plate turn, "Defer (Plate + end lamps, 224 dancers on the
  listener clock) to next session"). The club dancers and server crowd moments follow the 0.2 s listener buffer: each client
  plays the NPC tracks on its own ListenerClock from the server's published dance, start stamp and speed. Spec and
  file list: brief 61 items 221 and 224. Eight design questions for the user, recommended options first:
  `docs/detail-notes/npc-listener-clock/questions.md` (32d6a6d51); ask them before any build.
- **Numerics digest ignores comment-only edits**: done (b6, main 58f565553, 2026-11-14): the numerics check is Rust (`tools/rs/bin/numerics check`), its digest ignores comments; the show package is regenerated only on show changes (`tools/show_inputs.txt`, the user), and `numerics stamp` is retired (main d2b37f142).
- **Moving lifts where the lift is exposed** (the user, 2026-11-13). Lifts come in two kinds: teleporting (the
  enclosed towers' lifts, as now) and moving. An exposed glass lift, such as the park lift on GUST's sky floor (151 to
  2,001, brief 66 21.2), really travels its shaft with the rider aboard, because a teleport there is jarring and obvious.
  Started 2026-11-17 as brief 82 (`docs/prompts/82-moving-park-lift.md`): the park lift first, 8 s, smooth glide; builder lifts (dir5). Done 2026-11-17: hall turn live (gust), runtime landed 3816e2ade.
- **Bug: no way to take the DJ decks at HANMADANG** (the user, 2026-11-13: "I can't seem to take DJ control in
  HAMADANG stadium. I can click the UI to join the DJ queue but there's no option to actually take control while I'm in
  the stadium's DJ platform"). The stage-front prompt is out of reach from the platform (about 14 studs against a reach
  of 10). The user (2026-11-13: "Yes, add it at the decks"; "Ship without a Play"): the same JOIN/TAKE prompt now
  stands at the DJ set too (`ConsoleDeck`, MixVenues.stageBooth's deckPrompt), the floor one kept (brief 61 item
  147.3); runtime-only, shipped on its offline tests (mix_venues). Open for a later Play: why no TAKE button showed
  while queued (the one MOONLIGHT clue is a "not queued" LEAVE refusal, `MixLineQueue.leave`; and the WORK chip's
  JOIN DJ LINE always joins the hall's line, Mix.server's DeckHooks.bind), and whether the deck prompt reaches players
  on the floor at the stage's edge.
- **Player-controllable sky cars** (the user, 2026-11-13): sky cars a player flies themselves. This is separate from
  brief 68's fleet, which flies a fixed route between the Sky Garden and GUST. Designed 2026-11-13 as brief 69
  (`docs/prompts/69-player-sky-car.md`, items 1-42); sky-car builds it after brief 68 item 91.
- **Bug: the sky car's parts come apart in flight** (the user, 2026-11-13, on mobile and desktop: "when the ridable
  sky car flies, it's parts seem to spaz out occasionally as if different parts of it are flying at different rates
  but occasionally the car comes back together as one unit"). The director's code review is below. It is a hypothesis
  from reading the code, not reproduced. Brief 68's owner fixes it, under a brief or a follow-up the user picks.
  - **How the car flies.** It is not animated per part, and it is not physics: the template's parts are all anchored,
    with no welds. Two writers pose the same parts:
    - The server (`SkyCarFleet` tick, `SkyCarFleet.luau:292`) calls `PivotTo` on the whole car every Heartbeat in flight.
    - Every client (`SkyCarMotion.step`, a render step) pivots the same model every frame from the same
      `SkyCarPath.pose` (`docs/detail-notes/68/runtime.md` "The path").
  - **Likely cause.** The client moves the body only with `place(car.model, ...)` (`SkyCarMotion.luau` `step` and
    `place`), and `Model:PivotTo` shifts every part by one delta, keeping whatever offsets the parts already have.
    - The server's Heartbeat pivot writes all of the car's parts (116 parts and 36 unions), and each part's CFrame
      replicates on its own.
    - When the updates for one server tick reach the client split up or late, which is likelier on mobile, some body
      parts hold an older server pose. The client's next pivot then carries that error along.
    - The car looks whole again when a full set of one tick's updates lands, or when it parks.
    - The rig parts (doors, legs, pods, struts) are placed absolutely each frame (`cf * rel`, `placeRig`), so they
      heal; the hull and the rest don't.
    - **A secondary risk:** `rigOf` (`SkyCarMotion.luau:169`) reads each rig part's `rel` from its replicated pose
      when the car is first tracked. A car tracked mid-flight could keep a torn offset in that rig until the client
      restarts.
  - **Inefficiency.** In flight, the server replicates every part's CFrame each Heartbeat to every client (the car
    folder is Persistent), and each client then overwrites it. On top of that, the client does a `GetPivot` check
    and a `PivotTo` per part for each rig part. The club's clients move their parts with one `workspace:BulkMoveTo`
    per frame (`StadiumRig`, `RingRipple`).
  - **Confirming Play** (`playtest`, MOONLIGHT or a test place):
    - In flight, log one non-rig body part's offset from Root each frame. It should wander while the rig parts hold.
    - Studio's near-zero latency may hide it, so add incoming replication lag (Studio's network simulation) or check
      on a phone.
  - **Fix directions (undecided):**
    - The client places every body part absolutely from its built offset to Root, captured from the template's
      known pose rather than a replicated one, in one `BulkMoveTo` per frame. That makes the client immune to the
      server's writes.
    - The server writes less in flight, for example only at departure, at phase changes and at touchdown.
    - The server's pose can't simply be dropped, because seated riders are welded to the car's anchored seats and
      follow it on the server (runtime.md "The path").

## Between phases

- An independent Fable re-review of the fixed plan, before phase 2 locks the
  geometry.
- Builder prompts saved as `docs/prompts/NN-<phase>.md`.
