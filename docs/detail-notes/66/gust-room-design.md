# Brief 66: MOONLIGHT's walls as a room of GUST (gust-room's design)

**Status: the final design, for the user's yes.** Nothing is built, and nothing is built before that yes (answer
21.16). The page the user judges is `docs/detail-notes/66/gust-room.html`; once accepted it is the spec
(`docs/ops/rules.md` "Building in the place"). Every piece, count and question is a row of the table embedded in the
page (`DATA`); this note's tables are written from the same table, and where they disagree the page's table governs.

Coordinates: plate x east, y north, 0 to 240; **d** is depth in from the plate's edge; **z** is on the datum (lower
floor 0; world height is z + 2,012). North, south, east and west are the plate's own sides.

## 0. What is decided (brief 66, the user's words)

- 21.16 "Yes, go on with it". 21.4 "Clad in GUST's finish": cladding on the solid parts only; the glass stays clear
  (answer 23). 21.17 "Oak panels there": the lower-floor panes on HWA's blank walls become TowerOak panels, no parts
  added; HWA's solid walls stay. 21.18 "West and north-west corner": five tiers on the west face, wrapping onto the
  north face to the corridor; south and east get the plain stone base. 21.19 "Yes, drop and shorten": one telescope
  per end goes and the lean rail is cut back for the 12-wide opening. 21.9 "Keep it tinted". 21.10 "Lift and stair
  only". 21.11 "No sign". Answer 3: the fins go.
- The director's calls: TowerConcrete stone; the oak upper band with the warm line; rise 2, tread 4; player-only seat
  pads; detailed; MOONLIGHT's glass material unchanged (F8 stays as it is: see-through parts beyond MOONLIGHT's glass
  do not draw from inside, so gust-hall carries its guards and lift on steel).

## 1. Findings, settled on the offline mock build (`studio/gates/mock_snapshot.py`'s build, this branch)

1. **The fins stand 0.327 outside the plate today**: fin boxes span -0.327 to 240.327 in plate x and y. Once they go,
   the only parts of the Building outside the plate are this design's steps and, at each corridor end, the 2-stud
   deck piece with the balustrade's turns (`endrun`) on it.
2. **The fins are 480 parts** (160 fins, a box and two root wedges each); Envelope's other 336 stay.
3. **The deck edge bands are 56 parts**: 7 on each of 8 edges (6 board bands and a brass line).
4. **Lean rails (9 parts each) and telescopes (6 each) are in `Portal/Garden`** (`Zones.Portal.Garden`).
5. **No code moves the fins** (`Kit.Motion`, `Build/Ambient.client.luau`); README sections 1 and 13 say they drift.
6. The mock's Building totals 55,954 parts against `building.sums`' 55,964; the four rows used here (Envelope 816,
   Structure 443, Portal 804, Portal/Garden 864) agree in count.

## 2. The concept

MOONLIGHT's outside stops being a facade and becomes the hall's inner wall, made of what GUST's outer glass wall is
made of on its court side, at its levels: a stone base (J's kerb to 2,002.5), a steel band at the main floor (J's
cross-bar at 2,032), oak, and a recessed warm line under the ceiling (J's lip at 2,090 and cove to 2,092). The base
steps down into the park as sitting steps. Nothing is added in front of view glass: the only pieces there are caps
on the existing mullions, within their width.

## 3. Keep-outs, reserved first

| Keep-out | Volume | Who reads it |
|---|---|---|
| The plate (b6's `Junction`, grown by 0) | x, y 0 to 240, z -12 to 80 | Everything of gust-hall and b6. All cladding is inside it, outermost face on the plate edge |
| The steps (new; b6 grows `Junction` by it) | W: x -20 to 0, y 0 to 260; N: x 0 to 144, y 240 to 260; z -11 to 0, and a seated player's height over each tread | gust-hall (agreed: its floor butts the first riser, promenade and columns beyond) |
| The two deck pieces (new) | x 187.4 to 199.6, 2.0 out from the plate edge at y 0 and y 240, z 18.8 to 20; the walk over them to the soffit | gust-hall's bridges butt them; its tower stays west of x 187.5 |
| View glass | every main-floor pane, and the tinted panes below | This design: nothing but mullion caps, 0.3 wide on 0.3 mullions |
| The corridor's east walk | x 187.5 to 199.7 at each end, floor to soffit | The lean rail and the telescope loop (cut and skipped by `Kit.Room.Gate`) |
| The balustrade's shoe | d 0.5 to 1.1 at the corridor's ends | The slab's set-back, 0.4, stays under it |

## 4. Every piece

| Class | Element key | Constructor | Finish | Shape | Place and size (plate; d = in from the plate edge; z on the datum) | Count | Layer | Declared contacts | Shadow |
|---|---|---|---|---|---|---|---|---|---|
| `kerb` | `room.base.S, .E, .N` | Room.base (new, Build/Room.luau) | TowerConcrete | box, one a run | d 0 to 0.4; z -12 to -9.5 (2,000 to 2,002.5); S a 0 to 240, E a 0.4 to 239.6, N a 144 to 240 | 3 | proud (plate edge) | bottom stud buried in J's slab (as the deck band today); back on the deck body; gust-hall's floor butts its face at 2,001.1 | yes |
| `course` | `room.base.S, .E, .N` | Room.base (new, Build/Room.luau) | TowerConcrete | box, one a bay in two courses | 5.8 wide between joint lines a = 3 + 6k (end pieces 2.9; 2.5 on E, whose run is 0.4 to 239.6); d 0.2 to 0.4; z -9.5 to -5.35 and -5.15 to -1. S 82, E 82, N 34 | 198 | field (0.2 back) | back on the deck body; bottom on the kerb; top under the cap | yes |
| `vjoint` | `room.base.S, .E, .N` | Room.base (new, Build/Room.luau) | TowerJoint | box strip on each joint line | 0.2 wide; d 0.25 to 0.4 (0.05 behind the field); two on each line, one a course: z -9.5 to -5.35 and -5.15 to -1, so none crosses the hjoint. S 80, E 80, N 32 | 192 | recessed | between two panels' ends, back on the deck body; its end on the hjoint's edge | no |
| `hjoint` | `room.base.S, .E, .N` | Room.base (new, Build/Room.luau) | TowerJoint | box strip, one a run | 0.2 high; d 0.25 to 0.4; z -5.35 to -5.15; the full run, passing between the vjoints' ends | 3 | recessed | between the two courses | no |
| `cap` | `room.cap.S, .N, .W, .E` | Room.base (new, Build/Room.luau) | TowerConcrete | Kit.run, closed loop of 4 | section 0.4 across (d 0 to 0.4), z -1 to 0 (2,011 to 2,012); corners butted by Kit.Joint | 4 | proud (plate edge) | on the courses (S, E, N east) or on the top tier (W, N west); back on the deck body | yes |
| `band` | `room.band` | Room.band (new) | TowerSteel | Kit.run, closed loop of 4 | section 0.4 across (d 0 to 0.4), z 16 to 19.8 (2,028 to 2,031.8); the 0.2 ledge strips and paving run over it as a nosing to 2,032 | 4 | proud (plate edge) | back on the main slab's edge (set back 0.4); under the ledge strips and the corridor's paving; the bridge-end deck pieces butt it | yes |
| `mcap` | `room.caps.<line> (14 lines)` | Room.caps (new), from Facade.bayRuns' posts | TowerSteel | box on each mullion's outer face | 0.3 wide (Kit.Detail.MULLION); d 2.5 to 2.7; main lines z 20.3 to 67.7 (134), lower lines z 0.3 to 15.7 (152) | 286 | 0.2 proud of the mullion | back on the mullion's outer face; ends level with the sill's top and the head's underside (it does not rest on them: their outer faces are at d 2.7, behind it) | yes |
| `pcap` | `room.caps.West, .East, .LowerWest, .LowerEast` | Room.caps (new) | TowerSteel | box, two on each corner post | 0.6 wide (Kit.Detail.MULLION_D), 0.2 thick, on the post's two outer faces; same levels as mcap | 16 | 0.2 proud of the post | back on the corner post | yes |
| `lintel` | `room.upper` | Room.upper (new, Build/Room.luau) | TowerSteel | Kit.run, closed loop of 4 | section 0.4 across (d 0 to 0.4), z 68 to 70 (2,080 to 2,082) | 4 | proud (plate edge) | back on the upper deck body (set back 0.4); over the glass head's line | yes |
| `frieze` | `room.upper` | Room.upper (new, Build/Room.luau) | TowerOak | Kit.run, closed loop of 4 | section 0.2 across (d 0.2 to 0.4), z 70 to 78 (2,082 to 2,090) | 4 | field (0.2 back) | back on the deck body; on the lintel; under the lip | yes |
| `batten` | `room.upper.S, .N, .W, .E` | Room.upper (new, Build/Room.luau) | TowerOak | box on each mullion line a = 3 + 6k | 0.6 wide; d 0 to 0.2; z 70 to 78; 40 a face | 160 | proud (plate edge) | back on the frieze (same finish) | yes |
| `lip` | `room.upper` | Room.upper (new, Build/Room.luau) | TowerSteel | Kit.run, closed loop of 4 | section 0.4 across (d 0 to 0.4), z 78 to 78.4 (2,090 to 2,090.4, J's cove lip level) | 4 | proud (plate edge) | on the frieze and battens; back on the deck body | yes |
| `cove` | `room.upper` | Room.upper (new, Build/Room.luau) | TowerGlow | Kit.run, closed loop of 4 | section 0.1 across (d 0.3 to 0.4), z 78.4 to 80 (2,090.4 to 2,092, J's cove level); recessed 0.3 behind the lip's face | 4 | recessed | back on the deck body; on the lip; top on the roof slab's underside | no |
| `tier` | `room.steps.W (9 segments), room.steps.N (5 segments)` | Room.steps (new, Build/Room.luau) | TowerConcrete | box, one a tier in each segment between aisles | tier i = 1..5: top z -11 + 2i (2,003 to 2,011); its front stands f = 24 - 4i outside the plate edge (20, 16, 12, 8, 4); it runs in to d 0.4 and sits on the tier below. W boxes: x -f to 0.4, y from 0.4 (clear of the south kerb, which runs through the corner) to 240; the north segment runs on to y 240 + f, so tier i fills its own corner square and the corner steps square, each tier's corner 4 inside the one below. N boxes: y 239.6 to 240 + f, x 0.4 to 144, butting the W box's east face at x 0.4 | 70 | outside the plate (21.8) | tier 1 on J's slab at 2,001; each tier on the one below; top tier under the cap; back on the deck body; gust-hall's floor (2,001.1) butts the first riser | yes |
| `astep` | `room.steps.W (8 aisles), room.steps.N (4 aisles)` | Room.steps (new, Build/Room.luau) | TowerConcrete | box, ten a walking aisle | aisle 6 wide; step j = 1..10: top z -11 + j, front 22 - 2j outside the plate edge (rise 1, tread 2: Plan's 1-stud riser). W aisles centred on y 11.68, 42.26, 72.84, 103.42, 134, 164.58, 195.16, 225.74 (gust-hall's floor courses); N on x 19.64, 51.88, 84.12, 116.36 (J's lattice lines) | 120 | outside the plate (21.8) | each on the step below; sides against the tier segments' ends (same finish) | yes |
| `sjoint` | `room.steps.W, .N` | Room.steps (new, Build/Room.luau) | TowerJoint | box strip on each tier's riser | 0.2 wide, the riser's height less the set at each end, proud by Kit.Detail.COPLANAR_SET; on lines a = 3 + 12k that miss an aisle: W 17 lines, N 10, on 5 risers | 135 | COPLANAR_SET proud of the riser | on its riser | no |
| `pad` | `room.steps.W, .N` | Room.steps (new, Build/Room.luau) | TowerOak | box, a Seat (Kit.boxAt className Seat) | 4 along, 2 deep (0.5 to 2.5 back from the riser's edge), Kit.Detail.SEAT_T thick, on tiers 2 to 5, facing the park. In each segment of length L: n = floor((L - 8) / 5.5) + 1 pads at 5.5 centres (1.5 apart), the row centred, so at least 2 clear at each end. No pad on the corner squares: W pads stop 2 short of y 240, N pads start 2 past x 0.4. W segments 8.28, seven of 24.58, 11.26: 1 + 28 + 1 = 30 a tier (120). N segments 16.24, 26.24, 26.24, 26.24, 24.64: 2 + 4 + 4 + 4 + 4 = 18 a tier (72) | 192 | on the tread | on its tier's top | yes |
| `endrun` | `portal.end.S, .N` | Facade.portalEnd, new option gate (Kit.Room.Gate) | house Fin (shoe), house Glass | Kit.run: shoe and glass | base z 19.8 (the slab's top, as today) throughout, top as today. West of the opening: from the interior glass line along the balustrade line (0.8 in) to centre line x 187.7, then out to 2.0 beyond the plate edge. East: a return on centre line x 199.3 from 0.3 inside the plate edge (level with the end mullion's inner face) out to 2.0 beyond it, 2.3 long. The shoe is 0.6 wide (x 187.4 to 188.0 and 199.0 to 199.6). 6 members an end where 2 stand today | 12 | as built | on the slab, then on the deck piece's frame at the same level (19.8); the boards lie between the shoes; gust-hall's guards start at the runs' outer ends; the east shoe (x 199.0 to 199.6) stands 0.1 clear of the wing glass line's end mullion (x 199.7 to 200.3), a declared clearance | yes |
| `gatepost` | `portal.end.S, .N` | Facade.portalEnd | house Fin | box | x 199.45 to 199.6 (0.15 wide, wholly on the shoe); y 0 to 0.3 at the south end (239.7 to 240 at the north); z 20.3 (the shoe's top) to 23.5 (the balustrade's top) | 2 | as built | bottom on the east return's shoe, which runs under it; west face on the return glass's east face; east face flush with the shoe's, 0.1 clear of the end mullion (the same declared clearance) | yes |
| `gatedeck` | `portal.end.S, .N` | Facade.portalEnd | TowerSteel | box | the deck piece's frame: x 187.4 to 199.6 (0.1 wider each side than gust-hall's deck, so the shoes stand wholly on it), from the plate edge out 2.0, z 18.8 to 19.8 (2,030.8 to 2,031.8: its top level with the slab's) | 2 | outside the plate (dir1's ruling) | inner face on the band; outer face butts gust-hall's bridge frame (2,030.8 to 2,031.6) and the lower half of its boards | yes |
| `gateboard` | `portal.end.S, .N` | Facade.portalEnd | TowerOak | box | the deck piece's boards: x 188.0 to 199.0 (between the two shoes), from the plate edge out 2.0, z 19.8 to 20 (2,031.8 to 2,032.0: the paving's thickness) | 2 | outside the plate (dir1's ruling) | on the frame; sides against the shoes; inner edge against the paving's nosing; outer edge butts gust-hall's boards, tops level | yes |

Total added: 1,413 (the two ends' 18 parts replace 4).

**Layers.** Three planes inside the plate: the plate edge (d 0: kerb, cap, band, lintel, lip, battens), the field
(d 0.2: stone panels, oak frieze) and the recess (joints 0.05 behind the field, the cove 0.3 behind the lip). The deck
bodies and the main slab's edge are set back from 0.15 (`Kit.Detail.RECESS`) to 0.4 (`Kit.Room.CladIn`), and the old
0.15 bands are removed, so no new face shares a plane with an old face of another finish. Pieces of different finish
that end on one level stand side by side (kerb and course, band and nosing). Linear members that turn the plate's
corners (cap, band, lintel, frieze, lip, cove, the ends' shoe and glass) are `Kit.run` runs, their corners made by
`Kit.Joint.plan`; nothing is mitred by hand.

**Finishes** come from one new table of roles, `Kit.Room.Finish` (Stone, Joint, Steel, Oak, Glow), each naming an
existing `Kit.SeoulTowers.Finish` entry. No swatch is added or changed.

## 5. What goes

| Removed | Parts | Row |
|---|---|---|
| Fins (8 Fins<line> models; mainLines and the two lower portal lines take the existing noFins option) | -480 | Envelope |
| Deck edge bands and brass lines (MegaDeckBelow and MegaDeckAbove Edge*, 7 parts each) | -56 | Structure |
| One telescope at each end (Telescope_192_2.4, Telescope_192_237.6, 6 parts each) | -12 | Portal/Garden |
| Lean rail posts: each rail has round(length / 8) posts, 7 at 55.7 long today, 5 at 43.4 long once cut | -4 | Portal/Garden |

**Existing pieces that change** (the page's `DATA.changed`):

| Piece | Built by | What changes |
|---|---|---|
| `LeanRail_0.8`, `LeanRail_238.4` | `Service.leanRail`, its rect's east end from `Kit.Room.Gate` | The rect's east end moves from x 200 to 187.7, so the oak ledge ends at x 187.55 on the west return's glass face. Ledge 1, posts 5 (was 7: `round(length / 8)`, 55.7 against 43.4), foot rail 1: 7 parts each (was 9) |
| `Telescope_192_2.4`, `Telescope_192_237.6` | `Zones.Portal.Garden`'s loop over `Plan.TELESCOPES` | Skipped: x 192 is inside the opening. `Telescope_185_*` stay, 2.1 west of the opening's edge |

## 6. Snapshot rows and the expected diff

| `building.sums` row | Today | After | Why |
|---|---|---|---|
| Envelope | 816 | 336 | fins out; the count of glass, sills, heads and mullions stays, the checksum moves with the oak panes |
| Structure | 443 | 387 | edge bands out; deck bodies and the slab's edge set back 0.4 |
| Room (new) | 0 | 882 | base 400, band 4, frame caps 302, upper band 176 |
| Room/Steps (new) | 0 | 517 | tiers 70, aisle steps 120, joints 135, seat pads 192 |
| Portal | 804 | 818 | the two ends: 18 parts where 4 stand |
| Portal/Garden | 864 | 848 | two telescopes (12 parts) and four lean-rail posts fewer |

Net +861: the Building goes from 55,964 to 56,825. The expected diff per element: `Envelope/Fins*` (8 models) gone;
`Envelope/GlassLowerSouth`, `GlassLowerNorth`, `GlassLowerWest` change one part's finish each; `Structure/MegaDeckBelow`
and `MegaDeckAbove` lose their `Edge*` models and their bodies move 0.25 in; `Structure/MainSlab`'s slab bodies move
0.4 in at the edge (ledge strips and paving unchanged); `Room/*` and `Room/Steps/*` new; `Portal/SouthEnd`,
`NorthEnd` rebuilt; `Portal/Garden/LeanRail_*` shorter, `Telescope_192_*` gone. Every other element's sum is unchanged.

## 7. Seats

House seats are `Seat` parts made by `Kit.boxAt(..., { className = "Seat" })`. `Kit.Seats.Roots` includes
`Dalbit.Building`, so the 192 pads get the house's "Sit" prompt with no new script. NPC seating comes from Plan
through `SeatGroups`; the pads are in no group, and NPCs do not reach the park (21.10). The Building's seats go
from 650 to 842.

## 8. The seam with gust-hall (agreed 2026-11-13)

- Its TowerPave floor (2,001.1) butts the steps' first riser on W and N west of x 144, and the kerb's face on S, E
  and N east of x 144. Promenade W at x -32 to -20, N at y 263 to 275. Nearest columns x -44.84 (W) and y 286.9 (N).
  The W aisles stand on its floor courses' lines.
- Bridges: x 187.5 to 199.5, deck 2,030.8 to 2,032.0, hung from the ceiling, starting 2.0 off the plate; guards 3.5
  high on centre lines x 187.7 and 199.3. They butt our deck pieces and touch nothing else of the building.
- North end: its lift and stair tower at x 166.5 to 187.5, y 242 to 263; its gallery guard takes over from our west
  return at y 242.
- The trimmer ring and the accepted ceiling stay; no light is aimed at the wall, and the wall carries none.
- Its bridge deck is TowerOak boards 0.4 thick (2,031.6 to 2,032.0) on a TowerSteel frame (2,030.8 to 2,031.6). Our two
  deck pieces take the same finishes with the frame's top at the slab's level (2,031.8) and boards 0.2 thick between
  the balustrade's shoes, so the shoes run on at one level; tops are level at 2,032.0. Our frame is 0.1 wider each
  side (x 187.4 to 199.6) so the shoes stand wholly on it. Sent to gust-hall.

## 9. Order of work and files

1. `Kit.luau`: `Kit.Room` (CladIn 0.4, the field and joint depths, the step values, Finish roles, and the opening:
   `GateWidth` 12, the house's primary-route width and gust-hall's bridge width, and `GateEastIn` 0.5, the bridge
   deck's edge inside the wing glass line; `Gate` is derived, `{ Plan.PORTAL_X1 - GateEastIn - GateWidth,
   Plan.PORTAL_X1 - GateEastIn }`, which is 187.5 to 199.5). Build-read values: they merge at the MOONLIGHT turn.
2. `Build/Room.luau` (new, `--!strict`): `base`, `band`, `caps`, `upper`, `steps`, each a pure spec function and a
   builder, one chunk per element key. `Build/init.luau`: `Systems.Room` after Envelope; `Systems.Structure` passes
   `CladIn` and no edges to `Structure.deck` and sets the slab's bodies back; `Systems.Envelope` gives the six main
   lines and the two lower portal lines `noFins` and the three HWA lower lines a full-length TowerOak tint;
   `Systems.Portal` passes the gate to `Facade.portalEnd`; `Zones.Portal.Garden` cuts each lean rail at the gate and
   skips telescopes inside it (the user, 21.19: "Yes, drop and shorten", recorded as a frozen-Plan change on the
   user's word).
3. `Build/Facade.luau`: `portalEnd` takes an optional gate (runs through `Kit.run`, the deck piece, the post).
   `Build/Structure.luau`: `deck` accepts an empty edge list (no change if it already does).
4. `Snapshot`/`building.sums` re-baselined for section 6's rows; `studio/gates/joints.luau`: the `GlassLower*`
   EXEMPT entries stay (names unchanged); new runs pass the joints and coplanar gate with no new exemption.
5. Tests: the route gate at `Kit.Npc.AgentRadius` on the turned frame (answer 24), since each opened end adds a
   walkable deck piece; a `room_joints_test` beside the other joint tests; `studio/gates/tests/service_joints_test.luau`, which
   builds the rails from `Plan.LEAN_RAILS` (line 176), takes the gate's cut; `build_mock_test` counts for the new system.
6. **Readers of the uncut Plan values.** These still read `Plan.TELESCOPES` and `Plan.LEAN_RAILS` whole and must
   take the gate: `studio/player/client/UpdraftRules.luau` (lines 130 and 194; gust-sky's, with the edge retirement)
   and `studio/player/tests/updraft.luau`; `studio/gates/tests/service_joints_test.luau` (176). `plans/render_plan.py`
   (547 to 640) and its rendered sheet stay stale (two telescopes and full rails at each end) until its Rust rewrite
   folds the gate into the plan source; the sheet says so nowhere, so `docs/ops/plan.md` gets a line.
7. gust-sky: `UpdraftRules` splits or retires `PortalSouth` and `PortalNorth` **before the openings go live**; b6
   grows `Junction` by the steps; README sections 1, 3, 5, 13, 18, 32.

**`Build.slice` stays byte-identical**: it calls `Structure.megaDeck` (not `deck`), `Structure.slab` with its own
bodies, `Facade.facadeBays` with no options (its fins stay) and `Facade.portalEnd` with no gate; none of those
default paths changes, and it does not call `Systems.Room`.

No Plan change: `render_plan.py` is not run. The two Plan-placed changes (a telescope per end, the rail's length) are
made by `Kit.Room.Gate` on the user's word (21.19), to be folded into the plan source at its Rust rewrite.

## 10. Open

For the user (the page's two questions): the final yes; and seat height (a tier is 2 high against the house's 1.2
seat, so feet hang: keep 2, recommended, or eight tiers of 1.25 by 2.5 in the same 20 run and 10 rise, 267 more parts: 42 tier pieces (14 segments by 3 more tiers),
144 pads (7 tiers of 48 against 192) and 81 joints (27 lines by 3 more risers)).
For the director: the updraft split's timing; b6's keep-out growth.
