# Brief 66: the junction storey's hall and park (gust-hall's design, for b6's build)

**Status: a design for the user to accept.** Nothing here is built. The artifact the user judges is
`docs/detail-notes/66/hall-park.html`; once accepted it is the spec and the build matches it piece for piece
(`docs/ops/rules.md` "Building in the place"). This note is what b6 builds from in `tools/rs/seoul-facades`.

**One set of numbers.** Every piece is a row of the table embedded in the artifact (`HALL.pieces`; the page's Export
section prints it as JSON with each piece's class, element key, finish, shape, centre, size and turn, the constants
`K` they were made from, every planting placement, Seat and light, the keep-outs and the check results). The drawing,
the counts here and the checks in section 10 all come from that table. Where this note and the table disagree, the
table governs. The accepted facade's table (`facade-detail.html`, `DATA.pieces`) is embedded beside it unchanged.

**The user's words this answers:** brief 66 answers 6, 7, 20, 21, 21.1 to 21.3, 21.5 to 21.7, 21.10, 21.12 and 23
(`docs/prompts/66-moonlight-move.md`).

## 0. The reading, and findings that change the brief's wording

1. **The reading designed to (open question 1).** The hall is J's whole inner volume between the building and J's
   glass, from the slab at 2,001 to the accepted ceiling at 2,092, made one designed interior; the park is that
   hall's floor, the court round the plate. The other reading is a separate tall hall room built on part of the
   court with the park on the rest. It would put new walls between MOONLIGHT's glass and J's glass (against answer
   23), take ground from the park, and leave the rest of the volume the warehouse answer 20 describes. The first
   reading is recommended: answers 21.6 and 21.12 (a grid of columns "across the court and park", beams on the
   column lines) already treat the whole court as one room.
2. **What makes it a hall.** Four things, none of them a wall: columns to the roof on J's own mullion lines; oak
   beams over every column line; a paved floor with a stone course under every beam, so the floor repeats the
   ceiling; and light from below on every column. The park lies in the fields those lines make.
3. **Nothing in the hall is open to the sky** (answer 21.5). Both balconies stand under the junction roof slab
   (underside 2,092, 30 past J's face). sky-rain has their footprints (section 12).
4. **The balconies change the accepted facade**: two tier 2 panes and one sub-mullion out at each end, the
   sub-mullion kept below and above (section 5). That needs the user's word: open question 5.
   **The accepted transom does not collide**, so each balcony door gets a colliding steel sill set inside it; without
   it a player would drop through the 2.0 between the bridge and the balcony.
   **The columns run through accepted oak**, which also needs the user's word (open question 2): each column goes
   to the roof slab through the accepted beam on its line (48), the accepted rafters it meets (68 crossings) and,
   in the north and south rows, the last 1.2 of an accepted bracket's upper arm (20), so 4 of each is hidden
   inside a column. The three north-south cross beams end on the trimmers' centre lines, 2.0 inside the accepted
   trimmers (6 ends, same oak, buried), and the six cross beams pass through the accepted beams (60 crossings)
   and rafters (6) they cross. No accepted piece moves or is re-cut. No new beam or column meets an accepted glow
   strip, cove or light: the cross beams fall between the strips, so none is buried and no shift is needed.
5. **The stair needs no change to `Plan.luau`.** It stands in the hall beside the lift, reached from the north
   bridge, and uses `Plan.STAIR_RISER` 1 and `Plan.STAIR_TREAD` 3 unchanged. The balustrade and lean-rail openings at
   the corridor's two ends are gust-room's (the director's call); the two portal updraft edges' retirement and the
   lift's runtime are gust-sky's.
6. **The corner where the promenade meets J's south-east chamfer.** The plate's south-east corner stands 23.9 from
   J's face, so a square 12 wide corner does not fit; the promenade turns along the chamfer there (section 6).
7. **The east court has no column.** A column is placed only 9.5 or more inside J's face, so it stands 3.5 clear
   of the facade's oak inner posts and off the accepted brackets' lower arms. The east court's two lattice lines
   fall in the promenade (x 177.32) and 7.9 from the glass (x 209.56), where a column would bury 2.9 of a
   bracket's 4.0 arm and stand 1.8 from an oak post. Open question 4 offers that row.
8. **The move plan estimated about 23,000 parts for the court** at the Sky Garden's density. This design is
   3,830: a hall floor with a garden in it. Open question 16 gives the lean alternative, 2,783.

## 1. Frame, levels and the seam with gust-room

**The J frame** is the facade's: x is the plate's east, z the plate's south, y studs above the street, origin on
GUST's axis. `Kit.Building = { plateX = 68, plateY = 134, ... }`, so x = plate x - 68 and z = 134 - plate y. The
plate is x -68 to 172, z -106 to 134. The corridor on 151 (the wind portal, `Plan.PORTAL_X1 = 200`, plate x 144 to
200) is x 76 to 132; its north end is z -106.

| Level | What |
|---|---|
| 2,001 | The slab's top (block 2) |
| 2,001.1 | The hall floor's top (0.1 of `TowerPave`) |
| 2,001.2 | Stone courses, door courts, the doorways' thresholds (the facade's `THRESH_Y1`) |
| 2,012 | The lower floor: the park's limit in front of tinted glass |
| 2,032 | The main floor, the bridges' and balconies' decks: the park's limit everywhere |
| 2,088 to 2,092 | Oak beams, accepted and new |
| 2,092 | The roof slab's underside; the columns' tops |

**The seam, agreed with gust-room's designer** (gust-room-design 81fb3dafd; both designs carry these numbers):

| | gust-room's | gust-hall's |
|---|---|---|
| The plate and its faces | Everything in the plate; the stone kerb's face is the plate's edge, 2,000 to 2,002.5 | Nothing in the plate |
| Stepped seating (21.8) | West face, x -88 to -68, and north face west of the corridor, x -68 to 76, z -126 to -106, with the north-west wrap; first risers at x -88 and z -126 | The hall floor butts the first risers at 2,001.1. Columns stay 6 clear of the risers (the nearest are 24.8 and 26.9 off) |
| Their walking aisles | 6 wide, on the floor courses' lines | Courses 3 wide run to the risers on z 122.32, 91.74, 61.16, 30.58, 0, -30.58, -61.16, -91.74 (west) and x -48.36, -16.12, 16.12, 48.36 (north) |
| The 2.0 round the plate | The first 2.0 of each bridge's deck (a steel frame at plate x 187.4 to 199.6, 2,030.8 to 2,031.8, with oak boards to 2,032.0) with the balustrade returns on centre lines plate x 187.7 and 199.3; the balustrade and lean-rail opening, 12 wide at plate x 187.5 to 199.5, both ends | The hall floor only, carried to the plate's edge on the south, the east and the north east of x 76. The bridges and the gallery start 2.0 off, butting gust-room's deck pieces end to end; board tops level at 2,032.0 |
| Ceiling | The upper band behind the trimmers | Every accepted piece stays; the new beams end on the trimmers' centre lines, 4 off the plate |
| Light | No light sources on the wall | Nothing aimed at the wall |
| Park entry (21.10) | No doorway from the park into MOONLIGHT | The park is reached by the lift, the stair and the four chamfer doorways |

## 2. Columns (48) and cross beams (6): answers 21.6, 21.7, 21.12

**The lattice** is J's own: the north and south faces' mullion lines (x = 16.1203 + 32.2407 k) and the east and
west faces' (z = 30.5809 k), each carried one line further (x to +/-209.56, z to +/-152.90). J's axes and the
building's turned frame agree, so the choice was pitch and offset. On this lattice every accepted beam already
runs over a column line; on the building's own grid or a uniform one, accepted beams would be moved or re-cut
(open question 2).

**A column stands at every lattice crossing** that is 9.5 or more inside J's face (3.5 clear of the oak inner
posts) and clear of: the plate and its
2.0; gust-room's steps and 6 beyond; the promenade; the bridges (1 clear); the tower and the 6 round its foot.

| Class | What | Size | Finish | Layer | Touch | Shadow | Count |
|---|---|---|---|---|---|---|---|
| `column` | A plain round column, one part, from the hall floor to the roof slab. It runs through the oak over it | diameter 4, 2,001.1 to 2,092 | `TowerConcrete` | `HallColumn` (new) | yes | yes | 48 |
| `xbeam` | An oak cross beam on each lattice line that carries columns and has no accepted beam, one part, the accepted beams' section. Ends on a trimmer's centre line or 5.2 clear of a face (`TRIM_END_CLEAR`) | 3 wide, 2,088 to 2,092 | `TowerOak` | `FacadeTimber` | no | yes | 6 |

Columns by line: x -177.32: 9 (z -122.32 to 122.32); -145.08: 11; -112.84: 11; -80.60 to 112.84 (seven lines): 2
each, in the north and south rows at z +/-152.90; 145.08: 3 (the third at z -122.32, north of the east wing). West
court 31, north 9, south 8, east none.

Cross beams: north-south at x -177.32, -145.08 and -112.84 (z -110 to 138); east-west at z -152.90 and 152.90
(x +/-178.05) and z -122.32 (x +/-208.6). Hidden light between them is the accepted glow strips and Soffit lights
plus 56 more `kit:Soffit` under the new beams (section 8).

**Answer 23.** Every column stands between MOONLIGHT's glass and J's; that is what 21.6 asks. Each is on a mullion
line, so seen square from MOONLIGHT it stands in front of a 2.4 mullion and its 1.6 oak inner post; at 4 across it
is 1.7 times the mullion. 8 of the 48 stand in front of the lower floor's tinted glass, in the north and south
rows. For those 8, answer 23 (nothing opaque between MOONLIGHT and the outside) and answer 21.6 (a grid across the
court) pull against each other; keeping them is a judgement call, made because each stands on a mullion line and
a grid with a hole reads as a mistake. Open question 4 keeps the option to leave them out. Open questions 3 and 4.

**The north and south rows** (20 columns on z +/-152.90) stand 9.6 inside J's face, 3.5 from the oak inner posts,
and take the last 1.2 of the 4.0 upper arm of the accepted bracket on their mullion line (an accepted overlap,
section 10; one arm each, 20 pairs in the table). No column touches a bracket's lower arm, a post, a shoe or a
cap.

## 3. The floor (120)

| Class | What | Size | Finish | Layer | Touch | Count |
|---|---|---|---|---|---|---|
| `floor` | One paved floor over the whole slab: 9 slabs that meet edge to edge, from 4.8 inside J's face (the facade's shoes) to gust-room's first risers on the west and north-west and to the plate's edge elsewhere, and a 15 square in each corner under its door court | 2,001 to 2,001.1 | `TowerPave` | `HallFloor` (new) | yes | 13 |
| `course` | A stone course under every ceiling beam, accepted or new. East-west courses run through; north-south courses stop at them. Cut at the pond, the door courts, the tower, the steps and the park's fields | 3 wide, 2,001.1 to 2,001.2 | `TowerConcrete` | `HallCourse` (new) | yes | 95 |
| `court` | A stone door court at each chamfer, square to it, the chamfer's whole width (52.84), from 4.8 to 21 inside the face. It covers the floor's square edges in the corner; the promenade crosses it | 2,001 to 2,001.2 | `TowerConcrete` | `HallCourse` | yes | 4 |
| `apron` | The 0.2 between each doorway's threshold and its court, 14 wide | 2,001 to 2,001.2 | `TowerConcrete` | `HallCourse` | yes | 4 |
| `cornerbed` | A hedge bed on each court against the kerb, on the long side of the doorway's lane | 3.6 deep, 2,001.2 to 2,001.6 | `TowerLeaf` | `HallBed` (new) | yes | 4 |

**At J's kerb** the floor's edge meets the shoes' court faces (4.8 in); between shoes a 0.2 slot 0.1 deep runs
along the kerb's foot, a shadow joint. The floor does not touch a kerb, drum, corner post or pane.

**The four doorways** (answer 7) are the facade's section 9, built with the park. Each threshold (2,001.2) meets
its apron and court level; the hall floor beyond is 0.1 lower, under one riser. Each doorway's lane, 14 wide, 12
high, 40 into the hall, holds only floor, course and court pieces.

## 4. The corridor's bridges (answer 21.1)

Both bridges: x 119.5 to 131.5 (plate x 187.5 to 199.5, the corridor's east walk and gust-room's opening), deck top
2,032.0, 30.9 above the park. North: z -108 to -160.5 (52.5). South: z 136 to 160.5 (24.5). Each ends against
the hall face of the accepted transom, and its last 10 is a head widened east to x 136 to meet the opening. The
bridge is not shifted east instead: gust-room's opening at the corridor's east walk fixes it at plate x 187.5 to
199.5, and the one bay there whose opening clears the frame and the X brace starts 2.2 east of the bridge's west
edge, so the head runs 4 past the corridor's east glass line.

| Class | What | Size | Finish | Layer | Touch | Count |
|---|---|---|---|---|---|---|
| `deck` | Steel frame under the boards: bridges, heads, balconies, the tower's gallery | 2,030.8 to 2,031.6 (balconies 2,031.2 to 2,031.6) | `TowerSteel` | `HallDeck` (new) | yes | 9 |
| `board` | Oak boards on a frame | 0.4, top 2,032.0 | `TowerOak` | `HallBoard` (new) | yes | 9 |
| `rod` | A hanger from a deck's edge (beside it, not through it) to a rafter (2,090.4), a trimmer (2,087), a cross beam (2,088) or the roof slab (2,092); four more through the stair's corners | 0.4 square | `TowerSteel` | `HallRod` (new) | yes | 28 |
| `guard` | A clear pane 0.1 inside a deck's or tread's edge | 0.2 thick, 3.2 high | `TowerClearGlass` | `HallGuard` (new) | yes | 66 |
| `rail` | A steel rail on each pane; its top is `Plan.BALUSTRADE_H` 3.5 over the walk | 0.4 by 0.3 | `TowerSteel` | `HallRail` (new) | yes | 66 |
| `sill` | A colliding steel sill at each balcony door, set 0.02 inside the accepted transom's section, the bridge head's width (x 119.5 to 136); a guard closes each of its ends to J's glass | 16.5 by 1.16 by 1.96, top 2,032.58 | `TowerSteel` | `HallFrame` (new) | yes | 2 |

**Hung, not posted.** Rods at the north bridge on z -114.5, -122.5, -130.5, -138.5, -146.5 and -158.5; at the
south on z 138, 146.5 and 158.5. Nothing of a bridge stands in the park, so nothing of it stands in front of the
lower floor's tinted glass, and the promenade passes under at full height. Of the 16 bridge rods, 14 stand at
x 119.3 and 131.7 (beside plate x 187.5 and 199.5), inside the corridor's width (x 76 to 132), where MOONLIGHT's
main floor has no glass behind them, so they block no view out (answer 23); the two at the heads' east corners
stand at x 136.2, 4.2 past the east glass line, 0.4 across. Open question 7.

**F8.** Seen from inside MOONLIGHT through its own Glass-material glass, the clear guard panes and the lift's panes
may not draw. The rails, rods and the lift's steel frame carry them.

## 5. The balconies and the facade change

Each balcony stands outside J's glass on the bridge's line, under the mid ring: a neck through the opening (x
121.70 to 136.22, 0 to 3.6 out) and a platform (x 118.96 to 138.96, 3.6 to 13.6 out), deck top 2,032.0, hung on
four rods from the roof slab, guarded on every open edge. A player who goes over the rail lands on the ring 31
below (open question 12).

**The opening** is 14.52 wide by 12.4 high: tier 2 (2,032.6 to 2,045) of the second and third panes of the bay
between the mullions at x 112.84 and 145.08, north and south. Its jambs are the accepted sub-mullions at x 121.30
and 136.62; its head is the accepted ring transom; its sill is the accepted transom, 0.6 above the deck, with this
design's colliding `sill` inside it because the accepted transom does not collide (open question 6). The X brace runs under the balcony's frame, 0.53 clear at the west jamb; the study's mullions, mid
ring, braces and their lines are untouched.

**Rows of the accepted facade that change** (the artifact's "facade change" table lists them by row):

| End | Removed | Added (`fsub`, `TowerSteel`, `FacadeFrame`, key `junction.bay.N` or `.S`) |
|---|---|---|
| N | 2 `pane` (x 125.13 and 132.79, 2,038.8), 1 `sub` (x 128.96) | the same sub-mullion 2,002.5 to 2,032.6 and 2,045 to 2,090 |
| S | the same three | the same two |

Net -2 parts. No other facade row moves or changes size.

## 6. The promenade, the lift and the stair

**The promenade** is a 12 wide ring kept clear of everything but floor, courses and courts (`Clearance standard`,
primary routes 12): west x -100 to -88 against gust-room's first riser; north z -141 to -129 (3 of floor between
it and the riser); east x 174 to 186; south z 136 to 148. At the south-east it turns along the chamfer: a 12 by
28 lane square to the chamfer from the plate's corner. The bridges cross over it at 2,030.8.

**The tower** (answers 21.2, 21.3, 6) stands at the north end only (open question 8), west of the bridge and
inside the corridor's own width: x 98.5 to 119.5, z -129 to -108, 2.0 off the plate.

| Class | What | Finish | Layer | Count |
|---|---|---|---|---|
| `shaftpost` | Four posts 0.8 square at the lift shaft's corners (x 104.5 to 113.5, z -123 to -114), 2,001.1 to 2,046 | `TowerSteel` | `HallFrame` (new) | 4 |
| `shaftring` | Ring beams between the posts: over each cab, under the upper cab's floor, at the head | `TowerSteel` | `HallFrame` | 16 |
| `shaftglass` | Clear panes between posts and rings; the stair's inner guard | `TowerClearGlass` | `HallGuard` | 20 |
| `cab`, `cablight`, `liftleaf` | A cab at each stop: a steel floor plate and door head, a lit ceiling panel, two clear leaves 2.5 by `Plan.LIFT_DOOR_H` 8.5 | `TowerSteel`, `TowerHanji`, `TowerClearGlass` | `HallFrame`, `HallGlow` (new), `HallGuard` | 4, 2, 4 |
| `tread` | Oak, 6 wide, 1 thick, 3 deep plus 0.4 under the oak above; three a side | `TowerOak` | `HallBoard` | 23 |
| `landing` | Oak, 6 by 6, 1 thick, at a corner every 4 of height: NW 2,028, SW 2,024, SE 2,020, NE 2,016, NW 2,012, SW 2,008, SE 2,004 | `TowerOak` | `HallBoard` | 7 |
| `footstone` | A stone at the foot (x 113.5 to 119.5, z -124 to -120), level with the courses | `TowerConcrete` | `HallCourse` | 1 |

**The stair** winds down round the lift from a level gallery at 2,032 on the tower's east side (x 113.5 to 119.5,
z -129 to -108), which joins the bridge's west edge. 31 risers: 30 of `Plan.STAIR_RISER` 1 and the last 0.8 onto
the foot stone; treads `Plan.STAIR_TREAD` 3. Outer edges carry guards; the lift's glass is the inner guard. Four
rods through the outer corners hang the landings from the rafters and trimmer.

**The lift** is a two-stop teleport ride, as the house lifts are (README section 22): the park cab's floor is
2,001.2 with its door on the north face (at x 109, z -122.7), under the stair's run at 2,013 to 2,015; the 151
cab's floor is 2,032.0 with its door on the east face (x 113, z -118.5) onto the gallery. Doors are 5 wide. The
runtime is gust-sky's. Open questions 9 and 10. The `liftleaf` rows are the doors closed; sliding them is the lift runtime's.

**For gust-room:** the tower and the gallery touch nothing of the plate. The gallery's south guard runs along
z -108 from x 113.5 to 119.5 and meets gust-room's west return where it ends (plate x 187.7, y 242). The bridge's
west edge is open to the gallery from z -108 to -129; its west guard starts at z -129.

## 7. The park

A Korean garden on the hall's floor, in the fields the courses make. Its ground:

| Class | What | Size | Finish | Layer | Touch | Count |
|---|---|---|---|---|---|---|
| `lawn` | Grass in a field between courses, walked on | 2,001.1 to 2,001.4 | `TowerLawn` | `HallBed` | yes | 18 |
| `moss` | Moss ground in a field; the planting stands in it | 2,001.1 to 2,001.5 | `TowerLeaf` | `HallBed` | yes | 33 |
| `bededge` | Four stone strips round each planted bed | 0.4 wide, 0.1 proud | `TowerConcrete` | `HallCourse` | yes | 132 |
| `pondfloor`, `water` | The pond's dark floor and one sheet of water 0.6 deep; players wade | 2,001.1 to 2,001.2; to 2,001.8 | `TowerGiwa`, `TowerWater` | `HallBed`, `HallWater` (new) | yes, no | 1, 1 |
| `pondrim` | A stone rim round the pond, a seat | 1.5 wide, to 2,002.1 | `TowerConcrete` | `HallCourse` | yes | 4 |
| `island` | A round stone island at the pond's middle, round the column there | diameter 14, to 2,002 | `TowerConcrete` | `HallCourse` | yes | 1 |
| `stone` | Stepping stones on the two lattice lines that cross the pond, rim to island; two step stones at the maru | 3 square, 1.5 apart | `TowerConcrete` | `HallCourse` | yes | 18 |

**The pond** is the square pond with a round island (x -175.82 to -114.34, z -29.08 to 29.08), two bays by two in
the west court, with the lattice's column at its middle on the island and stepping stones on the lattice lines.

**The west court** (x -212.7 to -100) holds the garden: pines and maples along the west glass, bamboo at the north
and south ends, the pond, a maru deck on its north edge, two lawns with pyeongsang south of it, a zelkova grove,
stone benches on the lawns beside the promenade. **The north strip** (z -151.4 to -141.5) alternates bamboo or
azalea beds with bench lawns between the north row's columns. **The east court** (x 187.5 to 208.1) alternates low
maple beds with bench lawns, all under 2,012. **The south strip** is a hedge bed against the kerb.

**Planting** is placement rows (`HALL.plants`: kind, key, place, height, spread), each built as an existing kind
in seoul-facades. The kinds are read for their parts and sizes only; no row depends on SKY GATE's park.

| Kind | Built as | Height | Placements | Parts | Lean |
|---|---|---|---|---|---|
| `pine` | A pine trunk of 3 lengths and 4 pads of 4 (lean: 2 pads) | 22 to 28 | 20 | 380 | 220 |
| `zelkova` | `planting::tree` (8) with garden_fit's limbs, lobes, soil ring and understorey | 24 to 29 | 4 | 64 | 32 |
| `maple` | A maple clump of 4 on a trunk, with soil ring and shrub | 12 to 16 | 18 | 144 | 90 |
| `lowmaple` | As the maple, under the lower floor's level | 7 to 9.5 | 18 | 144 | 90 |
| `bamboo` | 3 culms, each with a crown of 3 and 2 node rings | 18 to 26 | 67 | 1,206 | 804 |
| `azalea` | An azalea of 3 discs | 1.6 to 2.4 | 138 | 414 | 414 |
| `hedge` | A shrub of 3 discs | 1.8 to 2.2 | 114 | 342 | 342 |
| `rock` | A rock of 2 with garden_fit's 2 extra pieces and moss pad | 1.5 to 3.5 | 16 | 80 | 32 |
| `fern` | An understorey shrub of 3 discs | 1 to 1.6 | 47 | 141 | 0 |
| | | | 442 | 2,915 | 2,024 |

**Seats float in the room, off the walls** (83 parts, 42 Seats): four pyeongsang on the two lawns south of the
pond (each 6 parts: a top 10 by 7 at 1.2, a frame and four legs, with two cushions and a floor lantern), a maru
deck 24 by 16 at 1.0 with four cushions and two lanterns, and 15 stone benches of 3 (a seat 8 long on two blocks)
standing free on lawns. Players may climb all of it; nothing is an anti-climb piece.

## 8. Light

No new light kind and no new finish. Every kind is an existing `Kit.Light` entry; rows carry no values of their
own, as the crate's `Garden*` rows do.

| Kind | Where | Count |
|---|---|---|
| `kit:GardenUplight` (SpotLight up, 1, range 36, 40 degrees) | A steel block (`uplight`, 1 square by 0.5) at each column's foot, 2.8 off its centre on a course, a court, the island or the floor; 15 more under tall trees | 63 |
| `kit:GardenBollard` (PointLight 0.6, range 10) | A steel bollard 0.5 square by 2.4 with a lit head (`bollard`, `bollardhead`) on the promenade's outer edge every half bay, where the edge is floor, course or court | 34 |
| `kit:Soffit` (SurfaceLight down, 0.6, range 52) | Under the new cross beams, midway between lattice lines, so none meets a column | 56 |
| `kit:GardenLantern` (PointLight 0.8, range 14) | In each floor lantern (6) and under each bridge (2) | 8 |
| `kit:GardenStep` (SurfaceLight 0.5, range 6) | Under the stair's landings (7) and at the pond's rim (4) | 11 |
| `kit:LiftCar` (SurfaceLight 1.5, range 24) | In each lift cab's ceiling panel | 2 |

**Night:** the columns are lit from their feet to about 2,037, so the hall reads as lit columns under a dim warm
ceiling; bollards mark the promenade; lanterns mark the seats; the tall trees' crowns are lit from below. **Day:**
the frozen golden-hour sun comes in low through the west and south glass across the west court; the Soffit lights
warm the ceiling. The crate already emits `Soffit` (the junction's ceiling), `GardenUplight` and `GardenBollard` (`game/park/lights.rs`) and
`GardenLantern` and `GardenStep` (`game/garden_fit.rs`); only `LiftCar` is new to it. `Kit.Light.LiftCar` is the house
cabs' cool white (`Kit.Display.Led`), so the park lift reads as one of the house's lifts; every other light here is
the house's warm colour.

## 9. Element keys, layers, keep-outs

**Element keys** (proposed; b6 maps them onto `ElementId`): `hall.columns.W/N/S` (31, 9, 8);
`hall.beams.W/N/S` (3, 2, 1); `hall.floor.N/S/W/E` (31, 22, 37, 14) and `hall.floor.NW/SW/NE/SE` (3 each);
`hall.bridge.N/S` (27, 23); `hall.balcony.N/S` (22 each); `hall.tower` (167); `hall.park.pond` (23);
`hall.park.W/N/E/S` (172, 33, 36, 45 pieces, plus their placements) and `hall.park.NW/SW/NE/SE` (1 each, plus
9 placements); `hall.lights.columns` (48), `.trees` (15), `.promenade` (68). The four `fsub` rows join
`junction.bay.N` and `.S`. `HALL.perKey` has each key's class counts.

**Layers.** Proposed `DetailLayer` classes, appended after `FacadeCove` so no existing class's step changes:
`HallFloor`, `HallCourse`, `HallBed`, `HallWater`, `HallColumn`, `HallDeck`, `HallBoard`, `HallRod`, `HallGuard`,
`HallRail`, `HallFrame`, `HallGlow`. Cushions use the existing `Seat`; cross beams and `fsub` the facade's
`FacadeTimber` and `FacadeFrame`. Every piece is a box or an upright cylinder; no wedges.

**Keep-outs, reserved before anything is placed** (`HALL.keep`):

| Keep-out | Volume | Classes that read it |
|---|---|---|
| The plate | x -68 to 172, z -106 to 134, 2,000 to 2,092 | All |
| gust-room's steps | x -88 to -68, z -126 to 134; x -68 to 76, z -126 to -106; to 2,012 | All; columns 6 beyond |
| The 2.0 round the plate | from 2,001.1 up | All but `floor` |
| The accepted facade and ceiling | the facade's table, doorways in | All (the checks' fixed set) |
| The four doorways' lanes | 14 wide, 12 high, 40 in | All but floor, course, court |
| The promenade and its south-east turn | 12 wide, 10 high | All but floor, course, court; columns |
| The bridges and their headroom | x 119.5 to 136, 2,030.8 to 2,042 | Columns (1 clear), park, planting |
| The tower and the 6 round its foot | x 92.5 to 125.5, z -135 to -108 | Columns, park, planting, lights |
| Door courts, the pond, the fields | their footprints | Courses are cut against them |
| The height rule | section 10 | Park, seats, planting |

## 10. Checks run on the table

Run by the generator over every piece against every near piece of this table and of the facade's (doorways in,
the six cut rows out), through a grid index, boxes by separating axes and upright cylinders as cylinders. The
generator is a scratch script, not in the repo; the embedded table is its output and the thing to check against.

- **Solids of different finishes overlapping:** none outside the accepted list (1,516 near pairs tested).
- **The accepted list, each with its reason:** (1) a column runs to the roof slab through the oak over it: beams
  48, cross beams 48, rafters 68; the north and south rows take the last 1.2 of bracket upper arms (20 pairs). The
  oak inside the column is buried.
  (2) A door court lies over the hall floor's square edges in its corner (12). (3) The stepping stones, the island
  and its column stand in the water (18); the pond's column runs through the pond floor under the island. (4) A
  hanger rod passes through the stair landings and gallery it carries (9). (5) Same finish: each door sill lies
  inside the accepted transom and the sub-mullions that run through it. (6) Same oak: the three north-south cross beams end 2.0
  inside the accepted trimmers (6 ends), and the cross beams pass through the accepted beams (60) and rafters (6)
  they cross (`checks.sameOakContacts`). Items (1) and (6) hide part of accepted ceiling pieces and need the
  user's word (open question 2). No new piece overlaps an accepted glow strip, cove or light; the list carries
  no entry for them.
- **Same-way coplanar faces of different finishes:** none. Faces against the slab, the floor or the roof slab are
  not seen and not counted.
- **The plate, its 2.0 and gust-room's steps:** nothing in the plate or the steps; in the 2.0 only 4 floor slabs,
  by the agreement in section 1.
- **The promenade and the doorways' lanes:** no piece, plant or column in either.
- **The tower's foot and under the bridges:** nothing of the park.
- **The height rule (answer 23):** no park piece or plant above 2,012 in front of the lower floor's tinted glass
  (the east court, and the north and south courts east of x 76 with a 45 degree splay west; tallest plant there
  2,010.4), none above 2,032 anywhere (tallest 2,030.0). Above the limit stand only what the user's answers put
  there: 48 columns and 6 beams (21.6, 21.12); the bridges, balconies, lift and stair (21.1 to 21.3) with their
  rods; the four `fsub`. The lift and stair stand wholly inside the corridor's width, where the main floor has no
  glass. The two bridge heads and their sills reach x 136, 4 past the corridor's east glass line (18 pieces): open
  question 5.
- **Drops:** 2,340 edge points on the bridges, sills, balconies, gallery, landings and treads (the accepted
  transom is not counted as a floor: it does not collide); each meets another walk
  within one riser, a 3.5 guard, the lift's glass, J's glass, or gust-room's deck piece at the corridor's end. The
  pond rim (1.0), the maru (1.0) and the pyeongsang (1.2) are under two risers: climbs, by design.
- **Lights:** no accepted or new Soffit light stands in a column.
- **The balconies:** the lowest balcony piece is 9.4 over the nearest study tree's crown.
- **Planting:** no two plants on one spot; no trunk in a column, a seat or a fitting.
- **Counts:** the tables above are the table's own class counts.
- **Not checked here:** the built rows (b6's ring planting as built, the slab's exact top), `towers.coplanar`
  itself, pathfinding, the look in Roblox; gust-room's steps are read as their agreed boxes. The artifact was
  viewed rendered in headless Chrome (every view, night, light and dark themes, and a 500 wide window with no
  sideways scroll); it is a three.js drawing, not Roblox's renderer.

## 11. The part count

| | Detailed | Lean |
|---|---|---|
| Columns and cross beams | 54 | 54 |
| The floor | 116 | 116 |
| Bridges, balconies, lift and stair (265 rows: 261 pieces and the 4 `fsub`; less the 6 facade rows cut) | 259 | 259 |
| Park ground and water | 212 | 80 |
| Seats | 83 | 71 |
| Light fittings | 149 | 137 |
| Planting | 2,915 | 2,024 |
| Seats (invisible) | 42 | 42 |
| **Total** | **3,830** | **2,783** |

The place stands at 414,397 of 750,000; with this, 418,227. The lean alternative drops the bed edges (132), the
cushions' and lanterns' small pieces (24), the ferns, the bamboo's node rings, half the pine pads and garden_fit's
tree and rock extras (891). No part is drawn that changes nothing a player sees: a column, beam, floor slab and
course are one part each along their length.

## 12. Open questions for the user

These sixteen are the artifact's "What the user is asked", from one list (`questions` in the generator).

1. **What "one tall interior hall" means.** (a) The whole volume is the hall and the park is its floor, as drawn;
   (b) a separate hall room on part of the court. Recommended: (a).
2. **The column grid.** (a) J's mullion lattice, 32.24 by 30.58: 48 columns, every accepted ceiling piece stays, 6
   cross beams added, and each column runs through the accepted oak over it (48 beams, 68 rafter crossings, the
   last 1.2 of 20 bracket arms hidden inside columns), and the three north-south cross beams end 2.0 inside the
   accepted trimmers (6 ends, same oak); no glow strip, cove or light is met. This needs the user's word; (b) the building's own grid: three columns, accepted beams re-cut; (c) a uniform 30 by 30:
   accepted beams re-cut. Recommended: (a).
3. **Column diameter.** (a) 4; (b) 6; (c) 8. Recommended: (a).
4. **Columns, the view out and the east court.** (a) As drawn: 48, none in the east court, none nearer J's face
   than 9.5; for the 8 in front of tinted glass answers 23 and 21.6 conflict and keeping them is a judgement
   call; (b) add the rows 7.9 inside the east and west glass (14 columns, 2 beams), each burying 2.9 of a
   bracket's 4.0 arm and standing 1.8 from an oak post; (c) as (a) and also leave out the 8 in front of tinted
   glass. Recommended: (a).
5. **The balconies cut the accepted facade.** (a) A 14.5 by 12.4 opening, two panes and one sub-mullion out per
   end; the bridge is not shifted, because gust-room's opening at the corridor's east walk fixes it at plate x
   187.5 to 199.5 and the only frame-clear bay starts 2.2 east of it, so its head widens 4.5 east, 4 past the
   corridor's east glass line; a colliding sill in the accepted transom; (b) one pane, 6.9 wide, no frame cut; (c) no cut. Recommended: (a).
6. **The sill at the balcony door.** (a) Keep the accepted transom, with the colliding sill in it, a 0.6 step;
   (b) cut it for a flush floor.
   Recommended: (a).
7. **The bridges' width, height and structure.** 12 wide at 2,032. (a) Hung on 0.4 rods; (b) on posts.
   Recommended: (a).
8. **Which end gets the lift and stair.** (a) North; (b) south; (c) both. Recommended: (a).
9. **The stair's form.** (a) Round the lift; (b) three straight flights. Recommended: (a).
10. **The glass lift.** (a) A fixed cab at each stop, a teleport ride; (b) a car seen to travel. Recommended: (a).
11. **The balconies and the weather.** The answer to 21.5: no part of the hall is open to the sky; the balconies
    are open air but dry under the 2,092 slab. (a) Dry, under the roof slab; (b) let them feel the weather. Recommended: (a).
12. **Over the balcony rail.** (a) Leave it: a player lands on the ring, or on the band, where answer 7's updraft
    edges are the catch; (b) an updraft edge on each balcony as well. Recommended: (a).
13. **The park's height rule.** (a) As drawn (2,012 before tinted glass, 2,032 elsewhere); (b) 2,012 everywhere.
    Recommended: (a).
14. **Water.** (a) The square pond; (b) a lawn in its place. Recommended: (a).
15. **Light.** (a) 174 lights as drawn; (b) about 39 fewer uplights. Recommended: (a).
16. **Detailed or lean.** 3,830 or 2,783. Recommended: detailed.

## 13. For b6, gust-sky, gust-room and sky-rain

- **b6 (seoul-facades).** A new package `src/game/hall/` (its `mod.rs` the contract; classes for columns and
  beams, floor, bridges and balconies, tower, park ground, seats, planting placements, lights) reading a new
  `data/hall_pieces.json` exported from the artifact, as `game/junction/` reads `data/junction_pieces.json`. Files
  it touches: `src/game/mod.rs` (the package), `src/game/layers.rs` (the twelve classes of section 9),
  `data/junction_pieces.json` and `src/game/junction/table.rs` or `bays.rs` (the six cut rows and four `fsub`, once
  the user accepts question 5), `src/keep/` (gust-room's steps beside `plate.rs`), the light kind name `LiftCar` beside
  `SOFFIT_KIND` (`seoul-core/src/consts/kit_refs.rs`); the other five kinds are already emitted by the crate.
  The package test redoes section 10's checks from the built rows. The doorways (facade section 9) build with it.
- **gust-sky.** The two portal updraft edges retire or split at gust-room's openings (the openings themselves are
  gust-room's: plate x 187.5 to 199.5 at both ends). The park lift is a seventh,
  two-stop lift: stops, floors and door places are `HALL.tower.cabs`. NPC routes do not use the park (21.10).
- **gust-room.** Section 1's table. Messages sent: the seam numbers above (bridge x 119.5 to 131.5 from 2.0 off the
  plate, deck 2,030.8 to 2,032.0, guards' centre lines at plate x 187.7 and 199.3, the gallery's guard along
  plate y 242, the floor at 2,001.1 to the risers and the plate's edge, the course lines, the nearest columns).
- **sky-rain.** The open-to-sky list is empty. Balcony footprints sent (J frame, n north): neck x 121.70 to
  136.22, platform x 118.96 to 138.96, n 162.5 to 176.1 north and -176.1 to -162.5 south, deck top 2,032, under
  the roof slab at 2,092.
