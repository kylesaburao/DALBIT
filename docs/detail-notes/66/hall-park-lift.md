# The park lift: geometry for its runtime (brief 66 answers 21.2, 21.29)

gust-hall's built geometry of the two-stop glass lift beside the corridor's north end, for gust-sky, who owns its
runtime (the car, two stops, doors and a call, through DalbitLifts). The source is the accepted table: `HALL.tower`,
`HALL.K` and the classes keyed `hall.tower` in `docs/detail-notes/66/hall-park.html` (main, v3.2), extracted into
`tools/rs/seoul-facades/data/hall_pieces.json`. Where this note and the table differ, the table governs.

## Frames

- **J frame** (the table's): x is the plate's east, z is the plate's south, y is studs above the street, origin on
  GUST's axis.
- **Plate** (`Kit.Building`): plate x = J x + 68; plate y = 134 - J z, turned by `Kit.Building` (yaw -30.928).
- **World height:** world y = J y less the street datum's 2,000 (`ContextPlan.GROUND_Z`), so the 151 cab floor at J
  2,032 is world 32, level with 151.

## The shaft

| | J frame | Plate |
|---|---|---|
| Footprint (outside the posts) | x 103.7 to 112.7, z -123 to -114 (9 square) | x 171.7 to 180.7, y 248 to 257 |
| Posts | `shaftpost`, 0.8 square (`K.SHAFT_POST`), at the four corners, 2,001.1 to 2,046 (`K.SHAFT_Y1`) | |
| Walls | `shaftglass` (TowerClearGlass) between the posts and the `shaftring` beams (TowerSteel) | |

The shaft stands north of the plate's north edge (plate y 240), west of the north bridge (plate x 186.7 to 199.5), on
the tower stone (`towerpad`, four slabs, the tower's 21-square footprint). The stair winds round it (23 treads, 7
landings); the shaft glass is the stair's inner guard.

## The two stops

| Stop | Cab floor | Door faces | Door centre (J x, z) | Door centre (plate x, y) | Landing |
|---|---|---|---|---|---|
| Park (the court) | 2,001.2 | north (J -z, plate +y) | (108.2, -122.7) | (176.2, 256.7) | the tower stone and the park floor at 2,001.1 |
| 151 (the corridor's north end) | 2,032.0 (`K.MAIN_FLOOR`) | east (J +x, plate +x) | (112.2, -118.5) | (180.2, 252.5) | the gallery, J x 112.7 to 118.7 (plate 180.7 to 186.7), deck top 2,032.0, which meets the north bridge at plate x 186.7 |

- **Car:** the ride is a teleport, as the house lifts are. A fixed cab at each stop: a steel floor plate and a door head
  (`cab`, TowerSteel, 4 parts), a lit ceiling panel (`cablight`, TowerHanji, 2), cab height `K.CAB_H` 9.5; the shaft
  glass is its walls.
- **Doors:** two leaves a door (`liftleaf`, TowerClearGlass, 4 in all), each 2.5 wide; the opening is `K.LIFT_DOOR_W` 5
  wide and `Plan.LIFT_DOOR_H` 8.5 high. The runtime slides the leaves.
- **Light:** `kit:LiftCar` (`Kit.Light.LiftCar`) at J (108.2, 2011.3, -118.5) and (108.2, 2042.1, -118.5), one a cab.

## Names

- **Kit and Plan:** `Plan.LIFT_DOOR_H`, `Plan.STAIR_RISER`, `Plan.STAIR_TREAD`, `Plan.BALUSTRADE_H`,
  `Kit.Light.LiftCar`; the finishes `TowerClearGlass`, `TowerSteel`, `TowerHanji` (`Kit.SeoulTowers.Finish`).
  `K.LIFT_DOOR_W`, `K.CAB_H` and `K.SHAFT_Y1` are the table's own constants with no Kit key yet.
- **Element:** every piece is in the `hall.tower` key's element.
- **Instance names** (gust-sky's runtime; the hall emits them from one constant table, shared names read from Kit):
  a Model `ParkLift` holding one Model per stop, `Stop151` and `StopPark`. In each stop Model: two door leaves named
  `Kit.Lifts.DoorName` ("LiftDoor"), any seam `Kit.Lifts.Seam.name` ("LiftSeam"), left and right taken from position; one
  Part `CabFloor`, whose top face is where a rider stands (the riding volume runs from it up the cab's 9.5); and three
  Attachments with +Z facing the user: `CallPoint` on the landing side beside the door at hand height on a post,
  `PanelPoint` inside the cab on the side wall by the door, `DisplayPoint` over the door facing the landing. The build
  sets no lift attributes; DalbitLifts sets them and builds its panels and displays from `Kit.Lifts.Park` (gust-sky's).
  The park stop's label is "PARK / 공원" (brief 66 21.33).
