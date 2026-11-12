# Review: the three Rust towers round HANMADANG (brief 64 item 31.1)

Reviewer: tower-review (read-only), 2026-11-12. Scope: GUST, NEEDLE and SKY GATE as live in MOONLIGHT
(`Workspace.DalbitSeoul.Towers`, 73,214 parts in 2,033 elements), `tools/rs/seoul-facades` and the Luau that runs
their lifts. Reviewed at main 6e760cfc7; the Towers pages, the crate and `studio/lifts` are unchanged since the turn
(`git log 173c6c0d9..6e760cfc7` over them is empty).

Coordinates below are plan studs (x east, y north, z above the street). World is X = x, Y = z - 2000, Z = -y.

## Verdict

Not a pass. Two blockers a player can fall through and three visible defects, all in what the ground level builds
and where the ground under a tower comes from. The crate passes its own bar where I measured it (no clippy warning,
tests pass, no unordered container, pages reproduce), but I read only part of it (see "What I could not check"), and
none of its nine checks looks at the joint's floor or the ground round a tower.

| # | Severity | Finding |
|---|---|---|
| 1 | blocker | No way from the stadium into any tower: a 24-stud hole in the floor under each passage, then a glass wall with no door (item 30.1, confirmed and measured) |
| 2 | blocker | Twelve triangular holes in the ground at the towers' corners, open to the void (the cause of item 30.2) |
| 3 | visible | 12 of 14 lift lobbies stand 29 degrees off their building (item 30.3, confirmed, with its cause) |
| 4 | visible | NEEDLE's east fin foot stands 55.8 studs past the ground's east edge |
| 5 | visible | A bench lies in front of the doorway of SKY GATE's leg-A terraces; all 18 terrace benches hover 0.6 over the deck |
| 6 | minor (gate) | No Towers check covers the joint's floor, the ground round a tower or a route to the stadium; three of the nine checks did not run at the turn |
| 7 | minor | The `keepout` registry is reserved only inside the checks |
| 8 | minor | The generator reads its own committed output (`LobbyOpenings`, `BelowHeads`) |
| 9 | minor | README sections 33 and 33.4 still describe the towers that were replaced |
| 10 | minor | GUST's ground lift lobby is a free 15-high box in an 88-high hall with no core above it |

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
- **The copied landing pieces touch no tower part.** On GUST and SKY GATE (island search in the tower's own frame)
  the neck's 108 parts (`interface-2` and `-3`, glass and concrete, z 0 to 27.7) and the seats and shoes
  (`interface-0`, `-4`, `-5`, `-9`, `-10`, z 67 to 106) join nothing of the tower. On NEEDLE (by section) the neck
  roof and the joint block end at x 1978.5, 16.6 studs short of the glass at 1995.1.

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

### 3. Visible: the lift lobbies are turned against their buildings (item 30.3)

Every `LiftLobby` is laid on plan axes. NEEDLE's turn is -90, so its two fit. GUST's turn is 29.072 and SKY GATE's
-209.037, so their twelve stand 29 degrees off square: GUST `Lobby` and `SkyFloor`; SKY GATE `Lobby`, `SkyFloor`,
`LegPark1`, `LegPark2` and `LegTerrace1` to `6`.

Evidence: in the pages every flat box of those models has yaw 0 or 180, while the shell round SKY GATE's park stop
(`SkyGate.SkyFloor`, 7 parts) has yaw 150.963. Live: `...SkyGate.SkyFloor.LiftLobby.LiftHallZone` is at world
(1502.986, -292, 584.467), size (10.5, 14, 26), rotation a pure 180 about Y, as the page gives it.

Cause: `src/game/park/lobby.rs:10-12` ("The lobby is laid in plan axes ... Under the tower's turn it stands turned
inside the shell"), because `studio/lifts/LiftTowerRows.luau:22-23` takes a bank only on a wall across plan x
(`faceX`, `inward`). The lobby is a game addition and its shell is square to the tower as the study draws the core;
only the lobby inside is turned. b6's area file records the choice ("lift walls on plan x"); brief 64 holds no
answer from the user on it.

Direction: the lift row carries the wall's direction, so a lobby stands square to its building.

### 4. Visible: NEEDLE's east fin foot overhangs the edge of the ground

`Needle.fin-0-3-0` (TowerConcrete, x 2515.1 to 2667.1, y -260 to -140, z 0 to 150) and its glass, oak and bronze
pieces reach x 2668.4. The Site's furthest part ends at x 2612.627 and the district's east plates at 2612.63
(`DistrictPlan.luau:6100-6102`). The fin's last 55.8 studs stand over nothing, beside NEEDLE's street entrance
(centre (2539.6, -123)).

Cause: the ground's run east comes from the Python tower footprints (`district_plan.py:5123-5137`), which do not
hold the study's fin feet.

Direction: the ground's extent reads the footprint the Rust towers stand on.

### 5. Visible: benches on SKY GATE's terraces

- A study bench (TowerOak, 18 x 4 x 1, centre (1606.6, -692.8), z 1853.5 to 1854.5, in `SkyGate.terrace-2-6-1`)
  lies in front of the middle of `LegTerrace1`'s doorway, 7 studs outside the portal's mouth. The same on
  `LegTerrace3` and `LegTerrace5` (`terrace-2-6-2`, `terrace-2-6-4`). A player walks round it; the route out of the
  lift has about 14 clear either side of it.
- All 18 terrace benches are a slab with no legs, 0.6 above the deck (deck top 1852.9, slab foot 1853.5).

Direction: the stop's portal reserves its approach; the bench gets the legs the study stands in for (item 20).

### 6. Minor (a gate): what the nine Towers checks cover

The plan (`docs/detail-notes/64/rust-facades.md` section 9) and `src/names/checks.rs` give the Rust towers nine
checks. `towers --check` ran six (`clear-stadium-envelope`, `study-map`, `junction-roofed`, `lift-paths`,
`coplanar`, `ground-intrusion`) and printed `NOT RUN` for three (`walks`, `guards`, `interface-parity`;
`src/run/checks.rs:56`), which b6's next-pass list already names. `clear-stadium-envelope` is `PARTIAL` (no rig
envelope or housed range is an input). The run printed `blocking failures 0, warnings 0, passed 2086`.

None of the nine asks whether the floor is continuous from the drum's opening into the hall, whether the ground
meets the tower all round, or whether a route joins the hall and the stadium. The replaced Python towers had rows
for the first and third, still in `tools/rs/checks/tables/seoul.tiers` with no Rust counterpart: line 276,
`towers.lobby-floor-seam` ("Protects: A hole in the floor along the seam") and line 496, `towers.lobby-routes`
("A CLEAR_PRIMARY-wide route from the street door to the opening").

Failure: "zero blocking FAILs" at the turn said nothing about findings 1 and 2.

Direction: when item 30 is fixed, the rule it fixes ("the towers and the stadium join with no void", the user's
words) is the check; no new number is needed for it.

### 7. Minor: the `keepout` registry is reserved only by the checks

`keep::reserve` has one caller, `src/run/checks.rs:127`, and that call leaves `envelopes`, `housed`, `lift_cores`,
`below_heads` and `walks` empty (`..Inputs::default()`, line 133), though `src/keep/mod.rs` lists those classes.
Stage 2 (`src/run/tower.rs:133`) does reserve some volumes as it places (the stops' volumes keep the lit rooms out,
the doors cut the glass; lines 148 to 188), but not through the registry and not against the drum, the roof or the
rig. "Construction architecture" point 1 wants the volume reserved before anything that must clear it is placed,
with the check an assertion.

Failure: a study change that enters the drum or the rig's clearance is found only by a check run afterwards, and
the rig envelopes not at all.

### 8. Minor: the generator reads its own output

`src/game/ground/places.rs:76-96` reads `LobbyOpenings` (which `src/run/openings.rs` writes) and `BelowHeads`
(kept verbatim, `src/page/extras.rs` `KEPT`) from the committed `studio/context/SeoulPlanTowers.luau`.

Failure: the pages cannot be regenerated if that file is lost or damaged, and a wrong entrance or head in it is
carried forward by every run with no source to correct it from.

Direction: those places get a source file of their own beside `data/interface_rows.json`.

### 9. Minor: the README still describes the old towers

`studio/Workspace.README.lua:7220` reads "Status: live in MOONLIGHT; brief 60's kit towers (NEEDLE, GUST, SKY GATE)
with towerfix2 from main f88c36a12". Section 33.4 (lines 8404 to 8580) describes the foot ring, the terrace at 40,
the sky floors at 800 m and 850 m and the Python files; none of it is what stands there. Brief 64 appears once
(line 5514, the lifts).

### 10. Minor: GUST's ground lift lobby stands free

GUST's ground `LiftLobby` (x 1448.4 to 1471.9, y 216.5 to 246.5) tops out at z 14.5; nothing stands over it up to
the collar slab at z 88. I sectioned GUST only; the other halls are built by the same code. The next-pass list
names the halls' fit-out (item 27) but not a core over the lifts.

## What I verified myself

| Check | Command or method | Result |
|---|---|---|
| The pages are the crate's output | `cargo run --release -p seoul-facades --bin towers -- --check` | 73,214 parts in 2,033 elements; 0 of 15 files differ; exit 0 |
| Tests | `cargo test --release -p seoul-facades` | 187 passed, 0 failed, 13 ignored |
| Lints | `cargo clippy --release -p seoul-facades --all-targets` | 0 warnings |
| Nondeterminism and panics | grep of `src` | no `HashMap`, `HashSet` or thread use; no `unwrap`, `expect` or `panic!` outside test modules |
| Cache key | read `src/run.rs`, `src/run/entries.rs`, `build.rs` | covers the code closure, `data/`, `Cargo.lock`, the placed form, the seed, the Kit values read, the ground places and the storey rule; no hole found |
| The place is these pages | `search_game_tree`, `inspect_instance` | the live models carry the Rust element names (`collar-0-2-0`, `slice-1-0-0`, `crown-20-1-0`, `SkyFloor.LiftLobby`); one part's CFrame and size equal its row (finding 3). The version stamp 4ba9a42047eb is the same as before the turn, so it proves nothing |
| The turn's Luau (`LiftBuild`, `LiftTowerRows`, `LiftTowers`, `SeoulRows`, `SeoulRowsRead`, `SeoulNames`; 540 added lines in d605dc9f5) | pattern scan of the added lines | all six `--!strict`; no `:: any`, no literal attribute or child access, no `a and b or c`, no `wait`/`spawn`/`_G`; largest file 776 lines. A scan, not a reading |
| Geometry | a scratch tool (outside the repo) on `seoul_core::decode::read_section` dumping every part of the six Seoul sections as plan-space corners (parts: Towers 73,214, Stadium 17,434, Roof 52,732, Site 6,161, Production 11,609, Below 23,685), then rasters, sections and island searches in Python | findings 1 to 5 and 10 |
| Lift landings | from each of the 14 stops' teleport point, 60 studs out | a colliding floor under every step; blocked only by the bench of finding 5 |
| Street entrances | 80 studs through each of the 3 openings | open, floor continuous |
| Sky stops enclosed | sections at z 2001 (GUST) and 3010 (NEEDLE) | floor and colliding walls present |
| Hall floors against the Site | plan overlap test | no Site part under a hall slab |
| Floating parts | islands by touching boxes, 0.3 tolerance | beyond finding 1's landing pieces and finding 5's benches, only study gaps of 0.35 to 2.0 studs out of reach (the largest: NEEDLE's seal plate at z 2806 to 2894) |

## What I could not check

- **Whole-place reads.** My tools have no `execute_luau`, so no raycast, no scan of 73,214 live parts and no
  Snapshot rows. The live place is tied to the pages by the version stamp and one part only.
- **The district's other parts.** Findings 2 and 4 rest on the Site's rows and the district's ground plates; a
  district part other than a plate lying in a corner triangle would not show in my raster.
- **Islands on GUST and SKY GATE.** Those towers are turned, so the box test over-connects; a floating part there
  could be missed.
- **The study, piece by piece.** I relied on the crate's oracle tests for stage 1 and did not compare the build
  with `facade-3d.html` from named views.
- **The lifts in motion, the dark hall and the doorway "onto black"** from the user's captures: these need Play.
- **Most of the crate, line by line.** I read `run*`, `run/entries`, `run/place`, `lower/place`, `keep/mod`,
  `run/checks`, `game/ground/places`, `page/extras`'s header and the lobby modules' headers. I did not read
  `lower/*` (the wedge and ring lowering), `study/*` or most of `game/*`; for those I have only the tests, clippy and
  the built geometry.
- **The turn's Luau, line by line.** Pattern scan only (above); `LiftTowerRows`' contract was read for finding 3.

## Side effect of my run

`towers --check` builds every tower and writes its entries to the shared `cache/towers/` (`src/run.rs` `to_cache`),
so the entries there now carry main 6e760cfc7's fingerprint. A branch with different sources misses once and
rebuilds; nothing else changed.

## For b6 (item 30), the measured causes

1. **30.1:** `game/ground` builds no floor and no opening on the drum side. The hall slab starts 23.6 to 24 studs
   from the stadium's last paving, the collar glass (`collar-0-7-0` on each tower) is one unbroken part across the
   joint, and the copied neck ends 16.6 short of the glass.
2. **30.2:** the Site and the district plate are cut to the tower's bounding rectangle; the hall slab is the
   chamfered outline. Twelve corner triangles (table in finding 2) plus the drum-side strip of finding 1.
3. **30.3:** every `LiftLobby` is on plan axes (`game/park/lobby.rs:10-12`) because `LiftTowerRows` takes a wall
   across plan x only; twelve lobbies are 29 degrees off, NEEDLE's two are square.
