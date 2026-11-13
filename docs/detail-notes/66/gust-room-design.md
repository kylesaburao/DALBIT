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
   deck piece with its two guards (`gateguard`).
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
| The two deck pieces (new) | x 186.7 to 199.5, 2.0 out from the plate edge at y 0 and y 240, z 18.8 to 20; the walk over them to the soffit | gust-hall's bridges butt them; its tower stays west of x 187.5 |
| View glass | every main-floor pane, and the tinted panes below | This design: nothing but mullion caps, 0.3 wide on 0.3 mullions |
| The corridor's east walk | x 187.1 to 199.1 at each end (12 clear), floor to soffit | The lean rail and the telescope loop (cut and skipped by `Kit.Room.Gate`) |
| The balustrade's shoe | d 0.5 to 1.1 at the corridor's ends | The slab's set-back, 0.4, stays under it |

## 4. Every piece

| Class | Element key | Constructor | Finish | Shape | Place and size (plate; d = in from the plate edge; z on the datum) | Count | Layer | Declared contacts | Shadow |
|---|---|---|---|---|---|---|---|---|---|
| `kerb` | `room.base.S, .E, .N` | Room.base (new, Build/Room.luau) | TowerConcrete | box, one a run | d 0 to 0.4; z -12 to -9.5 (2,000 to 2,002.5); S a 0 to 240, E a 0.4 to 239.6, N a 144 to 240 | 3 | proud (plate edge) | bottom stud buried in J's slab (as the deck band today); back on the deck body; gust-hall's floor butts its face at 2,001.1 | yes |
| `course` | `room.base.S, .E, .N` | Room.base (new, Build/Room.luau) | TowerConcrete | box, one a bay in two courses | 5.8 wide between joint lines a = 3 + 6k (end pieces 2.9; on E 2.5; a course stops 0.4 short of the SE and NE corners, on the quoin); d 0.2 to 0.4; z -9.5 to -5.35 and -5.15 to -1. S 82, E 82, N 34 | 198 | field (0.2 back) | back on the deck body; bottom on the kerb; top under the cap | yes |
| `vjoint` | `room.base.S, .E, .N` | Room.base (new, Build/Room.luau) | TowerJoint | box strip on each joint line | 0.2 wide; d 0.25 to 0.4 (0.05 behind the field); two on each line, one a course: z -9.5 to -5.35 and -5.15 to -1, so none crosses the hjoint. S 80, E 80, N 32 | 192 | recessed | between two panels' ends, back on the deck body; its end on the hjoint's edge | no |
| `hjoint` | `room.base.S, .E, .N` | Room.base (new, Build/Room.luau) | TowerJoint | box strip, one a run | 0.2 high; d 0.25 to 0.4; z -5.35 to -5.15; the full run, passing between the vjoints' ends | 3 | recessed | between the two courses | no |
| `quoin` | `room.base.E` | Room.base (new, Build/Room.luau) | TowerConcrete | box, one at the SE and NE corners [added for the joins rule] | 0.4 by 0.4 in plan, filling the corner to the plate edge on both faces; z -9.5 to -1. It closes the two faces' 0.2 recesses where they would run out through the corner; the hjoints stop on it | 2 | proud (plate edge) | on the two kerbs' crossing; under the cap; the S, N and E courses' ends on its faces | yes |
| `cap` | `room.cap.S, .N, .W, .E` | Room.base (new, Build/Room.luau) | TowerConcrete | Kit.run, closed loop of 4 | section 0.4 across (d 0 to 0.4), z -1 to 0 (2,011 to 2,012); corners butted by Kit.Joint | 4 | proud (plate edge) | on the courses (S, E, N east) or on the top tier (W, N west); back on the deck body | yes |
| `band` | `room.band` | Room.band (new) | TowerSteel | Kit.run, closed loop of 4 | section 0.4 across (d 0 to 0.4), z 16 to 19.8 (2,028 to 2,031.8); the 0.2 ledge strips and paving run over it as a nosing to 2,032 | 4 | proud (plate edge) | back on the main slab's edge (set back 0.4); under the ledge strips and the corridor's paving; the bridge-end deck pieces butt it | yes |
| `mcap` | `room.caps.<line> (14 lines)` | Room.caps (new), from Facade.bayRuns' posts | TowerSteel | box on each mullion's outer face | 0.3 wide (Kit.Detail.MULLION); d 2.5 to 2.7; the mullion's whole height and on to a border at each end [changed for the joins rule; was sill to head]: main lines z 20 to 68, ledge to soffit (134); lower lines z -0.2 to 16.2, deck top to slab underside (152) | 286 | 0.2 proud of the mullion | back on the mullion's, sill's and head's outer faces (d 2.7); foot on the ledge strip (main) or the deck's top (lower); head under the upper deck (main) or the main slab (lower) | yes |
| `pcap` | `room.caps.West, .East, .LowerWest, .LowerEast` | Room.caps (new) | TowerSteel | box, two on each corner post | 0.6 wide (Kit.Detail.MULLION_D), 0.2 thick, on the post's two outer faces, meeting on the corner's arris as a butt (one through, one stopping on it); same levels as mcap | 16 | 0.2 proud of the post | back on the corner post | yes |
| `lintel` | `room.upper` | Room.upper (new, Build/Room.luau) | TowerSteel | Kit.run, closed loop of 4 | section 0.4 across (d 0 to 0.4), z 68 to 70 (2,080 to 2,082) | 4 | proud (plate edge) | back on the upper deck body (set back 0.4); over the glass head's line | yes |
| `frieze` | `room.upper` | Room.upper (new, Build/Room.luau) | TowerOak | Kit.run, closed loop of 4 | section 0.2 across (d 0.2 to 0.4), z 70 to 78 (2,082 to 2,090) | 4 | field (0.2 back) | back on the deck body; on the lintel; under the lip | yes |
| `batten` | `room.upper.S, .N, .W, .E` | Room.upper (new, Build/Room.luau) | TowerOak | box on each mullion line a = 3 + 6k | 0.6 wide; d 0 to 0.2; z 70 to 78; 40 a face | 160 | proud (plate edge) | back on the frieze (same finish) | yes |
| `lip` | `room.upper` | Room.upper (new, Build/Room.luau) | TowerSteel | Kit.run, closed loop of 4 | section 0.4 across (d 0 to 0.4), z 78 to 78.4 (2,090 to 2,090.4, J's cove lip level) | 4 | proud (plate edge) | on the frieze and battens; back on the deck body | yes |
| `cove` | `room.upper` | Room.upper (new, Build/Room.luau) | TowerGlow | Kit.run, closed loop of 4 | section 0.1 across (d 0.3 to 0.4), z 78.4 to 80 (2,090.4 to 2,092, J's cove level); recessed 0.3 behind the lip's face | 4 | recessed | back on the deck body; on the lip; top on the roof slab's underside | no |
| `tier` | `room.steps.W (9 segments), room.steps.N (5 segments)` | Room.steps (new, Build/Room.luau) | TowerConcrete | box, one a tier in each segment between aisles | tier i = 1..5: top z -11 + 2i (2,003 to 2,011); its front stands f = 24 - 4i outside the plate edge (20, 16, 12, 8, 4); it runs in to the plate edge and sits on the tier below [changed for the joins rule: the boxes stop on the plate's face lines; they ran 0.4 into the plate]. W boxes: x -f to 0, y 0.6 (the south cheek) to 240. N boxes: y 240 to 240 + f, x 0 to 144 (the east cheek) | 70 | outside the plate (21.8) | tier 1 on J's slab at 2,001; each tier on the one below; top tier under the cap; back on the deck body; gust-hall's floor (2,001.1) butts the first riser | yes |
| `corner` | `room.steps.NW` | Room.steps (new, Build/Room.luau) | TowerConcrete | box, one a tier [added for the joins rule] | the corner square of tier i: x -f to 0, y 240 to 240 + f, same levels as its tier. One piece turns the corner, so each riser's outer corner is one block's arris and the two joints on each tread lie on the plate's two face lines produced (x = 0 and y = 240), not 0.4 off them | 5 | outside the plate (21.8) | on the corner piece below; south face on the W tier's end; east face on the N tier's end (same finish, declared) | yes |
| `back` | `room.steps.W, .N` | Room.steps (new, Build/Room.luau) | TowerConcrete | box, one a face [added for the joins rule] | the stone behind the steps inside the plate, where the deck body is set back: W x 0 to 0.4, y 0.4 to 240; N y 239.6 to 240, x 0.4 to 144; z -12 to -1. Hidden behind the top tier | 2 | proud (plate edge) | back on the deck body; the tiers' backs on its face; under the cap; its ends on the S kerb's and the N kerb's and courses' ends | yes |
| `cheek` | `room.steps.W (south end), room.steps.N (east end)` | Room.steps (new, Build/Room.luau) | TowerConcrete | box, one a tier at each open end [added for the joins rule] | a stepped stone kerb 0.6 wide (Kit.Detail.MULLION_D) that the tiers' ends stop on, each block 0.5 higher than its tier (tops z -8.5, -6.5, -4.5, -2.5, -0.5), stacked as the tiers are. South end of W: x -f to 0, y 0 to 0.6, its south face in the S base's plane. East end of N: x 144 to 144.6, y 240 to 240 + f, standing in front of the N kerb's west end; gust-hall's floor butts it at x 144.6 | 10 | outside the plate (21.8) | on the cheek block below; inner face on the tier's end; W cheek's east end on the S kerb's end at x 0; N cheek's south end on the N kerb's face at y 240 | yes |
| `astep` | `room.steps.W (8 aisles), room.steps.N (4 aisles)` | Room.steps (new, Build/Room.luau) | TowerConcrete | box, ten a walking aisle | aisle 6 wide; step j = 1..10: top z -11 + j, front 22 - 2j outside the plate edge (rise 1, tread 2: Plan's 1-stud riser). W aisles centred on y 11.68, 42.26, 72.84, 103.42, 134, 164.58, 195.16, 225.74 (gust-hall's floor courses); N on x 19.64, 51.88, 84.12, 116.36 (J's lattice lines) | 120 | outside the plate (21.8) | each on the step below; sides against the tier segments' ends, which are its border on both sides (same finish, declared); the top step level with tier 5, the bottom riser in tier 1's riser plane | yes |
| `sjoint` | `room.steps.W, .N` | Room.steps (new, Build/Room.luau) | TowerJoint | box strip on each tier's riser | 0.2 wide, the riser's height less the set at each end, proud by Kit.Detail.COPLANAR_SET; on lines a = 3 + 12k that miss an aisle: W 17 lines, N 10, on 5 risers | 135 | COPLANAR_SET proud of the riser | on its riser | no |
| `pad` | `room.steps.W, .N` | Room.steps (new, Build/Room.luau) | TowerOak | box, a Seat (Kit.boxAt className Seat) | 4 along, 2 deep (0.5 to 2.5 back from the riser's edge), Kit.Detail.SEAT_T thick, on tiers 2 to 5, facing the park. In each segment of length L: n = floor((L - 8) / 5.5) + 1 pads at 5.5 centres (1.5 apart), the row centred, so at least 2 clear at each end. No pad on the corner squares: W pads stop 2 short of y 240, N pads start 2 past x 0. W segments 8.08 (from the cheek), seven of 24.58, 11.26: 1 + 28 + 1 = 30 a tier (120). N segments 16.64, 26.24, 26.24, 26.24, 24.64: 2 + 4 + 4 + 4 + 4 = 18 a tier (72) | 192 | on the tread | on its tier's top | yes |
| `endrun` | `portal.end.S, .N` | Facade.portalEnd, new option gate (Kit.Room.Gate) | house Fin (shoe), house Glass | Kit.run: shoe and glass, as today but shorter | on the balustrade line (0.8 in) from the interior glass line to the west post's west face at x 186.7; base and top as today. 2 members an end, as today [changed for the joins rule: no turns out over the deck; the house balustrade stops on a post inside the plate] | 4 | as built | east end abuts the west gate post (Kit.run's abut) | yes |
| `gatepost` | `portal.end.S, .N` | Facade.portalEnd | TowerSteel | box, two an end [changed for the joins rule: was one house-Fin filler] | z 19.8 to 23.5 (slab to the balustrade's top). West post: x 186.7 to 187.1 (Kit.Room.GateRail wide, the guard rail's 0.4; its east face is the opening's west edge), 0.5 to 1.6 in from the plate edge, so the shoe (0.5 to 1.1), the glass, the lean ledge (0.95 to 1.6) and the foot rail (1.35) all end wholly on its west face. East post: x 199.1 to 199.7, 0 to 0.3 in, the end mullion's own 0.3 length, so its whole east face is on the mullion's west face; its west face is the opening's east edge. 12 clear between the two posts' inner faces (Kit.Room.GateClear, from Plan.CLEAR_PRIMARY) [both resized after the build of 2b67dbb27 found a part-borne ledge, a free rail end and a 0.15 gap] | 4 | as built | on the slab; the balustrade's shoe and glass and the lean rail's ledge and foot rail end on the west post's west face, each over its full section; the east post's east face lies wholly on the end mullion's west face; each carries a guard on its outer (plate-edge side) face | yes |
| `gateguard` | `portal.end.S, .N` | Facade.portalEnd | TowerClearGlass pane under a TowerSteel rail (gust-hall's bridge guard's section) | box: a pane and a rail each side [changed for the joins rule: was the house balustrade turned out] | on the bridge's guard lines, centre x 186.9 and 199.3 (rails' inner faces at 187.1 and 199.1, 12 apart), from its post out to 2.0 beyond the plate edge (west 2.5 long, east 2.0): pane 0.2 thick, z 20 to 23.2; rail 0.4 wide, z 23.2 to 23.5 | 8 | as gust-hall's guard | inner end on its post; foot on the paving, then on the deck piece's boards; outer end butts gust-hall's guard, same section, so the guard reads as one run from the post to GUST's glass | yes |
| `gatedeck` | `portal.end.S, .N` | Facade.portalEnd | TowerSteel | box [changed for the joins rule: gust-hall's frame section exactly] | the deck piece's frame: x 186.7 to 199.5 (the posts' outer faces; the guards' centre lines are 0.2 inside its edges), from the plate edge out 2.0, z 18.8 to 19.6 (2,030.8 to 2,031.6) | 2 | outside the plate (dir1's ruling) | inner face on the band; outer face butts gust-hall's bridge frame, same section | yes |
| `gateboard` | `portal.end.S, .N` | Facade.portalEnd | TowerOak | box [changed for the joins rule: gust-hall's board section exactly] | the deck piece's boards: x 186.7 to 199.5, from the plate edge out 2.0, z 19.6 to 20 (2,031.6 to 2,032.0) | 2 | outside the plate (dir1's ruling) | on the frame; inner edge against the band's top and the paving's nosing; outer edge butts gust-hall's boards, same section | yes |

Total added: 1,434 (the two ends' 20 parts replace 4).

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
| `LeanRail_0.8`, `LeanRail_238.4` | `Service.leanRail`, its rect's east end from `Kit.Room.Gate` | The rect's east end moves from x 200 to 186.85, so the oak ledge and the foot rail end at x 186.7 on the west gate post's face, which covers both sections whole. Ledge 1, posts 5 (was 7: `round(length / 8)`, 55.7 against 43.4), foot rail 1: 7 parts each (was 9) |
| `Telescope_192_2.4`, `Telescope_192_237.6` | `Zones.Portal.Garden`'s loop over `Plan.TELESCOPES` | Skipped: x 192 is inside the opening. `Telescope_185_*` stay, 2.1 west of the opening's edge |

## 6. Snapshot rows and the expected diff

| `building.sums` row | Today | After | Why |
|---|---|---|---|
| Envelope | 816 | 336 | fins out; the count of glass, sills, heads and mullions stays, the checksum moves with the oak panes |
| Structure | 443 | 387 | edge bands out; deck bodies and the slab's edge set back 0.4 |
| Room (new) | 0 | 884 | base 402, band 4, frame caps 302, upper band 176 |
| Room/Steps (new) | 0 | 534 | tiers 70, corner pieces 5, backing 2, cheeks 10, aisle steps 120, joints 135, seat pads 192 |
| Portal | 804 | 820 | the two ends: 20 parts where 4 stand |
| Portal/Garden | 864 | 848 | two telescopes (12 parts) and four lean-rail posts fewer |

Net +882: the Building goes from 55,964 to 56,846. The expected diff per element: `Envelope/Fins*` (8 models) gone;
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
  The W aisles stand on its floor courses' lines. The N steps' east cheek stands at x 144 to 144.6, so its floor butts
  the cheek at x 144.6 there (agreed).
- Bridges: see section 14 for the span (the 12-clear ruling); deck 2,030.8 to 2,032.0, hung from the ceiling, starting
  2.0 off the plate; guards 3.5 high. They butt our deck pieces and touch nothing else of the building.
- North end: its lift and stair tower at x 166.5 to 187.5, y 242 to 263; its gallery guard takes over from our west
  return at y 242.
- The trimmer ring and the accepted ceiling stay; no light is aimed at the wall, and the wall carries none.
- Its bridge deck is TowerOak boards 0.4 thick (2,031.6 to 2,032.0) on a TowerSteel frame (2,030.8 to 2,031.6), x 187.5
  to 199.5. Our two deck pieces take exactly that width and those sections (section 13), so frame and boards run
  through the butt; our guards beyond the plate edge are its guard's section. gust-hall agreed both, and
  confirmed the bridges stay at x 187.5 to 199.5 after its balcony redesign (21.28), which changes only the last 8 at
  J's glass. Its rail is 0.4 wide by 0.3 high; its panes run between hanger rods beside the deck, the first at y 248.5
  and y -4, so no post of ours needs a pitch.

## 9. Order of work and files

1. `Kit.luau`: `Kit.Room` (CladIn 0.4, the field and joint depths, the step values, Finish roles, and the opening:
   `GateClear` = `Plan.CLEAR_PRIMARY`, the clear walk between the posts' inner faces; `GateRail` 0.4, the bridge
   rail's width and the west post's; the east inner face is `Plan.PORTAL_X1 - 1.5 * Kit.Detail.MULLION_D` (199.1: the
   east post stands against the wing glass line's end mullion); `Gate` is derived, `{ east - GateClear, east }` =
   { 187.1, 199.1 }; the deck's span is `{ Gate[1] - GateRail, Gate[2] + GateRail }` = { 186.7, 199.5 }; section 14).
   Build-read values: they merge at the MOONLIGHT turn.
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

## 13. The joins audit (rule "Designed joins and grafts", brief 66 21.28)

Every join of section 4, checked: ends stop on a border, corners are one piece, an addition takes its host's grid and
language. "New piece" is an addition the build needs; "Changed" alters a piece of the accepted design and goes to the
user through gust-room. Written from the page's `DATA.joins`.

| Join | Verdict |
|---|---|
| W steps' south end | New piece: a stepped stone cheek (5) the tiers stop on, its face in the south base's plane. |
| N steps' east end at x 144 | New piece: the same cheek (5), in front of the north kerb's end. |
| NW corner of the steps | New piece: one corner block a tier (5); tier boxes now stop on the plate's face lines; a hidden stone backing (2) fills the set-back behind them. |
| Aisle steps against the tiers | Resolved as designed: the tier segments' ends are the aisle's border on both sides; top and bottom steps are level and flush with the tiers. |
| Steps against the park floor and the cap | Resolved as designed: gust-hall's floor butts the first riser on its course lines; the top tier meets the cap one riser below the lower floor. |
| Base at the SE and NE corners | New piece: a corner quoin (2). Without it each face's 0.2 recess ran out through the corner. |
| N base's west end at x 144 | Resolved by the cheek in front and the stone backing behind. |
| Cap, band, lintel, frieze, lip and warm line at the plate's corners | Resolved as designed: closed Kit.run loops, corners made by Kit.Joint (the house's joints rule). |
| Frame caps' ends | Changed: the caps run the mullion's whole height onto the ledge and soffit (main) and the deck top and slab (lower); they stopped in the air at the sill and head. |
| Band and nosing at the corridor's ends | Resolved as designed: the nosing changes from ledge to paving on the glass lines' end mullions; the deck piece's boards butt the nosing. |
| Deck piece against gust-hall's bridge | Changed: the piece takes the bridge's exact frame and board sections and width, so frame and boards run through the butt. Was 0.1 wider with thinner boards. |
| Balustrade against the bridge's guards | Changed: the house balustrade stops on a steel post inside the plate; from the two posts the bridge's own guard section runs out. Was the bronze-shoed balustrade turned out over the deck, with a filler post. |
| Lean rail's cut end | Resolved: ledge and foot rail end on the west post's face, as they end on the glass lines today. |

**Additions (19 parts):** `cheek` 10, `corner` 5, `back` 2 (Room/Steps 517 to 534), `quoin` 2 (Room 882 to 884).
**Changes to the accepted spec:** (1) `mcap` runs the mullion's whole height (same count); (2) the tier boxes stop on
the plate's face lines, 0.4 short of where they ran (same count, nothing seen); (3) the corridor's ends: `endrun` is
the balustrade as today but shorter (4 parts, was 12), `gatepost` is two steel posts an end (4, was 2 bronze
fillers), `gateguard` is new (8), and the deck piece takes the bridge's exact sections and width (4, same count):
Portal 818 to 820. Net +882 (was +861). `Kit.Room.Gate` is unchanged ({187.5, 199.5}, derived from `Plan.PORTAL_X1`);
the rail's cut end is at x 187.5.

**For the builders now:** `Room.caps` takes the full-height levels above. `Room.base` gains the two quoins and stops
the E, S and N courses 0.4 short of the SE and NE corners. The shell (Structure, Envelope) is unaffected. The steps
build from this section's rows. The corridor's ends build from these rows too: gust-hall has confirmed the bridge line.

**After the build of 2b67dbb27 (gust-room-build-ends ac094db48)**, two joins resolved by resizing the posts, counts
unchanged:
- **West post:** x 187.5 to 187.9, 0.5 to 1.6 in from the plate edge (was 187.4 to 188.0, 0.5 to 1.1). The shoe, the
  glass, the lean ledge (0.95 to 1.6) and the foot rail (1.35) now each end wholly on its west face at x 187.5, the
  opening's edge. `endrun` and the lean rail end at x 187.5 (were 187.4).
- **East post:** x 199.1 to 199.7, 0 to 0.3 in (was 0 to 0.6): the end mullion's own length, so no part of its east
  face stands off the glass.
- **Clear width:** 11.2 between the posts (x 187.9 to 199.1), equal to the bridge's rail-to-rail width (rails 0.4 wide
  on centre lines 187.7 and 199.3). `GateWidth` 12 is the deck's width, edge to edge, as intended. It is under the
  clearance standard's 12 for a primary route by 0.8, as gust-hall's bridge itself is; players only, no NPC route.
  For the director to accept or raise.

## 14. The opening is 12 clear (the director's ruling on 21.19 and the 12 primary-route standard)

This supersedes every earlier span for the corridor's ends in this note (sections 8, 12 and 13's "After the build"
paragraph; the 11.2 clear is rejected). The posts stand outside the 12. Counts are unchanged.

| Piece | Numbers (plate x; both ends) |
|---|---|
| `Kit.Room.GateClear` | `Plan.CLEAR_PRIMARY` = 12 |
| `Kit.Room.GateRail` | 0.4 (the bridge rail's width; the west post's width) |
| `Kit.Room.Gate` | { 187.1, 199.1 }: east = `Plan.PORTAL_X1 - 1.5 * Kit.Detail.MULLION_D`, west = east - `GateClear` |
| East post | x 199.1 to 199.7, 0 to 0.3 in from the plate edge (unchanged), against the end mullion |
| West post | x 186.7 to 187.1, 0.5 to 1.6 in (moved 0.8 west) |
| Balustrade (`endrun`) and lean rail | end on the west post's west face at x 186.7; the rail's rect east end 186.85; ledge 42.55 long, 5 posts (still 4 fewer) |
| Guards' centre lines | x 186.9 and 199.3; rails' inner faces 187.1 and 199.1 |
| Deck piece (frame and boards) | x 186.7 to 199.5, plate edge out 2.0; sections unchanged |
| Telescope at x 185 | stays; its base (184.2 to 185.8) is 0.9 west of the west post, still against the lean rail |
| Telescope at x 192 | skipped, inside the opening (unchanged) |

Every join of section 13 holds: shoe, glass, ledge and foot rail end wholly on the west post's face; the east post
lies wholly on the end mullion. **gust-hall agreed** (2026-11-13) and quotes the same Kit names: its bridge deck is x 186.7 to
199.5 (frame 2,030.8 to 2,031.6, boards 2,031.6 to 2,032.0), its guard lines 186.9 and 199.3, its hanger rods' centres
x 186.5 and 199.7 (first at y 248.5 and y -4). Its north tower and gallery shift 0.8 west, keeping their size: tower
x 165.7 to 186.7, y 242 to 263; gallery x 180.7 to 186.7, its south guard along y 242 meeting our west guard's line at
x 186.9. The head at J's glass and the balcony are unchanged.

A variant gust-hall first sent gust-room (the gate kept at 187.5 to 199.5 as the clear, deck 187.1 to 199.9) was
dropped by gust-hall: its east rail (199.5 to 199.9) and deck edge would run into the wing glass line's end mullion
(199.7 to 200.3), so the east post could not stand on a clean face.

## 15. Near-view detail (the build's additions)

The rule (the user, 2026-11-13, `docs/ops/rules.md` "Building in the place"): "the plan/design is the high level, the
actual roblox build should have high detail". The build keeps every piece of section 4 at its layout and adds the fine
detail a close look needs, each addition listed here. Written from the page's `DATA.detail`; where this section and
that table disagree, the table governs. A design: nothing here is built. Survey of the integrated build
`gust-room-build` 31cbea435, read from the code and the builder's recorded rows; no build was run for it.

### 15.1 What the build already carries beyond the accepted page

Against the page the user accepted (21.23), the build carries the joins audit's pieces (section 13), and nothing
else: its rows are Room 884, Room/Steps 534 and the two ends' 20, section 4's counts exactly.

| Piece | Class | Count | File |
|---|---|---|---|
| Stepped stone cheek at the steps' two open ends | `cheek` | 10 | `Build/RoomSteps.luau` (`stone`) |
| NW corner block, one a tier | `corner` | 5 | `Build/RoomSteps.luau` (`corners`) |
| Stone backing in the plate's set-back behind the steps | `back` | 2 | `Build/RoomSteps.luau` (`stone`) |
| Corner quoin at the SE and NE corners | `quoin` | 2 | `Build/Room.luau` (`Room.base`) |
| Steel gate posts, two an end (the accepted page had one bronze filler an end) | `gatepost` | 4 | `Build/Facade.luau` (`gateEnd`) |
| Bridge-section guards from the posts, a pane and a rail each | `gateguard` | 8 | `Build/Facade.luau` (`gateEnd`) |

Fine pieces the accepted page already had, which stay: the base's recessed joints (`vjoint` 192, `hjoint` 3), the
risers' joints (`sjoint` 135) and the frame caps (`mcap` 286, `pcap` 16).

### 15.2 What a close look still lacks, and the additions

**The family.** J's facade at near view (`facade-detail.md` sections 3 and 4) is jointed stone, steel shoes and caps
on oak, plates with pins, and nothing ornamental. The additions follow it, in three kinds:
- **Joints** are `TowerJoint` strips 0.2 wide standing `Kit.Detail.COPLANAR_SET` (0.02) proud of the stone, as the
  risers' `sjoint` and J's `kjoint`, on the base's own lines (a = 3 + 6k) or every second one.
- **Lines and trims** take the host's partner finish in J: `TowerSteel` on stone and on oak.
- **Fixings** (plates, clamps, post caps) are `TowerAccentMetalGust`, GUST's titanium, which J uses for the roof
  posts' shoes and caps. A fixing that stands only the set proud reads by its finish, and steel on steel would not
  read at all. It is one new role, `Kit.Room.Finish.Fixing`, naming the existing finish; no swatch is added.

Every piece is a box (one class has a two-member `Kit.run`), so no new shape is needed. `Room.PartSpec` needs two
small extensions: `Fixing` joins `Room.Role`, and a flag turns collision and touch off for the pads' cleats and
lines. None casts a shadow but `postcap`; all are structure but the pads' cleats and lines.

**What this qualifies.** Section 3's plate row ("all cladding is inside it") and the page's first check (only the
steps and deck pieces stand outside the plate) now hold to within `COPLANAR_SET`: three classes stand 0.02 past the
plate's edge ("Declared stand-outs" below). That is b6's `Junction` ruling as well as gust-hall's seam, so it goes
to both through the director before it is built.

| Class | Element key | Constructor | Finish | Shape | Place and size (plate; d = in from the plate edge, negative outside; z on the datum) | Count | Contacts and joins | Coplanar, clear width and walks | Seen from |
|---|---|---|---|---|---|---|---|---|---|
| `kjoint` | `room.detail.base.S, .E, .N` | RoomDetail.cladding (new, Build/RoomDetail.luau), written by Systems.Room | TowerJoint (role Joint) | box strip on the kerb's face, on each base joint line a = 3 + 6k (the vjoints' lines) | 0.2 wide (JointW); d -0.02 to 0 (Kit.Detail.COPLANAR_SET proud of the kerb's face); z -10.9 to -9.52 (2,001.1, gust-hall's paving top, to the set under the kerb's top). S 40, E 40, N 16 | 96 | on the kerb's face; foot on gust-hall's paving top; head the set short of the kerb's top arris, under the vjoint's line | Joint on Stone, the set proud: no shared plane. Stands 0.02 past the plate edge (declared, as sjoint). No walk: it is on a wall face | gust-hall's floor along the south, east and north-east faces: the kerb is at a player's feet |
| `capjoint` | `room.detail.cap.S, .N, .W, .E` | RoomDetail.cladding (new, Build/RoomDetail.luau), written by Systems.Room | TowerJoint (role Joint) | box strip on the cap's face on each cap joint line a = 3 + 12k (every second base line; the steps' riser lines), and a second on the cap's top where a player stands over it (W, and N west of x 144) | 0.2 wide. Face strip: d -0.02 to 0, z -0.98 to -0.02; 20 lines a face, 4 faces (80). Top strip: d 0.02 to 0.38, z 0 to 0.02; W 20 lines, N 12 (x 3 to 135) (32). S, E and N east have no top strip: the cap's top is 11 over the hall's floor there and no one sees it | 112 | on the cap; each strip the set inside the cap's edges, so the two do not touch at the arris | Joint on Stone, the set proud. Face strips on S, E and N east stand 0.02 past the plate edge (declared); on W and N west they are inside the steps' keep-out. Top strips are 0.02 high on the cap a player steps over: no walk narrowed. Below the view glass keep-out (z 0.3 up) | the top tier (W, N west): the cap is the last riser, and its top is underfoot. On S, E and N east the face strips are 10 over the hall's floor, straight above the jointed courses: not within reach, kept so the cap's stones read the same on every face (48 of the 80; the trade is the user's) |
| `bandplate` | `room.detail.band.S, .N, .W, .E` | RoomDetail.cladding (new, Build/RoomDetail.luau), written by Systems.Room | TowerAccentMetalGust (new role Fixing) | box: a square fixing plate, two on each mullion line a = 3 + 6k | 0.4 square (CladIn), d -0.02 to 0; centres 0.8 in from the band's edges: z 16.6 to 17.0 and 18.8 to 19.2. 40 lines a face; the upper plate is left out on lines 189 and 195 of S and N, where the deck piece's frame covers it (4) | 316 | on the band's face | Titanium on steel, the set proud: no shared plane. Stands 0.02 past the plate edge (declared). Clear of the deck pieces (x 186.7 to 199.5, z 18.8 up): the lower plates there are under the frame. No walk | the two bridges and gust-hall's tower landings and gallery (2.0 off the north face, x 165.7 to 186.7): the band is beside the deck; from the top tier it is 16 overhead |
| `anose` | `room.steps.detail.W, .N` | RoomDetail.steps (new, Build/RoomDetail.luau), written by Zones.Room.Steps | TowerSteel (role Steel) | box: a nosing insert on each aisle step's tread | 0.2 wide, 0.2 to 0.4 back from the step's edge, the aisle's width less the set at each end (5.96), z the tread's top to 0.02 over it. 12 aisles, 10 steps | 120 | on its step's tread; ends the set short of the tier segments' ends | Steel on Stone, the set proud of the tread. Inside the steps' keep-out (top step's insert to z -0.98). 0.02 high across the aisle: the 6 clear is kept | walking an aisle: the line marks each of the 10 risers, stone on stone otherwise |
| `tnose` | `room.steps.detail.W, .N, .NW` | RoomDetail.steps (new, Build/RoomDetail.luau), written by Zones.Room.Steps | TowerSteel (role Steel) | box: an edge line on each tier block's tread; on a corner block a Kit.run of two round the corner | 0.2 wide, 0.2 to 0.4 back from the riser's edge, the block's length less the set at each end, 0.02 proud. 14 segments by 5 tiers (70); 5 corner blocks, two members each (10) | 80 | on its tier's tread; the corner's two members butted by Kit.Joint | Steel on Stone, the set proud. 0.1 clear of the pads (0.5 back); the set clear of the tread joints. The walk behind the pads (1.5) is untouched | standing or sitting on a tier: the drop of 2 is marked on every tread |
| `tjoint` | `room.steps.detail.W, .N` | RoomDetail.steps (new, Build/RoomDetail.luau), written by Zones.Room.Steps | TowerJoint (role Joint) | box strip on the tread behind each riser joint, on the sjoints' lines (a = 3 + 12k that miss an aisle) | 0.2 wide, 0.02 proud of the tread, from the edge line's back (0.42 back) to 0.04 short of the riser behind (the cap's face on tier 5): 3.54 long. Where a pad or its cleats stand on the line (68 of them) it starts 0.02 behind the pad (2.52 back): 1.44 long. 27 lines by 5 tiers | 135 | on its tier's tread, in line with the sjoint below and behind | Joint on Stone, the set proud; it stops short of the edge line, the pad, and the riser joint behind, so no two strips touch. 0.02 high: no walk narrowed | on a tier: the stones read 12 long on the tread as they do on the riser |
| `cheekjoint` | `room.steps.detail.W, .N` | RoomDetail.steps (new, Build/RoomDetail.luau), written by Zones.Room.Steps | TowerJoint (role Joint) | box strip: the bed joint between two cheek blocks, on the cheek's outer face | 0.2 high, centred on z -8.5, -6.5, -4.5, -2.5 (each block's top), 0.02 proud of the outer face, from the upper block's front to the plate edge less the set at each end (15.96, 11.96, 7.96, 3.96 long). W cheek: on its south face (y 0). N cheek: on its east face (x 144.6) | 8 | on the cheek's outer face | Joint on Stone, the set proud. Stands 0.02 past the steps' keep-out face (declared, as sjoint), above gust-hall's paving. No walk | gust-hall's floor at the steps' two open ends: the cheek is the first thing met |
| `padcleat` | `room.steps.detail.W, .N` | RoomDetail.steps (new, Build/RoomDetail.luau), written by Zones.Room.Steps | TowerSteel (role Steel) | box: a cleat at each end of each seat pad | 0.1 thick along the tier, against the pad's end; 1.6 deep (0.2 inside the pad's front and back); z the tread to 0.3 over it (0.1 under the pad's top). No collision | 384 | on the tread; inner face on the pad's end | Steel beside Oak, back to back; its top is 0.1 under the pad's and its ends 0.2 inside, so no face shares a plane. Between pads 1.3 stays of 1.5, at a segment's end 1.9 of 2; neither is a walk (the walk is behind the pads) | sitting down: the oak is held to the stone |
| `padline` | `room.steps.detail.W, .N` | RoomDetail.steps (new, Build/RoomDetail.luau), written by Zones.Room.Steps | TowerSteel (role Steel) | box strip: the two board lines of each pad, along its length | 0.1 wide (Kit.Detail.SEAM_W), 0.02 proud of the pad's top, at a third and two thirds of its depth, the pad's length less the set at each end (3.96). No collision, no touch | 384 | on its pad's top | Steel on Oak, the set proud; the highest is at z -0.58, inside the steps' keep-out. The Seat is unchanged | sitting down: the pad reads as three oak boards |
| `postcap` | `portal.end.S, .N` | Facade.portalEnd's gateEnd (Build/Facade.luau) | TowerAccentMetalGust (role Fixing) | box: a cap plate on each gate post, the post's own plan | z 23.5 to 23.6. West post x 186.7 to 187.1, 0.5 to 1.6 in; east post x 199.1 to 199.7, 0 to 0.3 in | 4 | on the post's top; the east cap's east face on the end mullion | Stacked on the post, no overhang: its faces continue the post's above z 23.5, none overlaps another finish. Inner faces at x 187.1 and 199.1: 12 clear kept | walking through the opening: the post's top is at shoulder height |
| `guardclamp` | `portal.end.S, .N` | Facade.portalEnd's gateEnd (Build/Facade.luau) | TowerAccentMetalGust (role Fixing) | box: a clamp plate each side of a guard pane where it meets its post, at the foot and under the rail | 0.1 thick (the rail's 0.4 less the pane's 0.2, halved), 0.3 along the guard from the post's face, 0.3 high: z 20 to 20.3 and 22.9 to 23.2. West guard: x 186.7 to 186.8 and 187.0 to 187.1, 0.2 to 0.5 in. East guard: x 199.1 to 199.2 and 199.4 to 199.5, 0 to 0.3 out. 4 a guard, 4 guards | 16 | end on the post's face; inner face on the pane; top pair under the rail; foot pair on the paving (west) or the boards (east) | Titanium against glass and steel, back to back. Within the rail's width: inner faces at x 187.1 and 199.1, the rails' own, so 12 clear kept. The east pair is over the deck piece, inside its keep-out | walking through the opening: the glass is held to the post |
| `threshold` | `portal.end.S, .N` | Facade.portalEnd's gateEnd (Build/Facade.luau) | TowerSteel (role Steel) | box strip on the boards' inner edge, where they butt the paving's nosing | 0.2 wide, 0 to 0.2 out from the plate edge, z 20 to 20.02, x 187.0 (the west pane's face) to 199.1 (the east foot clamp's face): 12.1 long | 2 | on the boards; inner edge on the plate's line over the board and paving butt; ends on the pane and the clamp | Steel on Oak, the set proud; inside the deck piece's keep-out. 0.02 high across the opening: 12 clear kept | stepping from the corridor's paving onto the bridge |

**Not added, with the reason:**
- **A drip under the band.** The band already hangs 0.2 below the slab's underside (z 16 against 16.2): that edge is
  the drip.
- **Fixings on the lintel, batten end caps.** The lintel is at 2,080, 48 over the main floor and 34 over the tower's
  top landing, behind the ring beam: no one stands next to it. The battens end on the lintel and the lip, both
  borders. Option: plates on the lintel as on the band, 160 parts.
- **The joint between the stone cap and the band.** They do not meet: the lower floor's glass and oak stand between
  them (z 0 to 16). The cap's overhang of 0.2 over the courses is its shadow line.
- **Arris trims on the cladding.** Every corner is one piece (quoins, Kit.run loops butted by Kit.Joint); a trim would
  be a second finish in the plate's face.
- **A cap on the cheeks.** The cheek is its own coping, stone on stone, as J's kerb.
- **Gate post base plates.** No free side: the house shoe ends on the west post's west face, the pane on its outer
  face, the opening on its east; the east post stands on the plate edge against the end mullion. The foot clamps mark
  the foot.
- **A shoe under the guard panes, rail end caps, a deck edge trim, board lines.** Each would stop at the butt with
  gust-hall's bridge, whose guard, rail, frame and boards run through it plain. They follow the bridge: if gust-hall
  adds one, ours takes its section and pitch.

**Counts.** Cladding 524, steps 1,111, corridor ends 22: **1,657 parts**. Rows: Room 884 to 1,408, Room/Steps 534 to
1,645, Portal 820 to 842; the Building 56,846 to 58,503. The place stands at 414,397 parts
(`docs/DIRECTOR-HANDOFF.md`, the count after the move's turn; `docs/STATE.md` has 404,612 from 2026-11-11), so with
this design's 882 and these 1,657 it is about 416,936 of the 750,000 cap. Seats are unchanged (870).

**The trade-off, for the user.** This is the detailed option. The lean one drops the pads' cleats and board lines
(768), leaving 889. The lintel's plates (160) are the one piece left out for distance.

**Values (the design's own, for `Kit.Room.Detail`):** the proud set is `Kit.Detail.COPLANAR_SET`; joint and line
strips are `Kit.Room.JointW` wide; a nosing line stands 0.2 back from its edge; a band plate is `Kit.Room.CladIn`
square, 0.8 in from the band's edges; a cleat is 0.1 by 0.3, 0.2 inside the pad's depth; a board line is
`Kit.Detail.SEAM_W`; a clamp is half of `GateRail` less `Guard.PaneT` thick, 0.3 by 0.3; a post cap is 0.1 high; the
threshold is 0.2 wide. Levels and lines come from `Kit.Room`'s existing values (`Base`, `Band`, `Steps`, `Post`,
`Guard`, `Deck`, `Joint`).

**Declared stand-outs.** The plate's keep-out is grown by 0 (b6's ruling) and `Room.specs` asserts every piece inside
it. Four classes stand `COPLANAR_SET` past a keep-out face, declared by part name as `RoomSteps`' `PAST` table
declares `sjoint`: `kjoint`, `capjoint`'s face strips on S, E and N east, and `bandplate` past the plate's edge;
`cheekjoint` past the steps' south (y 0) and east (x 144.6) faces. Nothing else leaves a keep-out. A domed bolt
0.05 proud in place of the flat plate would need the plate's keep-out grown by 0.05 (b6's and the director's call)
and a cylinder in `Room.PartSpec`; it is not drawn.

**The seam with gust-hall** (sent to its designer, 2026-11-13; its reply is recorded here):
- `kjoint` stands on gust-hall's paving top and 0.02 over its edge at the plate. gust-hall's designer confirmed
  the level (2,001.1 wherever the paving meets our kerb) and found one mismatch: its 16 floor courses that land on
  our kerb (7 east, 7 south, 2 north-east; 3 wide, 2,001.1 to 2,001.2) butt the kerb's face exactly, so a joint on a
  line a course covers would sit 0.02 inside the course's end. **Asked, not yet agreed:** gust-hall stops those 16
  ends 0.02 short, the set its `kerbfill` keeps at J's kerb. Its designer has put this to its director; it is not in
  gust-hall's committed table (gust-hall-66-design 117cd1a73).
- `cheekjoint` stands 0.02 past x 144.6 and y 0, from z -8.6 up: above its paving, touching nothing of the hall.
- `bandplate` stands 0.02 past the plate at z 16.6 to 19.2 on all four faces. The bridges' frames butt the band only
  between x 186.7 and 199.5, where the upper plates are left out; the gallery's guard on y 242 is 2.0 clear.
- The corridor ends add nothing to the bridge's sections: guard, rail, frame and boards still run through the butt
  plain, and gust-hall's designer confirmed it adds no shoe, board lines, edge trim or end caps to the bridges. The clamps are at our posts only; the threshold lies on our 2.0 of boards, 0 to 0.2 out.

**For the builders.** One new module, `Build/RoomDetail.luau` (`--!strict`): `cladding()` and `steps()`, pure spec
functions over `Room.PartSpec`, built by `Room.write` into their own elements (`RoomDetailBaseS` and so on), so each
is fingerprinted and cached apart from section 4's elements, whose sums do not move. Keep-outs first: each function
places its pieces from `Kit.Room`'s values and asserts them against `Room.keepOuts()` with the declared stand-outs.
`tjoint` reads the pads' rule (`Steps.PadPitch`, `PadSpan`) to find the pads on its line. The ends' six pieces a
side go into `gateEnd`, in the `SouthEnd` and `NorthEnd` chunks. Checks to run at the build, none run here: the mock
joints and coplanar check, `build_mock_test` counts for the three rows, and the 12 clear between the posts.
