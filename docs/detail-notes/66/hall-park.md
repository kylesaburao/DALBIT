# Brief 66: the junction storey's hall and park (gust-hall's design, for b6's build)

**Status: accepted by the user (brief 66 answer 21.29), with the join corrections that answer asked for made
here.** The user answered every question but the last one (answers 21.20, 21.22 and 21.25 to 21.27) and asked
for two corrections, the floor's joins and the balconies (21.28). Section 12's last question names what those answers and corrections bring with them.
Nothing here is built. The artifact the user judges is `docs/detail-notes/66/hall-park.html`; once accepted it is
the spec and the build matches it piece for piece (`docs/ops/rules.md` "Building in the place"). This note is what
b6 builds from in `tools/rs/seoul-facades`.

**One set of numbers.** Every piece is a row of the table embedded in the artifact (`HALL.pieces`; the page's Export
section prints it as JSON with each piece's class, element key, finish, shape, centre, size and turn, the constants
`K` they were made from, every planting placement, Seat and light, the keep-outs and the check results). The drawing,
the counts here and the checks in section 10 all come from that table. Where this note and the table disagree, the
table governs. The accepted facade's table (`facade-detail.html`, `DATA.pieces`) is embedded beside it unchanged.

**The user's words this answers:** brief 66 answers 6, 7, 20, 21, 21.1 to 21.3, 21.5 to 21.7, 21.10, 21.12, 21.20
to 21.22, 21.25 to 21.28 and 23 (`docs/prompts/66-moonlight-move.md`).

## 0. The reading, and what the design rests on

1. **The reading (answered, 21.20).** The hall is J's whole inner volume between the building and J's glass, from
   the slab at 2,001 to the accepted ceiling at 2,092, made one designed interior; the park is that hall's floor,
   the court round the plate. The other reading, a separate tall hall room on part of the court, would put new
   walls between MOONLIGHT's glass and J's (against answer 23) and leave the rest of the volume a warehouse.
2. **What makes it a hall.** Four things, none of them a wall: eight columns to the roof, dressed as MOONLIGHT's
   own; oak beams over every column line; a paved floor whose stone courses repeat the ceiling and whose joins are
   all designed; and light from below on every column. The park lies in the fields those lines make.
3. **Nothing in the hall is open to the sky** (answer 21.5). Both balconies are open air but dry under the junction
   roof slab (underside 2,092, 30 past J's face). sky-rain has their footprints (section 13).
4. **What changes accepted pieces, each by the user's word or waiting for it:**
   - The balcony doors cut the accepted facade: two tier 2 panes and one sub-mullion out at each end, the
     sub-mullion kept below and above (accepted, 21.22; section 5).
   - Each column runs to the roof slab through the accepted ceiling over it (accepted, 21.26): hidden inside the
     eight are 16 studs of each of 8 accepted beams, 37 accepted rafter crossings and 16 accepted glow strips.
     Nothing moves or is re-cut.
   - The four north-south cross beams end on the trimmers' centre lines, 2.0 inside the accepted trimmers (7 ends,
     same oak, buried), and pass through the accepted beams (32 crossings) and rafters (5) they cross.
   - Three of the accepted ceiling's 64 Soffit lights sit inside the three east columns and come out (61 stay).
     This follows from 21.25 and waits for the user's word (section 12, question 17).
   - The accepted transom and the door's east jamb sub-mullion do not collide; a colliding sill and a colliding
     jamb block are set inside them. Neither accepted piece changes.
5. **The stair needs no change to `Plan.luau`.** It stands in the hall round the lift, reached from the north
   bridge, and uses `Plan.STAIR_RISER` 1 and `Plan.STAIR_TREAD` 3 unchanged. The balustrade and lean-rail openings at
   the corridor's two ends are gust-room's (the director's call); the two portal updraft edges' retirement and the
   lift's runtime are gust-sky's.
6. **The promenade turns along J's south-east chamfer.** The plate's south-east corner stands 23.9 from J's face,
   so a square 12 wide corner does not fit there (section 6).
7. **The two new finishes are both concrete** (21.27 allows two). A tower part takes its colour only from a
   finish, and MOONLIGHT's board bands are two tones, so the rings use the towers' existing brass (section 2).
   This uses the two differently from how the choice was put to the user: question 17.

## 1. Frame, levels and the seam with gust-room

**The J frame** is the facade's: x is the plate's east, z the plate's south, y studs above the street, origin on
GUST's axis. `Kit.Building = { plateX = 68, plateY = 134, ... }`, so x = plate x - 68 and z = 134 - plate y. The
plate is x -68 to 172, z -106 to 134. The corridor on 151 (the wind portal, `Plan.PORTAL_X1 = 200`, plate x 144 to
200) is x 76 to 132; its north end is z -106.

| Level | What |
|---|---|
| 2,001 | The slab's top (block 2) |
| 2,001.1 | The paving's top (0.1 of `TowerPave`) |
| 2,001.2 | Stone courses, crossing stones, border, door courts, column and tower stones, the doorways' thresholds |
| 2,001.3 | The eight corner stones' tops (2,001.1 to 2,001.3, sitting on the paving) |
| 2,012 | The lower floor: the park's limit in front of tinted glass |
| 2,032 | The main floor and the bridges' decks: the park's limit everywhere |
| 2,032.6 | The accepted transom's top: the bridge heads' and balconies' floor |
| 2,087 to 2,088 | The columns' oak collars; 2,086.7 to 2,087 their capital rings |
| 2,088 to 2,092 | Oak beams, accepted and new |
| 2,092 | The roof slab's underside; the columns' tops |

**The seam, agreed with gust-room's designer** (both designs carry these numbers). The bridges' clear width is
gust-room's Kit value: `Kit.Room.GateClear` = `Plan.CLEAR_PRIMARY` (12), with `Kit.Room.Gate` = {187.1, 199.1}
(plate x of the rails' inner faces) and `Kit.Room.GateRail` = 0.4:

| | gust-room's | gust-hall's |
|---|---|---|
| The plate and its faces | Everything in the plate; the stone kerb's face is the plate's edge, 2,000 to 2,002.5 | Nothing in the plate |
| Stepped seating (21.8) | West face, x -88 to -68, and north face west of the corridor, x -68 to 76.6 (a stone cheek at plate x 144 to 144.6), z -126 to -106, with the north-west wrap; first risers at x -88 and z -126 | The paving and the courses butt the first risers and the cheek. Columns stay 6 clear (the nearest edge is 16.8 off the west riser) |
| Their walking aisles | 6 wide, on the floor courses' lines | Courses 3 wide land on the risers on z 122.32 to -91.74 (west) and x -48.36 to 48.36 (north) |
| The 2.0 round the plate | The first 2.0 of each bridge's deck in the bridge's own section (frame 2,030.8 to 2,031.6, boards to 2,032.0, plate x 186.7 to 199.5), and its guards in the bridge's section from a post on the plate out to the 2.0 line (centre lines plate x 186.9 and 199.3, rails' inner faces 187.1 and 199.1); the balustrade and lean-rail opening, 12 clear, both ends | The paving, carried to the plate's edge on the south, the east and the north east of x 76.6, and the 16 courses that land on gust-room's kerb there, each stopping `Kit.Detail.COPLANAR_SET` (0.02) short of the kerb's face. The bridges and the gallery start 2.0 off |
| Ceiling | The upper band behind the trimmers | Every accepted piece stays; the new beams end on the trimmers' centre lines, 4 off the plate |
| Light | No light sources on the wall | Nothing aimed at the wall |
| Park entry (21.10) | No doorway from the park into MOONLIGHT | The park is reached by the lift, the stair and the four chamfer doorways |

## 2. Columns (8), their dress, and cross beams (4): answers 21.6, 21.7, 21.12, 21.21, 21.25 to 21.27

**MOONLIGHT's own columns, quoted:** `Plan.COL_R = 8` (diameter 16) at `Plan.COLS`, eight on a 100 pitch, built by
`Structure.megaColumn` (`studio/build/Build/Structure.luau`): `Kit.bands(z0, z1)` gives
`round((z1 - z0) / Kit.Detail.BAND)` equal bands (`BAND = 2`), each a cylinder in `P.Concrete` toned
`Kit.tone(colour, +/- Kit.Detail.TONE)` (`TONE = 5`), the first band light; a brass ring `Kit.Detail.RING_H` 0.3
high and `RECESS` 0.15 proud at the foot and at the capital.

**Eight columns** (21.25 "5 plus 3 on the east side"), each 16 across:
- **West court, five**, on J's mullion lines: four at the corners of a 64.5 by 183.5 rectangle (x -177.32 and
  -112.84, z -91.74 and 91.74) and one at its middle on the pond's island (x -145.08, z 0), 97.2 from each corner.
- **East court, three**, at x 199.4 on z -91.74, 0 and 91.74 (J's east mullion lines): 5.4 clear of the promenade,
  5.3 of the kerb's shoes, 1.3 of the accepted brackets, each under an accepted east-west beam.
- The north and south courts have none: a 16 wide column does not fit there.

| Class | What | Size | Finish | Layer | Touch | Count |
|---|---|---|---|---|---|---|
| `column` | Light board bands, 23 a column: the first, third, ... of 45 equal bands from the column's stone (2,001.2; bands 2.0178) or, for the pond's column, from the island's top (2,002; bands 2.0) to the roof slab | diameter 16, to 2,092 | `TowerBoardConcreteLight` (new) | `HallColumn` (new) | yes | 184 |
| `columnd` | Dark board bands, 22 a column | the same | `TowerBoardConcreteDark` (new) | `HallColumn` | yes | 176 |
| `colring` | A brass ring at the foot (2,001.2 to 2,001.5; on the island 2,002 to 2,002.3) and at the capital (2,086.7 to 2,087) | diameter 16.3, 0.3 high | `TowerAccentMetalSkyGate` | `HallRing` (new) | no | 16 |
| `collar` | An oak collar on the capital ring, under the beams (21.26) | diameter 16.6, 2,087 to 2,088 | `TowerOak` | `FacadeTimber` | no | 8 |
| `colpad` | A stone in the floor at each column's foot, level with the courses; it is the crossing piece for the courses that meet there, and the four uplights stand on it. The pond's column stands on the island | 20 square, 2,001.1 to 2,001.2 | `TowerConcrete` | `HallCourse` (new) | yes | 7 |
| `xbeam` | An oak cross beam on each north-south column line (x -177.32, -145.08, -112.84: z -110 to 138; x 199.4: z -110 to 131.55), one part, the accepted beams' section | 3 wide, 2,088 to 2,092 | `TowerOak` | `FacadeTimber` | no | 4 |

**How the capital stacks.** Shaft to the roof slab; brass ring 16.3 across at 2,086.7 to 2,087; oak collar 16.6
across at 2,087 to 2,088, its underside on the ring's top and its top on the beams' undersides. Ring and collar
have different diameters, so they share no side face; they meet face to face. The beams then run into the shaft.

**The two new finishes** (`Kit.SeoulTowers.Finish`; no other finish changes). In Kit each reads MOONLIGHT's own
palette entry rather than copying its numbers:

| Finish | In Kit | Material | Colour (derived) |
|---|---|---|---|
| `TowerBoardConcreteLight` | `{ Kit.Palette.Concrete[1], Kit.tone(Kit.Palette.Concrete[2], Kit.Detail.TONE) }` | Concrete | 163, 158, 150 |
| `TowerBoardConcreteDark` | `{ Kit.Palette.Concrete[1], Kit.tone(Kit.Palette.Concrete[2], -Kit.Detail.TONE) }` | Concrete | 153, 148, 140 |

`Kit.Palette.Concrete` is 158, 153, 145. Neither tone equals `TowerConcrete` (166, 169, 170), so both are needed,
and that uses the two finishes 21.27 allows. The rings therefore take the towers' existing brass,
`TowerAccentMetalSkyGate` (Metal, 176, 140, 72); `Kit.Palette.Brass` is 181, 146, 88. A third finish reading
`Kit.Palette.Brass` is question 17's option (b).

**Answer 23 and the east three.** They stand 22.4 from MOONLIGHT's east glass and take 48 of its 234 seen square
on (21 in 100). They are as far from the glass as the accepted brackets allow, and each stands in front of one of
J's mullions and its oak post, so it hides a line the facade already draws. The west five stand in front of HWA's
solid lower walls and gust-room's steps.

**Hidden light between the beams** is the accepted glow strips and Soffit lights plus 28 more under the four cross
beams, midway between lattice lines, all `kit:ParkSoffit` on their beams' sides (section 8).

## 3. The floor and its joins (199): answer 21.28

**The joins rule.** Linear members that meet do meet, and no two coplanar faces show. No two floor pieces
overlap except at a designed join, the corner stone: a piece lies beside another or on it, never in it. Every stone length ends square on something.

| Class | What | Size | Finish | Layer | Count |
|---|---|---|---|---|---|
| `floor` | The paving: 9 slabs that meet edge to edge, from 4.8 inside J's face to gust-room's risers and cheek on the west and north-west and to the plate's edge elsewhere, and a 15 square in each corner under its door court | 2,001 to 2,001.1 | `TowerPave` | `HallFloor` (new) | 13 |
| `border` | A stone border along the foot of each main face. It stops its own width (1.8) short of the floor's corner, where the door court's end edge crosses it, so border and court touch and do not overlap. The courses end on it; it lies on the paving | 1.8 wide, 2,001.1 to 2,001.2 | `TowerConcrete` | `HallCourse` | 4 |
| `kerbfill` | One strip a kerb length (the facade's 50 kerb rows, doorways in), between the mullions' shoes: the 0.18 between the border or door court and the kerb, stopping 0.02 short of the kerb's face, the kerb joints' set. Each ends at the floor's corner, where the next face's fill starts: they touch at a point. No slab shows at the kerb's foot | 2,001 to 2,001.2 | `TowerConcrete` | `HallCourse` | 50 |
| `cornerstone` | A round stone at each of the floor's eight corners, sitting on the paving and 0.1 proud of the stone round it: the designed join where a border's end, a door court's corner and two kerb fills' ends meet, all in the same stone; those ends touch each other and do not overlap. The layers reject wedges and a square end cannot be mitred, so the 45 degree turn is a round stone, as the facade turns its kerb on a drum | diameter 6.4, 2,001.1 to 2,001.3 | `TowerConcrete` | `HallCourse` | 8 |
| `court` | A stone door court at each chamfer, square to it, the chamfer's whole width (52.84), from 4.8 to 21 inside the face. It lies on the paving, its two outer corners under corner stones; the promenade crosses it | 2,001.1 to 2,001.2 | `TowerConcrete` | `HallCourse` | 4 |
| `apron` | The 0.2 between each doorway's threshold and its court, 14 wide | 2,001 to 2,001.2 | `TowerConcrete` | `HallCourse` | 4 |
| `course` | A stone course under a ceiling beam. Each length runs between two things it lands on square | 3 wide, 2,001.1 to 2,001.2 | `TowerConcrete` | `HallCourse` | 83 |
| `crossing` | One stone where two courses cross; the lengths butt its sides. Where a column stands on the crossing, its stone is the crossing piece | 3 square, 2,001.1 to 2,001.2 | `TowerConcrete` | `HallCourse` | 22 |
| `colpad`, `towerpad` | The columns' stones (section 2) and the tower's stone (section 6) | | `TowerConcrete` | `HallCourse` | 7, 4 |

**What a course lands on** (166 ends): a crossing stone (83), the kerb border (31), a column's stone (21),
gust-room's riser (14) or kerb (16), the tower's stone (1). North and south of the building the courses run on
under the trimmer to gust-room's kerb or riser. The 16 that land on gust-room's kerb stop
`Kit.Detail.COPLANAR_SET` (0.02) short of its face, the depth gust-room's kerb joints stand proud, so a joint on
a course's line clears the course's end; the build reads that Kit key (`K.MOON_KERB_SET` in the table). The pond's rim is also a landing. A length that would
end anywhere else, near a door court or under a beam's free end, is not laid (10 such lengths), so some beams near
the corners have no course under them. No course touches a door court.

**The four doorways** (answer 7) are the facade's section 9, built with the park. Each threshold (2,001.2) meets
its apron and court level; the paving beyond is 0.1 lower, under one riser. Each doorway's lane, 14 wide, 12
high, 40 into the hall, holds only floor pieces. One hedge bed (`cornerbed`, 3.6 deep, `TowerLeaf`) stands on each
court against the kerb, on the long side of the lane, clear of the corner stones.

## 4. The corridor's bridges (answer 21.1)

Both bridges: 12 clear between the rails' inner faces (x 119.1 to 131.1, gust-room's gate at plate x 187.1 to
199.1) along the whole run; deck x 118.7 to 131.5 (12.8 wide), guard centre lines x 118.9 and 131.3, deck top
2,032.0, 30.9 above the park, from 2.0 off the plate (z -108; z 136) to the head. Hung on 0.4 rods beside the
deck, on rafter lines: north z -114.5 to -146.5 every 8 (the west rods start at z -130.5, past the gallery); south
z 138 (the trimmer) and 146.5. The rods stand outside the deck's edges (centres x 118.5 and 131.7). A paper lantern hangs under each bridge's
middle on a cap fixed to the frame (`hunglantern` 2, `hungcap` 4). Nothing of a bridge stands in the park.

| Class | What | Size | Finish | Layer | Count |
|---|---|---|---|---|---|
| `deck` | Steel frame under the boards: bridges, heads, balconies, the tower's gallery | 0.8 deep (balconies 0.4) | `TowerSteel` | `HallDeck` (new) | 7 |
| `board` | Oak boards on a frame | 0.4 | `TowerOak` | `HallBoard` (new) | 7 |
| `rod` | A hanger from beside a deck's edge to a rafter (2,090.4), a trimmer (2,087) or the roof slab; four more through the stair's corners | 0.4 square | `TowerSteel` | `HallRod` (new) | 28 |
| `guard` | A clear pane 0.1 inside a deck's or tread's edge | 0.2 thick, 3.2 high | `TowerClearGlass` | `HallGuard` (new) | 58 |
| `rail` | A steel rail on each pane; its top is `Plan.BALUSTRADE_H` 3.5 over the walk. At a corner the rails and the panes each meet exactly: one runs through and the other stops on its face | 0.4 by 0.3 | `TowerSteel` | `HallRail` (new) | 58 |
| `guardpost` | A steel post at each side of a bridge where it meets its head, on the bridge's deck against the head's edge. The bridge's rail (top 2,035.5) and the head's rail (top 2,036.1) each die into it; nothing overlaps | 0.4 square, 2,032 to 2,036.1 | `TowerSteel` | `HallRail` | 4 |

**F8.** Seen from inside MOONLIGHT through its own Glass-material glass, the clear guard panes and the lift's panes
may not draw. The rails, rods and the lift's steel frame carry them.

## 5. The balcony doors, heads and balconies, on the facade's lines (answer 21.28)

**The door** is as accepted (21.22): the middle two panes of the mullion bay x 112.84 to 145.08, tier 2 (2,032.6
to 2,045), 14.52 wide by 12.4 high, on the north and south faces. Its jambs are the accepted sub-mullions on x
121.30 and 136.62; its head is the accepted ring transom; its sill is the accepted transom. Its size does not
change. The X brace's node is west of the bay and the brace runs under the balcony, 0.81 clear.

**Rows of the accepted facade that change:**

| End | Removed | Added (`fsub`, `TowerSteel`, `FacadeFrame`, key `junction.bay.N` or `.S`) |
|---|---|---|
| N | 2 `pane` (x 125.13 and 132.79, 2,038.8), 1 `sub` (x 128.96) | the same sub-mullion 2,002.5 to 2,032.6 and 2,045 to 2,090 |
| S | the same three | the same two |

**Redrawn so everything sits on the facade's own lines:**

- **One level floor at the transom's top, 2,032.6.** The bridge's last 9.2 is a head one 0.6 step up (under one
  riser); the head, the sill and the balcony are level, so the floor runs through the door without a step in it.
- **The head** runs from the bay's mullion flank (x 114.04) to the door's east jamb (x 136.82), 22.78 wide, a near
  even flare either side of the bridge. Its west guard ends on the bead of the mullion; its east guard, on the
  jamb sub-mullion's line, ends on that sub-mullion's hall face; its two hall-side guards stand flush on the head's hall edge
  and run from the head's side guards to the guard posts at the bridge's sides. West of the door the head faces the bay's first pane, which is glazed and is the guard.
  Two rods hang it from the rafter over its hall edge.
- **The sill and the jamb.** A colliding steel `sill` set 0.02 inside the accepted transom's section, the head's
  width, gives the 2.0 between head and balcony a floor. A colliding steel `jamb` block set 0.02 inside the east
  jamb sub-mullion, 3.5 high, closes the door's east side to the glass. (2 and 2, `HallFrame`.)
- **The balcony** is the door's own width, x 121.10 to 136.82 (15.72), from the glass 12 out, floor 2,032.6. Its
  two side guards stand on the jamb sub-mullions' lines and start at the sub-mullions' outer faces; the front
  guard closes the corners: its pane runs between the side panes' outer faces and its rail the deck's width, and
  the side panes and rails stop on its inner faces. The sill runs to the transom's outer face, so it meets the
  balcony's deck. Four rods hang it from the roof slab. A player who goes over the rail lands on the
  ring 31 below, or on the band beyond it if they sprint, where answer 7's updraft edges are the catch.
- **The head cannot stop at the corridor's east glass line** (x 132): the accepted door's east jamb is 4.8 past
  it, and the guard has to land on that jamb.

## 6. The promenade, the lift and the stair

**The promenade** is a 12 wide ring kept clear of everything but floor pieces (`Clearance standard`, primary
routes 12): west x -100 to -88 against gust-room's first riser; north z -141 to -129; east x 174 to 186; south z
136 to 148. At the south-east it turns along the chamfer: a 12 by 28 lane square to the chamfer from the plate's
corner. The bridges cross over it at 2,030.8.

**The tower** (answers 21.2, 21.3, 6) stands at the north end only, west of the bridge and inside the corridor's
own width: x 97.7 to 118.7, z -129 to -108, 2.0 off the plate, on its own stone.

| Class | What | Finish | Layer | Count |
|---|---|---|---|---|
| `towerpad` | The stone the tower stands on: four slabs round the lift shaft, the tower's footprint, level with the courses. The stair's last riser lands on it; the course from the north border ends on it | `TowerConcrete` | `HallCourse` | 4 |
| `shaftpost` | Four posts 0.8 square at the lift shaft's corners (x 103.7 to 112.7, z -123 to -114), 2,001.1 to 2,046 | `TowerSteel` | `HallFrame` (new) | 4 |
| `shaftring` | Ring beams between the posts: over each cab, under the upper cab's floor, at the head | `TowerSteel` | `HallFrame` | 16 |
| `shaftglass` | Clear panes between posts and rings; the stair's inner guard | `TowerClearGlass` | `HallGuard` | 20 |
| `cab`, `cablight`, `liftleaf` | A cab at each stop: a steel floor plate and door head, a lit ceiling panel, two clear leaves 2.5 by `Plan.LIFT_DOOR_H` 8.5 | `TowerSteel`, `TowerHanji`, `TowerClearGlass` | `HallFrame`, `HallGlow` (new), `HallGuard` | 4, 2, 4 |
| `tread` | Oak, 6 wide, 1 thick, 3 deep plus 0.4 under the oak above; three a side | `TowerOak` | `HallBoard` | 23 |
| `landing` | Oak, 6 by 6, 1 thick, at a corner every 4 of height: NW 2,028, SW 2,024, SE 2,020, NE 2,016, NW 2,012, SW 2,008, SE 2,004 | `TowerOak` | `HallBoard` | 7 |

**The stair** winds down round the lift from a level gallery at 2,032 on the tower's east side (x 112.7 to 118.7,
z -129 to -108), which joins the bridge's west edge. 31 risers: 30 of `Plan.STAIR_RISER` 1 and the last 0.8 onto
the tower's stone; treads `Plan.STAIR_TREAD` 3. Outer edges carry guards; the lift's glass is the inner guard. Four
rods through the outer corners hang the landings.

**The lift** is a two-stop teleport ride, as the house lifts are (README section 22): the park cab's floor is
2,001.2 with its door on the north face (at x 108.2, z -122.7); the 151 cab's floor is 2,032.0 with its door on the
east face (x 112.2, z -118.5) onto the gallery. Doors are 5 wide. The runtime, and sliding the `liftleaf` doors, is
gust-sky's.

## 7. The park

A Korean garden on the hall's floor, in the fields the courses make.

| Class | What | Size | Finish | Layer | Count |
|---|---|---|---|---|---|
| `lawn` | Grass in a field, walked on. A field that meets a column's stone is two boxes, the stone's corner cut out | 2,001.1 to 2,001.4 | `TowerLawn` | `HallBed` (new) | 24 |
| `moss` | Moss ground in a field; the planting stands in it | 2,001.1 to 2,001.5 | `TowerLeaf` | `HallBed` | 49 |
| `bededge` | Stone strips round each planted bed, closed on every side | 0.4 wide, 0.1 proud | `TowerConcrete` | `HallCourse` | 176 |
| `cornerbed` | The hedge bed on each door court | 3.6 deep | `TowerLeaf` | `HallBed` | 4 |
| `pondfloor`, `water` | The pond's dark floor and one sheet of water 0.6 deep; players wade | | `TowerGiwa`, `TowerWater` | `HallBed`, `HallWater` (new) | 1, 1 |
| `pondrim` | A stone rim round the pond, a seat | 1.5 wide, to 2,002.1 | `TowerConcrete` | `HallCourse` | 4 |
| `island` | A round stone island at the pond's middle, round the column there | diameter 26, to 2,002 | `TowerConcrete` | `HallCourse` | 1 |
| `stone` | Stepping stones on the two lattice lines that cross the pond, rim to island (12); two step stones at the maru | 3 square, 1.5 apart | `TowerConcrete` | `HallCourse` | 14 |

**The pond** is the square pond with a round island (x -175.82 to -114.34, z -29.08 to 29.08), two bays by two in
the west court, with the middle column on its island.

**The west court** (x -212.7 to -100) holds the garden: pines and maples along the west glass, bamboo at the north
and south ends, the pond, a maru deck on its north edge, two lawns with pyeongsang south of it, a zelkova grove,
stone benches on the lawns beside the promenade. **The north strip** alternates bamboo or azalea beds with bench
lawns. **The east court** has two strips either side of the course under its cross beam: low maple beds and bench
lawns on the promenade's side, azalea beds on the glass side, all under 2,012. **The south strip** is a hedge bed
that ends on the kerb border.

**Planting** is placement rows (`HALL.plants`: kind, key, place, height, spread), each built as an existing kind in
seoul-facades. The kinds are read for their parts and sizes only; no row depends on SKY GATE's park.

| Kind | Built as | Height | Placements | Parts | Lean |
|---|---|---|---|---|---|
| `pine` | A pine trunk of 3 lengths and 4 pads of 4 (lean: 2 pads) | 22 to 28 | 17 | 323 | 187 |
| `zelkova` | `planting::tree` (8) with garden_fit's limbs, lobes, soil ring and understorey | 24 to 29 | 3 | 48 | 24 |
| `maple` | A trunk with a crown of 3 on it and a side crown of 4 | 12 to 16 | 17 | 136 | 85 |
| `lowmaple` | As the maple, under the lower floor's level | 7 to 9.5 | 7 | 56 | 35 |
| `bamboo` | 3 culms, each with a crown of 3 and 2 node rings | 18 to 26 | 65 | 1,170 | 780 |
| `azalea` | An azalea of 3 discs | 1.6 to 2.4 | 144 | 432 | 432 |
| `hedge` | A shrub of 3 discs | 1.8 to 2.2 | 110 | 330 | 330 |
| `rock` | A rock of 2 with garden_fit's 2 extra pieces and moss pad | 1.5 to 3.5 | 14 | 70 | 28 |
| `fern` | An understorey shrub of 3 discs | 1 to 1.6 | 45 | 135 | 0 |
| | | | 422 | 2,700 | 1,901 |

No plant stands on a column's stone: a rock keeps its whole spread off it, any other plant its stem. The west court draws from one seed and the other courts from their own
(`SEED_OTHER_COURTS` in the generator). Against the first design (5b414f6ce): the north strip's 35 placements are
value for value the same; the west court lost 20 on the column stones; the east court is re-laid in two strips for
the east columns and their course; the south strip's beds moved 1.5 to end on the border; the door courts' beds are
shorter for the corner stones.

**Seats float in the room, off the walls** (83 parts, 42 Seats): four pyeongsang on the two lawns south of the
pond (each 6 parts: a top 10 by 7 at 1.2, a frame and four legs, with two cushions and a floor lantern), a maru
deck 24 by 16 at 1.0 with four cushions and two lanterns, and 15 stone benches of 3 (a seat 8 long on two blocks)
standing free on lawns; a bench that would stand on a column's stone moves along its lawn to 1.5 clear. Every
`HALL.seats` row carries `facing`, a yaw in J's frame (the sitter looks along (cos f, 0, sin f)), square to its
host: a bench faces across its length, toward the pond's line (z 0) in the west and east courts and out to the
glass in the north strip, except that a bench with a column's stone within 10 ahead turns to face the other way; the two cushions on a pyeongsang face each other; the maru's cushions face the pond.
Players may climb all of it; nothing is an anti-climb piece.

## 8. Light

Every kind is a `Kit.Light` entry; rows carry no values of their own (a kit row's light takes its kind's brightness,
range, colour and shadows at build).

| Kind | Where | Count |
|---|---|---|
| `kit:GardenUplight` (SpotLight up, 1, range 36, 40 degrees) | A steel block (`uplight`, 1 square by 0.5): four round each column's foot, 9 off its centre on its stone or the island, 0.35 clear of the foot ring (32); 15 more under tall trees | 47 |
| `kit:GardenBollard` (PointLight 0.6, range 10) | A steel bollard 0.5 square by 2.4 with a lit head on the promenade's outer edge every half bay | 34 |
| `kit:ParkSoffit` (SurfaceLight 0.05, `Kit.Light.Soffit`'s range, no shadows) | Under the four cross beams, midway between lattice lines, so none meets a column; on the beam's long side face, the face square to its length, one hand for every beam (brief 79 item 15, `game::light_face`) | 28 |
| `kit:GardenLantern` (PointLight 0.8, range 14) | In each floor lantern (6) and under each bridge (2) | 8 |
| `kit:GardenStep` (SurfaceLight 0.5, range 6) | Under the stair's landings (7) and at the pond's rim (4) | 11 |
| `kit:LiftCar` (SurfaceLight 1.5, range 24) | In each lift cab's ceiling panel | 2 |
| `kit:GardenPond` (PointLight 3, range 14, no shadows; lit at night with the garden) | On invisible carriers on a ring over the pond, `Kit.Hall.Pond`: 12, radius 20 from the water's centre, 0.4 over its top, half a step round from the lattice lines so none is over a stepping stone (brief 79 item 15) | 12 |

142 added. Of the accepted ceiling's 64 Soffit lights, the three on the east beams at x 196.2, z -91.74, 0 and
91.74 stand inside the east columns and come out; 61 stay (question 17), all over the park, so `ParkSoffit` on their
beams' sides as the hall's 28 are.

**Night:** the columns are lit from their feet to about 2,037; bollards mark the promenade; lanterns mark the
seats; the tall trees' crowns are lit from below. **Day:** the frozen golden-hour sun comes in low through the
west and south glass; the ParkSoffit lights glow softly on the ceiling's wood. The crate already emits `Soffit`,
`GardenUplight`, `GardenBollard`, `GardenLantern` and `GardenStep`; `LiftCar`, `ParkSoffit` and `GardenPond` are new
to it. `Kit.Light.LiftCar` is the house cabs' cool white (`Kit.Display.Led`), so the park lift reads as one of the
house's lifts.

## 9. Element keys, layers, keep-outs

**Element keys** (proposed; b6 maps them onto `ElementId`; `HALL.perKey` has each key's class counts):
`hall.columns.W` (244) and `.E` (147); `hall.beams.W` (3) and `.E` (1); `hall.floor.N/S/W/E` (23, 23, 77, 33) and
`hall.floor.NW/SW/NE/SE` (8 each); `hall.bridge.N/S` (33, 29); `hall.balcony.N/S` (12 each); `hall.tower` (170);
`hall.park.pond` (19); `hall.park.W/N/E/S` (200, 33, 74, 45 pieces, plus their placements) and
`hall.park.NW/SW/NE/SE` (1 each, plus 8 placements); `hall.lights.columns` (32), `.trees` (15), `.promenade` (68).
The four `fsub` rows join `junction.bay.N` and `.S`.

**Layers.** Proposed `DetailLayer` classes, appended after `FacadeCove` so no existing class's step changes:
`HallFloor`, `HallCourse`, `HallBed`, `HallWater`, `HallColumn`, `HallRing`, `HallDeck`, `HallBoard`, `HallRod`,
`HallGuard`, `HallRail`, `HallFrame`, `HallGlow`. Cushions use the existing `Seat`; cross beams, collars and
`fsub` the facade's `FacadeTimber` and `FacadeFrame`. Every piece is a box or an upright cylinder; no wedges.

**Keep-outs, reserved before anything is placed** (`HALL.keep`):

| Keep-out | Volume | Classes that read it |
|---|---|---|
| The plate | x -68 to 172, z -106 to 134, 2,000 to 2,092 | All |
| gust-room's steps | x -88 to -68, z -126 to 134; x -68 to 76.6, z -126 to -106; to 2,012 | All; columns 6 beyond |
| The 2.0 round the plate | from 2,001.1 up | All but the paving and the courses that land on gust-room's kerb |
| The accepted facade and ceiling | the facade's table, doorways in | All (the checks' fixed set) |
| A column's clearance from J's face (`COL_FACE_CLEAR` 17) | a column's centre stands 17 or more inside the face: its edge clears the accepted brackets' upper arms (8.8 in) | Columns |
| The four doorways' lanes | 14 wide, 12 high, 40 in | All but floor pieces |
| The promenade and its south-east turn | 12 wide, 10 high | All but floor pieces |
| The bridges, their heads and headroom | x 114.04 to 136.82, 2,030.8 to 2,042 | Columns (1 clear), park, planting |
| The tower and the 6 round its foot | x 91.7 to 124.7, z -135 to -108 | Columns, park, planting, lights |
| Door courts, the pond, the columns' and tower's stones | their footprints | Courses land on the stones and the pond's rim and stop short of the courts; fields and planting are cut round the stones |
| The height rule | section 10 | Park, seats, planting |

## 10. Checks run on the table

Run by the generator over every piece against every near piece of this table and of the facade's (doorways in,
the six cut rows out), through a grid index, boxes by separating axes and upright cylinders as cylinders. The
generator is a scratch script, not in the repo; the embedded table is its output and the thing to check against.

- **Solids of different finishes overlapping:** none outside the accepted list (2,007 near pairs tested).
- **The accepted list, each with its reason:** (1) a column runs to the roof slab through the ceiling over it:
  16 studs of each of 8 accepted beams, 37 accepted rafter crossings, 16 accepted glow strips and the 8 cross-beam
  crossings are hidden inside the bands. (2) The brass rings and oak collars are discs proud of the shaft, as
  `Structure.megaColumn`'s rings are; their middles are buried in the bands (32). (3) Same stone: each corner stone takes the border's end, the court's corner and the two kerb fills' ends that
  meet in it (32). (4) The stepping stones, the island and its column stand in the
  water; the pond's column stands in the island. (5) A hanger rod passes through the stair landings and gallery
  it carries (9). (6) Same finish: each door sill lies inside the accepted transom, each jamb block inside its
  sub-mullion. (7) Same oak: the four north-south cross beams end 2.0 inside the accepted trimmers (7 ends) and
  pass through the accepted beams (32) and rafters (5) they cross (`checks.sameOakContacts`).
- **Same-way coplanar faces of different finishes:** none. Faces against the slab, the floor or the roof slab are
  not seen and not counted.
- **The floor's joins (21.28):** no two floor pieces overlap except at a designed join (1,068 near pairs of paving,
  stone and field pieces tested, 0 other overlaps): the 13 paving slabs meet edge to edge and the door courts lie
  on the paving. The designed join is the corner stone: each of the 8 sits on the paving and takes, in the same
  stone, the ends that meet in it (8 border ends, 8 court corners, 16 kerb-fill ends); those ends touch each other
  and do not overlap. 83 course lengths, 166 ends, every one landing square
  (section 3's count); 22 crossing stones and 7 column stones take the crossings; 10 lengths that would have ended
  loose are not laid. Each border stops its own width short of the corner, where the door court's end crosses it. Each of the
  facade's 50 kerb lengths has its fill, 0.02 short of the kerb's face.
- **Pieces that meet, meet exactly:** every upright piece is written from edges rounded to 4 decimals (centre =
  their mean, to 5 decimals; size = their difference), so two pieces given one edge share it to the last digit:
  2,204 meeting faces in the table, none off by a rounding. This covers the column bands, rings and collars, the
  courses and crossing stones, the guards, rails and posts, and the floor pieces.
- **The plate, its 2.0 and gust-room's steps:** nothing in the plate or the steps; in the 2.0 only 4 paving slabs
  and the courses that land on gust-room's kerb, by the agreement in section 1.
- **The promenade and the doorways' lanes:** no piece, plant or column in either.
- **The tower's foot and under the bridges:** nothing of the park.
- **The height rule (answer 23):** no park piece or plant above 2,012 in front of the lower floor's tinted glass
  (the east court, and the north and south courts east of x 76 with a 45 degree splay west; tallest plant there
  2,010.5), none above 2,032 anywhere (tallest 2,030.0). Above the limit stand only what the user's answers put
  there: the 8 columns with their rings and collars and the 4 cross beams; the bridges, heads, balconies, lift
  and stair with their rods; the four `fsub`. The lift, the stair and the bridges stand inside the corridor's
  width; the two heads reach x 136.82, 4.8 past its east glass line (16 pieces).
- **The columns:** nearest J's face 10.1 (the east three: 1.3 clear of the accepted brackets, 5.3 of the kerb's
  shoes); nearest the promenade 4.8; nearest gust-room's riser 16.8. No seat, plant or stepping stone on a
  column's stone.
- **The bridges' clear width:** 12 between the rails' inner faces along both bridges; the head 22.8, the door
  14.5. Every Seat has a facing (42); every light sits on a piece; no plant stands on a column's stone.
- **Drops:** 2,288 edge points on the bridges, heads, sills, balconies, gallery, landings and treads; each meets
  another walk within one riser, a 3.5 guard, the lift's glass, J's glass, the jamb block, or gust-room's deck
  piece. The accepted transom is not counted as a floor. The pond rim (1.0), the maru (1.0) and the pyeongsang
  (1.2) are under two risers: climbs, by design.
- **Lights:** 3 accepted Soffit lights stand inside the east columns and come out (question 17); no new light
  stands in a column.
- **The balconies:** the lowest balcony piece is 11.6 over the nearest study tree's crown; the X brace passes 0.81
  under the balcony's frame at its west edge.
- **Planting:** no two plants on one spot; no trunk in a column, a seat or a fitting.
- **Not checked here:** the built rows (b6's ring planting as built, the slab's exact top), `towers.coplanar`
  itself, pathfinding, the look in Roblox; gust-room's steps are read as their agreed boxes. The artifact was
  viewed rendered in headless Chrome (the views of the columns, floor, doors and balconies, the plan in the light
  theme, and a 485 wide window with no sideways scroll); it is a three.js drawing, not Roblox's renderer.

## 11. The part count

| | Detailed | Lean |
|---|---|---|
| Columns: bands 360, rings 16, collars 8; cross beams 4 | 388 | 388 |
| The floor: paving 13, courses 83, crossing stones 22, border 4, kerb fill 50, corner stones 8, courts and aprons 8, column and tower stones 11 | 199 | 199 |
| Bridges, heads, balconies, lift and stair (256 rows: 252 pieces and the 4 `fsub`; less the 6 facade rows cut) | 250 | 250 |
| Park ground and water | 274 | 98 |
| Seats | 83 | 71 |
| Light fittings | 133 | 121 |
| Planting | 2,700 | 1,901 |
| Seats (invisible) | 42 | 42 |
| **Total** | **4,069** | **3,070** |

The place stands at 414,397 of 750,000; with this, 418,466. The lean alternative drops the bed edges (176), the
cushions' and lanterns' small pieces (24), the ferns, the bamboo's node rings, half the pine pads and garden_fit's
tree and rock extras (799). The columns' dress and the floor's joins are in both.

## 12. Questions: sixteen answered, one open

These are the artifact's "What the user is asked", from one list (`questions` in the generator).

1. **What "one tall interior hall" means.** Answered (21.20): the whole volume is the hall, the park its floor.
2. **The columns.** Answered (21.21, 21.25): eight thick ones, the west five and three on the east side.
3. **How a column meets the ceiling.** Answered (21.26): up to the roof slab, with the oak collar.
4. **The columns' dress.** Answered (21.27): MOONLIGHT's bands and brass rings.
5. **The balconies cut the accepted facade.** Answered (21.22): the 14.5 by 12.4 opening, as drawn. Its size is
   unchanged by 21.28's redraw.
6. **The sill at the balcony door.** Answered (21.20): the accepted transom kept, with a colliding sill in it.
7. **The bridges' width, height and structure.** Answered (21.19, 21.20): 12 clear between the rails at 2,032,
   hung on rods.
8. **Which end gets the lift and stair.** Answered (21.20): north.
9. **The stair's form.** Answered (21.20): round the lift.
10. **The glass lift.** Answered (21.20): a fixed cab at each stop, a teleport ride.
11. **The balconies and the weather.** Answered (21.20): no part of the hall is open to the sky; the balconies are
    open air but dry under the 2,092 slab.
12. **Over the balcony rail.** Answered (21.20): left as it is; the band's updraft edges are the catch.
13. **The park's height rule.** Answered (21.20): 2,012 before tinted glass, 2,032 elsewhere.
14. **Water.** Answered (21.20): the square pond.
15. **Light.** Answered (21.20): as drawn.
16. **Detailed or lean.** Answered (21.20): detailed.
17. **Three things the answers and corrections bring with them.** Open.
    - *The finishes.* Both new finishes are concrete tones, and the rings use the towers' existing brass. (a) As
      drawn; (b) a third new finish reading `Kit.Palette.Brass` for the rings; (c) one new concrete and a new
      brass, the bands all one tone. Recommended: (a). It needs the user's word, because it uses the two finishes
      differently from how the choice was described.
    - *The lights.* Three accepted Soffit lights sit inside the east columns and come out. It needs the user's
      word, because they are accepted pieces.
    - *The redraws.* The balcony is 15.7 wide by 12 deep (it was 20 by 10) and its head reaches 4.8 past the
      corridor's east glass line (it was 4); the floor gains a border, corner stones and crossing stones in the
      existing `TowerConcrete`. Recommended: as redrawn.

## 13. For b6, gust-sky, gust-room and sky-rain

- **b6 (seoul-facades).** A new package `src/game/hall/` (its `mod.rs` the contract; classes for columns and
  beams, floor and joins, bridges and balconies, tower, park ground, seats, planting placements, lights) reading a
  new `data/hall_pieces.json` exported from the artifact, as `game/junction/` reads `data/junction_pieces.json`.
  Files it touches: `src/game/mod.rs` (the package); `src/game/layers.rs` (the thirteen classes of section 9);
  `data/junction_pieces.json` and `src/game/junction/table.rs` or `bays.rs` (the six cut rows and four `fsub`);
  `src/game/junction/ceiling_lights.rs` or the table's lights (the three east Soffit lights, once question 17 is
  answered); `src/keep/` (gust-room's steps beside `plate.rs`); `src/lower/finish.rs` and Kit's
  `Kit.SeoulTowers.Finish` (the two new finishes, as section 2 writes them); the light kind name `LiftCar` beside
  `SOFFIT_KIND` (`seoul-core/src/consts/kit_refs.rs`). The package test redoes section 10's checks from the built
  rows. The doorways (facade section 9) build with it.
- **gust-sky.** The two portal updraft edges retire or split at gust-room's openings (the openings themselves are
  gust-room's). The park lift is a seventh, two-stop lift: stops, floors and door places are `HALL.tower.cabs`.
  NPC routes do not use the park (21.10).
- **gust-room.** Section 1's table. The bridges stand on its gate, plate x 187.1 to 199.1 clear (deck 186.7 to 199.5);
  the 21.28 redraw changes only the last 9.2 at J's glass. The tower stands at plate x 165.7 to 186.7. Its deck pieces and guards take the bridge's sections. Sixteen courses land on its kerb
  inside the 2.0 (seven on the east, seven on the south, two on the north-east).
- **sky-rain.** The open-to-sky list is empty. Balcony footprints (J frame, n north): x 121.10 to 136.82, n 162.5
  to 174.5 north and -174.5 to -162.5 south, floor 2,032.6, under the roof slab at 2,092.
