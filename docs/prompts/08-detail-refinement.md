# Prompt 08: detail refinement (phases 5c1–5c3)

Written by the director session for the phase 5c builder sessions: 5c1 BA2, 5c2 BA1, 5c3 BA2.

````text
This session does phase 5c of docs/ROADMAP.md, detail refinement, before gameplay: a high-detail pass on Dalbit's furniture and table layout, both floors. Nothing more. The building (phases 2–4), the context (5a) and the lighting and sound (5b) are built. Gameplay is phase 6.

The user's words (2026-10-28): "A lot of the chairs could be refined with further detail. The furniture looks extremely simple. In general, all of the furniture, the table placement could be improved with a high detail pass. The basement BBQ seating area still feels sparse." And: "Skip walk test and frame rate budgets. This place is highly performant and could make great use of extra block detail." And: "Raise total part cap to 4x what it is now." And, later: "Raise cap to 80k."

IMPORTANT, the phase split (the user, 2026-10-28: "I expect phase 5c will grow quite large, treat it more like 3 phases"). 5c runs as three phases, each with its own builder session, commit, director review and user review of the captures at its end (the user's choices; the split itself against the rec of splitting by floor):
- **5c1, ECLIPSE (BA2):** everything in the club: the light rig (§2 item 6), the club furniture and dressing (§2 item 8, ECLIPSE), its door light from outside (§2 item 9), the club's chairs, stools, booths and tables refined. It sets the building pattern for the furniture families that later phases extend; build those constructors parametric so 5c2 and 5c3 reuse them.
- **5c2, HWA lower and UMBRA (BA1, fresh after its compaction):** the lower floor's BBQ seating densified and lit (§2 items 3 and 5), the UMBRA door's light and the area around it (§2 item 9), HWA and UMBRA extras (§2 item 8), UMBRA's overlapping seats, the Korean modern chair family (§2 item 7) and the charcoal upholstery.
- **5c3, the main floor and everything else (BA2):** the main-floor layout, chairs, tables, hoods and banchan (§2 items 1, 2, 7), main-floor extras, the kitchen and the effects (§2 item 8), restrooms, signage, window bar ledges, ceilings and walls, rugs, the stair and lifts, lobbies, terrace and portal (§2 item 9).
Each phase does only its part; the gates (§6) apply per phase. Lessons from the earlier phases carry forward through DECISIONS and HANDOFF.

## 0. Preconditions and timing
- Before BA1's 5b commit: read, survey and design. You may build furniture prototypes UNPARENTED (never parented into the DataModel) from fresh clones of the modules, to count parts. No place writes, no Play mode, no captures, no edits to the repo. Never stage, edit, revert or stash BA1's uncommitted work.
- 5b is committed (85df4a0) and passed review; BA1's follow-up d3ab3c0 (context corrections, phase 4 backups deleted) is the last builder commit. Preconditions: `git status` is clean, and `git log -1` is the director's commit that adds this prompt, after d3ab3c0. Pick the Studio instance by placeId 104997607967276 ("DALBIT"). Confirm the README and every DalbitBuild and DalbitContext script match their mirrors by checksum, and that the snapshots equal studio/snapshots/building.txt and context.txt as committed. From then on you are the only builder.

## 1. Orient (read in full first)
docs/HANDOFF.md; docs/ROADMAP.md; the place README in full; docs/DECISIONS.md (F1–F21, the phase 3 and 4 sections, U1–U17, the 5b section); docs/BRAND.md; docs/TOOLING.md; plans/render_plan.py; studio/build/Kit.luau (Kit.Detail, Kit.Light); studio/build/Build/Furniture.luau (chair, stool, tableGeometry, grillTable, cabana), Fitout.luau, Props.luau, Raft.luau. Look at docs/fitout-main-captures/, docs/fitout-lower-captures/, docs/lighting-captures/ and reference-images/ (including umbra-dense-speakeasy.jpg).

## 2. Scope
1. Furniture detail, chairs first: every chair, stool, armchair, lounge chair, booth, banquette, table, grill table and lounger, on both floors and the terrace. Give them real construction in blocks: frames, legs with stretchers, seat cushions and back cushions with seams and piping, armrests, tapered or turned legs, edge profiles, brass or steel trim where the zone's finish has it, table aprons and bases, grill bezels and hoods' details. Generous extra block detail is the user's direction; don't economise.
2. Table placement: improve the layout on both floors (spacing, rhythm, orientation, groupings that read as a real restaurant rather than a grid), keeping the plan's routes.
3. The lower floor's BBQ seating, HWA lower: the communal grill, the bar lounge and the private rooms. It still feels sparse: make it denser (more tables and seats, tighter groupings, more furniture and props), as UMBRA was densified in phase 4.
4. Lights that move with tables follow them; a table's lights keep their Kit.Light values.
5. HWA lower lighting (the user's choice, after the 5b review): the area reads near black between its fixtures (docs/lighting-captures/build/final/lower-01–05, lower-03 especially). Add hidden ceiling downlights placed with the new layout: positions in render_plan.py, values in Kit.Light. Measure them against the lower-floor zoning in README §9 (dark and intimate, but readable).
6. ECLIPSE club lighting (the user's interview, 2026-10-28; "the club should have lights flashing down as well. The lights should also be on swivel mounts scanning across the club"):
   - Colour: white plus one accent, **violet/UV** (against the rec of white only, then of deep blue). This amends F14's white-only rule for these fixtures; the strips stay white. The violet needs a new Kit light colour: propose its value with a capture (it counts as the user's approval in principle; confirm the value through me).
   - Scanning heads: **8 moving heads on swivel mounts, hung in the strip rig above the pit** (rec), scanning the dance floor and the VIP ledge. Build the mount and yoke as detailed block fixtures (pan and tilt parts).
   - Beams: **pools only** (against the rec of visible Beam instances): SpotLights whose pools move across floor, walls and people; no visible beam geometry.
   - Down-flashers: **both** (against the rec of strobes only): dedicated strobe fixtures in the strip rig firing straight down over the pit, and the heads also snap down and flash on drops.
   - Motion: **driven by the club's music now, with DJ/staff control of cues later in phase 6** (against the rec of music only): one client script beside StripMotion, keyed to the same AudioAnalyzer, structured so phase 6 can switch cues (a cue attribute or similar; propose it).
   - Flash safety: **capped at 3 flashes per second** (rec), for strobes and head flashes alike; the cap lives in Kit.
   - Shadows: **on for the movers** (against the rec of no shadows). Report the shadowed-light total, and add these to the user's published-client F9 check.
   - Snapshot records the fixtures and lights at rest; motion is client-side only.
7. The user's 5c interview (2026-10-28; against-rec marked):
   - Chair style: **Korean modern** (rec): slim walnut frames, tapered legs with stretchers, upholstered seat and back cushions with seams and piping, a gently curved back rail, echoing hanok joinery.
   - Detail tier: **very rich** (rec): chairs about 30–50 parts, tables 40–80, booths 60+. Asked what gives if the full list exceeds that, the user raised the cap to 80,000 total (§3) rather than trim anything; nothing below is dropped for budget.
   - Main-floor layout: **mixed 2-, 4- and 6-seat tables, staggered rows, booths and banquettes along the glass and partitions** (rec), keeping every route width.
   - HWA lower density: **a busy restaurant** (rec): fill the open floor around the communal grill with 4- and 6-seat grill tables and booths at the minimum aisles (6) and routes (12); more lounge chairs in the bar lounge; sideboards and decor in the private rooms.
   - Upholstery: **per zone** (against the rec of oatmeal everywhere): warm oatmeal linen on the main floor, charcoal wool in HWA lower, UMBRA keeps its own fabrics. These are new Kit.Palette entries the user has approved in principle; pick the values and show them at the end review.
   - Grill hoods: **detailed, same size and lights** (rec): telescoping duct sections, a brass rim, an inner baffle ring, a filter grille underneath.
   - Table settings: **a full banchan spread** (rec): per seat a plate, rice bowl, spoon and chopsticks on a rest, and a water cup; in the centre 6–8 banchan dishes, ssam lettuce, a sauce trio, a meat platter beside the grill, tongs and scissors.
   - Coverage: **everything**: bars and stools; lounges, loungers, cabanas and UMBRA (fix the overlapping seats BA1 found in lower-18–21); the terrace and portal pieces; the host desk, DJ booth and kitchen equipment.
   - Review: **build it all, the user reviews at the end** (against the rec of approving a prototype of each family first). So §5 shrinks: send the director the part budget and the plan changes with their crops and checks, and ask only what you can't decide inside these answers. Don't wait for approval of each design; choose the colour values (violet, oatmeal, charcoal) yourself and show them at the end.
   - Order: **the club rig first** (against the rec of main dining first), then the rest in any order you judge best.
8. Additional furniture (the user's interview, 2026-10-28; all in scope):
   - ECLIPSE: high-top tables with brass footrings on the pit's upper rim (rec) and leaning ledges with a foot rail along the rim and walls; low black leather lounge banquettes with cocktail tables along the north and east tinted glass, edge-lit white (rec); at the VIP ledge bottle service (ice buckets, bottles, sparkler bottles, glass sets, a presenter tray) (rec), a lit champagne wall behind the booths, and a raised table with stools at the VIP front rail looking down at the DJ; a coat check in the vestibule (rec), a lit ECLIPSE wordmark photo wall in the vestibule, a bar-back display behind the service bar (lit bottle wall, glass racks, taps, ice well), and visible speaker stacks at the 7 sound positions.
   - Main floor: walnut service stations, one per dining area (plates, cutlery drawers, pitchers, a POS screen) (rec); stone planters with small trees and ferns along the hall and between rafts; art (a moon sculpture in the hall, hanji wall panels, celadon vases on plinths); a waiting lounge (sofa group and coffee table) by the host desk.
   - HWA lower: a lit glass dry-aging cabinet with hanging cuts and a salt-brick wall (rec); a lit soju/makgeolli fridge; slatted walnut screens and planters breaking the floor into pockets; wall shelving with onggi jars, ceramics and books.
   - UMBRA: a baby grand piano corner on a rug with a lamp (rec); a floor-to-ceiling library wall with a rolling ladder; a glass humidor and whisky display with decanters; bar detail (tools, cocktail station, bitters, brass foot rail, bell).
   - Lobbies and outside: lobby benches, a directory sign naming Dalbit, HWA and ECLIPSE, and planters (rec); terrace patio heaters and blankets on chairs; portal viewing telescopes and lean rails; floor cushions and a low game table on the portal lawn. Nothing that restricts players (keep it fun).
   - Kitchen: **a full kitchen** (rec): ranges, prep tables, shelving with ingredients, sinks, a walk-in door, plate racks, a pass with heat lamps.
   - Effects (client-side, built-in only, no uploads): faint grill smoke rising into each hood (a ParticleEmitter with the default texture) (rec); ember lights flickering gently; UMBRA and HWA candles and lamps flickering. One client script for the flicker, values in Kit; the snapshot records lights at rest.
9. More detail (the user's interview, 2026-10-28; against-rec marked):
   - UMBRA's bookcase door, from the HWA bar lounge: **a bookshelf lamp hint** (rec): a small brass picture light over the bookcase, a warm glow from one shelf, a faint light leak along the door's edge. It stays a secret door that rewards a close look. (5c2)
   - ECLIPSE's flush door, from the stair foot: **a white edge glow and a sign** (rec): a thin cool-white LED frame around the black door, a small backlit ECLIPSE plaque, and a violet pulse leaking under the door with the music. (5c1)
   - The empty floor around UMBRA's bookcase door in HWA lower: **a reading nook** (rec: two leather armchairs, a side table, a floor lamp, a rug before the bookcase), **a display with plants** (a tall plant group and a glass case of ceramics or whisky framing the door) and **a waiting bench** (a long upholstered bench along the wall). Keep the door's clearance and its walkability target. (5c2)
   - Restrooms: **one pair per floor beside each lift lobby** (rec), carved from back-of-house space near the core: a plan change in render_plan.py with crops and both checks. Stone basins, backlit mirrors, stalls. (5c3)
   - Signage: **subtle** (rec): small brass or backlit signs for the zone names (HWA, ECLIPSE; nothing for UMBRA), the restrooms, the stair and floor numbers, in Korean and English (SurfaceGui text). (5c3; ECLIPSE's own plaque in 5c1)
   - Windows: **window bar ledges** (against the rec of sheer curtains): counters with stools facing the view along some glass runs; no curtains. (5c3; any on the lower floor's glass belong to its phase)
   - Ceilings and walls: UMBRA's ceiling finish (the deferred nit, 5c2), wall panelling, mouldings and art across zones. Rugs and floors: rugs under lounge groups, entrance inlays, mats. Stair and lifts: handrail details, lift cab interiors, floor-number signs. (each in its zone's phase)
   - Staff areas beyond the kitchen: **left for phase 6** (against the rec of detailing them now).
10. The detail catalogue (docs/prompts/08b-detail-catalogue.md; the user's interview, 2026-10-28). The user chose these items; each phase builds the ones in its area, and the "all" items apply in every phase to its own zones. Items not listed here are dropped.
   - All zones: A2 chair variants, A3 visible joinery, A4 brass leg caps (rec), A5 cushion detail, A6 worn sit-zones, A13 wing and club lounge chairs, A14 throw pillows per zone, A15 stool footrings and swivels; A11/A12 booth and banquette detail (rec); B6/B8 menus and utensil boxes; B9/B10 candles in the dim zones and bud vases on two-tops; B4 drinks; B7 the KBBQ table kit; C2/C3 bar fronts and under-bar kit (rec) on every bar; I2 wall panelling, I3/I4 mouldings and door hardware (rec), I5/I9 column cladding and threshold strips, I6 ceiling services; I7 exit signs (rec), I10 mullion detail; K2–K5 motion effects (water ripple, plants swaying, stone-pot steam, turning fans); L2–L5 brand details (table numbers, lobby menu light box, staff-only signs, a hanji lantern wordmark in the hall).
   - 5c1 ECLIPSE: D2 DJ booth gear (rec), D3 truss grid, D6 LED wall (music-animated, client-side), D8 lit pit nosings (rec), D9 acoustic panels, D4 haze machines (a very faint haze at most), D7 violet lasers (Beam lines from the DJ booth: allowed for this item only), D11/D12 coat check extras, VIP host stand and VIP restroom door. Not D5, D10 or C6. The user's 5c1 answers: the 3/s flash cap covers the new strobes and heads only, the existing strips stay at 8.3/s (against rec); ClubLeather { Leather, rgb(26, 24, 24) } for ECLIPSE seating (rec).
   - 5c2 HWA lower and UMBRA: A8 full grill detail (rec), A9 cutlery drawers, A10 lift-seat benches and bag hooks, B5 call buttons; A16/A17 floor seating and byeongpung screens where they fit; C4/C5 taps and back-bar mirrors; E2/E7 trench grill detail and louvres (rec), E3 private-room detail, E4/E8 tasting board and kimchi fridge, E5/E6 ceiling ducts and the HWA floor inlay; F3 fireplace (rec), F2/F4 gramophone and card table, F5/F6 salon art and fringe lamps, F7/F8 wicker fans and the tilting-book lever (the click is phase 6).
   - 5c3 the main floor and everything else: A8, A9, A10, B5 on the main floor's grill tables; A16/A17 floor seating and screens; C4/C5 taps and mirrors, C9 coffee station; G2/G8 raft and host-desk detail, G3/G7 meat display fridge and wine wall, G4/G6 a raised floor-seating platform and a living wall, G5 water channel detail (rec); H2/H5 the pass and butcher (rec), H3 pantry wall, H4 dish pit, H6 kitchen steam; J2/J3 lobby and stair detail (rec), J4/J6 terrace and cabanas.
   - Dropped: B2 varied meal states and B3 food on the grills (phase 6 cooking can add them), C6/C7, D5, D10, I8, J5, J7, K6.
11. ECLIPSE's north end and walls (the user's interview, 2026-10-28; 5c1; against-rec marked):
   - North floor (between the service bar's stools, the pit's north rim and the north glass): a standing drink zone of high-tops (rec) and a sunken sofa lounge, one step down, with sofas around a lit coffee table. Layout (rec): the lounge along the north glass facing the city; the high-tops between it and the pit's north rim, nearest the bar.
   - North glass: lit mullion frames, thin white LED on the mullions and sill that may pulse with the music (rec); mirror panels between glass bays.
   - Service bar: **keeps its current shape** (the user first chose an L-return along the glass, then: "keep the bar in the current shape"). Not chosen: a lit glass front, a mirror back-bar, a bottle tower.
   - NE corner: nothing; the user notes a concrete column stands there. ECLIPSE's columns get a round drink-ledge ring at standing height (against the rec of mirror cladding with LED rings).
   - Ceiling: some music-driven strips extended over the bar and the standing zone (rec).
   - West wall: a small lounge alcove with a banquette between the vestibule and the bar (against the rec of leaving it as the bar's backdrop).
- Not in scope: Lighting service values, sound, the context, gameplay, Kit.Palette or Kit.Finish changes without the user's yes (ask through me), anti-climb measures (keep it fun: README §17 item 6).

## 3. Values and code rules (binding)
- Layout goes in render_plan.py first. Both checks must pass (column clearance ≥ 6, exact walkability with a target for every new seat group), then re-render, then export_luau.py. Plan.luau is generated only.
- Furniture dimensions go in Kit.Detail, each with a reason, derived from existing values where they relate (seat heights, table heights for R15). Build code holds no numeric literals beyond the allowed kinds (README; the phase 4 brief §3 lists them). Grep EVERY module for literals, Context included.
- Furniture constructors stay parametric in Furniture.luau / Fitout.luau / Props.luau, used by every zone that has that piece; extend them rather than adding per-zone copies. Mirror every module in studio/build/.
- Build.slice uses the same constructors, so vertical-slice.txt changes: re-baseline it only with every changed line traced to a constructor change.
- Part cap (the user's): total parts in Workspace.Dalbit plus Workspace.DalbitContext at most **80,000** ("Raise cap to 80k", replacing the earlier 4× figure). The context is 8,930 after d3ab3c0 and isn't yours, so Dalbit may grow to 71,070 parts (from 7,627). No frame-time gate and no avatar walk test for this phase (the user's choice).
- Build in chunks (Kit.chunk/flush), into a sibling from a fresh clone, snapshot-gated, everything anchored. Move the old Building to ServerStorage as a backup before swapping; deleting it needs my review and the user's yes.

## 4. Subagents (the user's rules)
Use subagents wherever you can, to keep your context lean, and Sonnet subagents (`model: "sonnet"`) for mechanical tasks: checksums, re-runs and cmp, snapshot diffs, mirror copies, literal greps, captures at given cameras. You keep design, questions to the director, user confirmations and commits. One writer at a time. Captures ONE AT A TIME (a hung screen_capture costs a 5-minute timeout); set workspace.CurrentCamera.CFrame to the view and wait ~2 s before each capture, or local lights read wrong.

## 5. Propose, then stop for answers
§2 item 7 reduces this step (the user reviews at the end): send the director the items below that need an answer or a check (the part budget, the plan changes with crops and checks), not design approvals. Include:
1. The furniture catalogue: every furniture type, where it's used, its count, and the proposed detail with parts per piece (current vs proposed).
2. The detail level: two or three tiers (for example rich / very rich) with the part totals, against the cap.
3. Table placement per zone: the changes, each with a plan crop and the check results.
4. The HWA lower densification: added tables and seats per area, with crops and checks.
5. Any Kit.Palette or Kit.Finish entries you can't avoid (for example a cushion fabric or piping colour), with values.
6. Anything that doesn't work: seat heights for R15, Seat parts in new shapes, lights that move, parts that z-fight, Glass drawing order.

## 6. Gates and record
- Plan: both checks pass; the SVG diff is only what you intended.
- Snapshots: the new building.txt differs from the old only by furniture, layout and moved light lines, all traced; context.txt unchanged; vertical-slice.txt re-baselined with its trace.
- Part count by zone and the total against the cap.
- Captures per zone, sent to the director as each is taken (absolute path, camera): the same cameras as docs/fitout-main-captures and docs/fitout-lower-captures, so before and after compare. Save them in docs/detail-captures/.
- Record: README (fit-out sections, new constants, §19) and its mirror with checksums; DECISIONS (5c section, rec and against-rec marked); SESSION-LOG; TOOLING; HANDOFF; ROADMAP.
- Report to the director: outcome and decisions, part counts, checksums, snapshots, captures, deviations, any literals left in Build.
- Ask the user before every place change and every commit. The user saves the place before each commit. Commits: author `git -c user.name="Kyle Saburao" -c user.email="170990857+kylesaburao@users.noreply.github.com"`, no attribution lines.

Work in steps: orient → design unparented (while 5b finishes) → propose (stop for answers) → build by zone → gates → verify → record.
````
