# Review: the three Rust towers round HANMADANG (brief 64 item 31.1)

Reviewer: tower-review (read-only), 2026-11-12. Scope: GUST, NEEDLE and SKY GATE as live in MOONLIGHT
(`Workspace.DalbitSeoul.Towers`, 73,214 parts in 2,033 elements), `tools/rs/seoul-facades` and the Luau that runs
their lifts. Reviewed at main 6e760cfc7; the Towers pages, the crate and `studio/lifts` are unchanged since the turn
(`git log 173c6c0d9..6e760cfc7` over them is empty).

Coordinates below are plan studs (x east, y north, z above the street). World is X = x, Y = z - 2000, Z = -y.

## Verdict

Not a pass. Two blockers a player can fall through, four visible defects, and one gate hole that let them ship.
The crate's own code is clean (no clippy warning, tests pass, deterministic, pages reproduce); the defects are in
what the ground level builds and in what the run checks.

| # | Severity | Finding |
|---|---|---|
| 1 | blocker | No way from the stadium into any tower: a 24-stud hole in the floor under each passage, then a glass wall with no door (item 30.1, confirmed and measured) |
| 2 | blocker | Twelve triangular holes in the ground at the towers' corners, open to the void (the cause of item 30.2) |
| 3 | visible | `towers --check` exits 0 with 45 of the 51 blocking Towers checks not run, 42 of them unannounced |
| 4 | visible | 12 of 14 lift lobbies stand 29 degrees off their building (item 30.3, confirmed, with its cause) |
| 5 | visible | NEEDLE's east fin foot stands 55.8 studs past the ground's east edge |
| 6 | visible | A bench lies across the doorway of SKY GATE's leg-A terraces; all 18 terrace benches hover 0.6 over the deck |
| 7 | minor | Keep-outs are reserved only inside the checks, never before placement |
| 8 | minor | The generator reads its own committed output (`LobbyOpenings`, `BelowHeads`) |
| 9 | minor | README sections 33 and 33.4 still describe the towers that were replaced |
| 10 | minor | Each ground lift lobby is a free 15-high box in an 88-high hall with no core above it |

## Findings

### 1. Blocker: the stadium does not connect to any tower (item 30.1)

Walking the centre line of each joint from the drum into the tower, over the Towers, Stadium, Site and Below pages:

- **The floor stops.** NEEDLE: the stadium floor and the Site's kerb end at x 1953.5; the hall's paving
  (`Needle.Lobby`, TowerPave) starts at x 1977.1. Nothing is at grade for 23.6 studs, under the copied neck roof
  (`Needle.interface-3-0-0`, z 26.7 to 27.7). GUST and SKY GATE: about 24 studs missing along their joint lines
  (neck centres (1560.8, 26.5) and (1560.8, -426.5), from 10 short of the centre to 14 past it).
- **What is under it.** Only Below's gallery lid, top at z -2.5, and only 15 wide (NEEDLE: y -207.6 to -192.4). Off
  that lid there is nothing above z -25.
- **The strip runs the whole drum face.** Uncovered ground between each hall slab and the drum: NEEDLE x 1954 to
  1978, y -382 to -18 (8,360 sq studs); GUST inside x 1386 to 1756, y -78 to 142 (10,000); SKY GATE inside x 1380 to
  1762, y -546 to -318 (10,372).
- **Then a wall.** One colliding glass part crosses each centre line with no opening: `Needle.collar-0-7-0`
  (TowerGlass, x 1995.1 to 1995.6, y -315.5 to -84.5, z 0 to 110), `Gust.collar-0-7-0` and `SkyGate.collar-0-7-0`
  (each 31.2 studs past its neck centre, z 0 to 110).
- **The copied landing pieces touch no tower part.** In each tower's own frame the neck (`interface-2-0-0`, 108
  parts, z 0 to 27.7) and the seats and shoes (`interface-0`, `-4`, `-5`, `-9`, `-10`, z 67 to 106) are islands: they
  end at the old tower's line, 16.6 studs short of NEEDLE's glass.

Failure: a player leaving the stadium through a gallery opening drops into the hole (onto the lid on the centre
line, into the void beside it), and cannot enter the tower in any case.

Cause: `src/game/ground.rs` builds one street entrance and the hall; nothing in `game/ground` or
`game/ground/places.rs` makes a floor or an opening on the drum side. Item 21 asked for a designed transition.

Direction: b6's item 30.1 work; the numbers above are its acceptance (floor continuous, a door through the collar
glass, the neck meeting the tower).

### 2. Blocker: twelve corner holes in the ground (item 30.2)

The Site's paving and the district's ground plate are both cut to each tower's bounding rectangle; the hall slab
follows the tower's chamfered outline. The four corner triangles between them hold nothing at any height.

| Tower | Hole centroids (x, y) | Area each (sq studs) |
|---|---|---|
| GUST | (1323, -89), (1805, 179), (1599, 549), (1117, 280) | 2,348 to 2,824 |
| NEEDLE | (1985, -462), (1985, 62), (2517, -461), (2517, 61) | 3,280 to 3,560 |
| SKY GATE | (1811, -580), (1319, -307), (1128, -651), (1620, -924) | 2,352 to 2,572 |

Evidence: a 2-stud raster of every part with a surface between z -1 and 0.3; `studio/context/DistrictPlan.luau`
lines 6063 to 6102 (the plates leave x 1089.62 to 1836.64, y -122.77 to 574.91 open under GUST, and the matching
rectangles under the other two).

Failure: a player walking round a tower's corner steps off the Site's paving and falls to the fall limit.

Direction: one owner for the ground under a tower (the cut and the slab from the same outline).

### 3. Visible (a gate): the run passes with most blocking checks not run

`tools/rs/checks/tables/seoul.tiers` marks 51 `towers.*` checks blocking. `towers --check` runs 6
(`clear-stadium-envelope`, `study-map`, `junction-roofed`, `lift-paths`, `coplanar`, `ground-intrusion`), prints
`NOT RUN` for 3 (`walks`, `guards`, `interface-parity`; `src/run/checks.rs:57-70`) and says nothing about the other
42. It printed `blocking failures 0, warnings 0, passed 2086` and exited 0.

Two of the silent ones guard exactly finding 1:
- line 276, `towers.lobby-floor-seam`: "Protects: A hole in the floor along the seam";
- line 496, `towers.lobby-routes`: "A CLEAR_PRIMARY-wide route from the street door to the opening".

`clear-stadium-envelope` is also `PARTIAL` (no rig envelope or housed range is an input).

Failure: the turn's "zero blocking FAILs" said nothing about the joint, the walks or the guards, so the void
shipped behind a green gate.

Direction: the run names every blocking row it does not feed, and the turn's verdict counts them.

### 4. Visible: the lift lobbies are turned against their buildings (item 30.3)

Every `LiftLobby` is laid on plan axes. NEEDLE's turn is -90, so its two fit. GUST's turn is 29.072 and SKY GATE's
-209.037, so their twelve stand 29 degrees off square: GUST `Lobby` and `SkyFloor`; SKY GATE `Lobby`, `SkyFloor`,
`LegPark1`, `LegPark2` and `LegTerrace1` to `6`.

Evidence: in the pages every flat box of those models has yaw 0 or 180, while the shell round SKY GATE's park stop
(`SkyGate.SkyFloor`, 7 parts) has yaw 150.963. Live: `...SkyGate.SkyFloor.LiftLobby.LiftHallZone` is at world
(1502.986, -292, 584.467), size (10.5, 14, 26), rotation a pure 180 about Y, as the page gives it.

Cause: `src/game/park/lobby.rs:10-15` ("The lobby is laid in plan axes ... Under the tower's turn it stands turned
inside the shell"), because `studio/lifts/LiftTowerRows.luau:23-24` takes a bank only on a wall across plan x
(`faceX`, `inward`, `door1Y`). The accepted study draws the park's core square to the tower; the build adapted it
to the lift rows' limit, which "Building in the place" does not allow without the user's word.

Direction: the lift row carries the wall's direction, so a lobby stands square to its building.

### 5. Visible: NEEDLE's east fin foot overhangs the edge of the ground

`Needle.fin-0-3-0` (TowerConcrete, x 2515.1 to 2667.1, y -260 to -140, z 0 to 150) and its glass, oak and bronze
pieces reach x 2668.4. The Site's furthest part ends at x 2612.627 and the district's east plates at 2612.63
(`DistrictPlan.luau:6100-6102`). The fin's last 55.8 studs stand over nothing, beside NEEDLE's street entrance
(centre (2539.6, -123)).

Cause: the ground's run east comes from the Python tower footprints (`district_plan.py:5123-5137`), which do not
hold the study's fin feet.

Direction: the ground's extent reads the footprint the Rust towers stand on.

### 6. Visible: benches on SKY GATE's terraces

- A study bench (TowerOak, 18 x 4 x 1, centre (1606.6, -692.8), z 1853.5 to 1854.5, in `SkyGate.terrace-2-6-1`)
  lies across the middle of `LegTerrace1`'s doorway, 7 studs outside the portal's mouth. The same on
  `LegTerrace3` and `LegTerrace5` (`terrace-2-6-2`, `terrace-2-6-4`). A player walks round it; the route out of the
  lift is not 12 clear.
- All 18 terrace benches are a slab with no legs, 0.6 above the deck (deck top 1852.9, slab foot 1853.5).

Direction: the stop's portal reserves its approach; the bench gets the legs the study stands in for (item 20).

### 7. Minor: keep-outs are reserved only by the checks

`keep::reserve` has one caller, `src/run/checks.rs:127`. Stage 2 (`src/run/tower.rs:147`) places every piece
without it, and that one call leaves `envelopes`, `housed`, `lift_cores`, `below_heads` and `walks` empty
(`..Inputs::default()`, lines 128-135), though `src/keep/mod.rs` lists those classes. "Construction architecture"
point 1 wants the volume reserved before anything that must clear it is placed, with the check an assertion.

Failure: a piece that enters the drum, a lift core or a walk's headroom is found, if at all, only by a check run
afterwards; the bench in finding 6 is one such case.

### 8. Minor: the generator reads its own output

`src/game/ground/places.rs:74-95` reads `LobbyOpenings` (which `src/run/openings.rs` writes) and `BelowHeads`
(kept verbatim, `src/page/extras.rs` `KEPT`) from the committed `studio/context/SeoulPlanTowers.luau`.

Failure: the pages cannot be regenerated if that file is lost or damaged, and a wrong entrance or head in it is
carried forward by every run with no source to correct it from.

Direction: those places get a source file of their own beside `data/interface_rows.json`.

### 9. Minor: the README still describes the old towers

`studio/Workspace.README.lua:7220` reads "Status: live in MOONLIGHT; brief 60's kit towers (NEEDLE, GUST, SKY GATE)
with towerfix2 from main f88c36a12". Section 33.4 (lines 8404 to 8580) describes the foot ring, the terrace at 40,
the sky floors at 800 m and 850 m and the Python files; none of it is what stands there. Brief 64 appears once
(line 5514, the lifts).

### 10. Minor: the ground lift lobbies stand free

GUST's ground `LiftLobby` (x 1448.4 to 1471.9, y 216.5 to 246.5) tops out at z 14.5; nothing stands over it up to
the collar slab at z 88. The same at SKY GATE's and NEEDLE's halls. The next-pass list names the halls' fit-out
(item 27) but not a core over the lifts.

## What I verified myself

| Check | Command or method | Result |
|---|---|---|
| The pages are the crate's output | `cargo run --release -p seoul-facades --bin towers -- --check` | 73,214 parts in 2,033 elements; 0 of 15 files differ; exit 0 |
| Tests | `cargo test --release -p seoul-facades` | 187 passed, 0 failed, 13 ignored |
| Lints | `cargo clippy --release -p seoul-facades --all-targets` | 0 warnings |
| Nondeterminism and panics | grep of `src` | no `HashMap`, `HashSet` or thread use; no `unwrap`, `expect` or `panic!` outside test modules |
| Cache key | read `src/run.rs`, `src/run/entries.rs`, `build.rs` | covers the code closure, `data/`, `Cargo.lock`, the placed form, the seed, the Kit values read, the ground places and the storey rule; no hole found |
| The place is these pages | `inspect_instance` | `BuildVersion_Towers` = 4ba9a42047eb; one part's CFrame and size equal its row (finding 4) |
| Geometry | a scratch tool on `seoul_core::decode::read_section` dumping every part of the six Seoul sections as plan-space corners (parts: Towers 73,214, Stadium 17,434, Roof 52,732, Site 6,161, Production 11,609, Below 23,685), then rasters, sections and island searches in Python | findings 1, 2, 4, 5, 6, 10 |
| Lift landings | from each of the 14 stops' teleport point, 60 studs out | a colliding floor under every step; blocked only by the bench of finding 6 |
| Street entrances | 80 studs through each of the 3 openings | open, floor continuous |
| Sky stops enclosed | sections at z 2001 (GUST) and 3010 (NEEDLE) | floor and colliding walls present |
| Hall floors against the Site | plan overlap test | no Site part under a hall slab |
| Floating parts | islands by touching boxes, 0.3 tolerance | beyond finding 1's landing pieces and finding 6's benches, only study gaps of 0.35 to 2.0 studs out of reach (the largest: NEEDLE's seal plate at z 2806 to 2894) |

## What I could not check

- **Whole-place reads.** My tools have no `execute_luau`, so no raycast, no scan of 73,214 live parts and no
  Snapshot rows. The live place is tied to the pages by the version stamp and one part only.
- **The district's other parts.** Finding 2 and 5 rest on the Site's rows and the district's ground plates; a
  district part other than a plate lying in a corner triangle would not show in my raster.
- **Islands on GUST and SKY GATE.** Those towers are turned, so the box test over-connects; a floating part there
  could be missed.
- **The study, piece by piece.** I relied on the crate's oracle tests for stage 1 and did not compare the build
  with `facade-3d.html` from named views.
- **The lifts in motion, the dark hall and the doorway "onto black"** from the user's captures: these need Play.
- **`studio/lifts` line by line.** I read `LiftTowerRows`' contract for finding 4 only.
