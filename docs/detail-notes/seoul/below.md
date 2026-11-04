# s5 fit-out contract (brief 42, the technical levels below the stadium)

The fit-out contract of the technical levels (s5, brief 42): record shapes, the kit API and the conventions every
seoul_below module follows. The code is the source: each module's docstring states its own part of this, and this file
gathers the shapes and rules the modules share. Record shapes are given as the Python layout makes them; the generated
`studio/context/SeoulPlanBelow*.luau` holds the same records in uniform Luau records (the same keys in every record of
a list), so a field this file calls optional may appear there with an empty or zero value.

## The area
Two technical levels under the Seoul 2100 stadium (한마당 CONVERGENCE), built from Parts and built-in materials only:
L1 (finished floor ctx.z(-6.0) = -20 studs above the street) and L2 (ctx.z(-12.0) = -40). Brief:
docs/prompts/42-seoul-2100.md answers 5, 8, 11, 23, 39, 43 to 48, 59 to 61, 78 and 100. Every space is a fully
fitted back-of-house in the house's language (studio/Workspace.README.lua sections 6, 7, 9; the lower floor's HWA
vocabulary: board-formed bands, Charcoal ceilings, BlackStone tiles and skirting, brass lines, hidden light, ceiling
services on a grid: sprinklers, detectors, speaker grilles, diffusers).

## Files (all Python; studio/context/ is Rojo-mapped but .py files are ignored by Rojo)
The layout (step A: where everything stands, the checks, the exports):
- `seoul_below.py`: the section entry s1's seoul_plan.py loads: `section(ctx)`, `checks(ctx, tables)`,
  `plate_openings(ctx)`, `stadium_heads(ctx)`, `layout(ctx)`; `layout_table(ctx)` turns the layout into the Below
  table's records.
- `seoul_below_base.py`: house values (read from Plan.luau, Kit.luau and district_plan.py text), the design choices,
  s5's named constants, plane geometry, the adapter to the other sections (`_others(ctx)`), the Layout object, the level
  table, and the shared room, corridor, door and arc builders.
- `seoul_below_routes.py`: the circulation steps: the pit, its spiral and the stage lift, the hub, galleries A to D,
  risers and branches, the rooms along the galleries, the L1 to L2 switchbacks, the concourse stairs and their arcs.
- `seoul_below_slots.py`: the raft slots, each with its lobby stair and service lift.
- `seoul_below_service.py`: show control, the north-east service stair, the dock hall, its ramp and the goods lift.
- `seoul_below_clear.py`: what a placement keeps clear of (pure geometry; it places nothing).
- `seoul_below_layout.py`: the goods lift's stops, level 2, structure and drainage, `layout(ctx)` (every step in
  order), the Exporter and the record functions.
- `seoul_below_checks.py`: the layout's checks and the walk check.

The fit-out (rows on the layout's records):
- `seoul_below_fitout.py`: the fit-out run: one row writer, every module's `build(ctx, layout, w, kit)` in MODULES
  order (corridor, stair, pit, lifts, crew, stores, dock, plant, structure), each module's Parts span, `claims(layout)`
  (which module builds each Room), `lift_fields(layout)`. Its docstring holds the junction rules (below).
- `seoul_below_kit.py`: shared helpers (frames, shells, walls with openings, doors, signs, ceiling services, light
  strips, interior zones, house constants, finish roles). Every other module uses it; none re-implements a helper it
  has.
- Fit-out modules, one per area, each `build(ctx, layout, w, kit) -> None` (emits rows into the writer `w`):
  `seoul_below_corridor.py` (every Corridor record, riser vestibules and wells), `seoul_below_stair.py` (every Stair
  record: the stage pit's square spiral, switchbacks, straight stairs), `seoul_below_pit.py` (the Pit and the Hub),
  `seoul_below_lifts.py` (the five lifts), `seoul_below_crew.py` (show control, green rooms, staff rooms),
  `seoul_below_stores.py` (stores, workshop), `seoul_below_dock.py` (the dock hall, its platform and bays, the truck
  ramp), `seoul_below_plant.py` (the L2 plant rooms), `seoul_below_structure.py` (the Structure records and sumps).
- `seoul_below_fitchecks.py`: the whole section's checks on the fit-out's rows.
- Offline tests: `studio/context/tests/seoul_below_<area>_test.py` (python3, stdlib only): build the module's rows
  from synthetic records (and from the real layout), assert counts, finishes, flags, no overlaps of solid parts,
  nothing outside its record's envelope, and print a part and light count. Each test runs alone in seconds.

## The row writer
s1's `studio/context/seoul_rows.py` (class RowWriter, reached as `ctx.rows()`). Methods:
`model(name, parent=0, stream="atomic", attrs=None, tags=None, pivot_attr="", pivot=None) -> index`,
`meta(source_id, group, component, placement) -> index`,
`box / wedge / cyl / ball(cx, cy, cz, sx, sy, sz, yaw=0, pitch=0, roll=0, *, finish, meta=0, flags="", model) -> index`
(plan studs, cz the part's CENTRE height above the street; sx along the part's own x, sy its own y, sz vertical;
yaw degrees CCW from plan +x, then pitch about local plan-y, then roll about local x; a cyl's axis is its local x),
`name(part, name)`, `tag(part, tag)`, `attr(part, name, value)`,
`light(part, cls, face, rng, angle, brightness, colour, shadows, enabled)` (cls may be "kit:<Kit.Light kind>"),
`sign(part, face, text, font, colour, style="plate"|"exit")`, `attach(...)`, `gate(...)` (a Walls.swing door),
`interior(part, entry)`, `tablet_place`, `tablet_seat`, `tables()`. Flags: "d" decor (no collide or touch), "s"
structural (locked), "n" no shadow, "S" a Seat. Finish: "P:<Kit.Palette entry>" or "F:<Context.Finish entry>" only
(answer 20), optionally ending in "@<signed step>" for a tone through Kit.tone (the kit's `toned`). Valid Palette
entries: Stone Paving Oak Walnut Concrete BlackStone Brass Stainless Glass Fin Hood Lawn Fabric Glow Ember Grate
Charcoal Black Water Bark Foliage Ceramic LedWhite PolishedBlack Lacquer Crystal SmokedBronze ClubLeather
CharcoalWool CognacLeather ExitGreen OatmealLinen Celadon PlateBlack (never UvViolet, BlueLed, LaserRed, Gold,
TealVelvet, RoyalVelvet: those are another venue's only; no food tones). Light kinds: use existing Kit.Light kinds
(HwaDown, HwaWalkDown, Cove, Panel, Led, LobbyCeiling, CaseGlow); no new Kit or Palette values.
`tables()` is all-numeric (strings through a Strings list); read rows through `w.part(i)` and `w.corners(i)`, never
`tables()` cells.
Ids: every part gets a Meta: archive objects keep their id; house-added parts
`house.basement.<role>.<nnn>`, group "basement", component the piece, placement the record's name.
Models: one per space (corridor segment, room, stair, lift), stream "atomic", each at most about 1,000 parts
(split a big space into several models); its interior zone part through `interior(part, "LiftHall")` (answer 48).

## Layout records (the Below table; plan studs, z above the street, yaw degrees CCW from plan +x)
A record's local frame: origin (cx, cy), local u along yaw, local v 90 deg to its left, z its finished floor. Exports
go through ctx.xy and ctx.yaw, a pure rotation, so a record's left stays its left and anything given in a record's own
frame (a well's `beside` and `openings`, a door's `s`) is unchanged by the export.

### Room
`{name, kind, level "L1"|"L2", cx, cy, yaw, w (along u), d (along v), z, h, doors, omit}`.
- w and d are the CLEAR size between wall faces; z the finished floor (the dock hall's is DOCK_H under L1); h from the
  finished floor to the ceiling lining (shorter where the room runs under the dock's apron slab: the goods lift's L2
  lobby).
- `omit`: the sides ("u-" | "u+" | "v-" | "v+") whose wall another element builds. "u-" is the wall at u = -w/2.
- `doors`: `[{side, s, width, to, kind (optional), height (optional)}]`
  (Luau form: uniform records; see SeoulPlanBelow). s runs along the wall from its middle, along +u on the v walls and
  +v on the u walls; `to` names the space beyond. A door wider than the kit's DOOR_W_SINGLE is a double.
  - `kind` absent: a house back-of-house door (frame, leaves, casings) in the wall.
  - `kind` "lift" (the kit's DOOR_LIFT, base's DOOR_LIFT reads it): a lift's landing in that wall: a plain opening the
    wall's full height (finished floor to over the lining) with no leaves or casings, the skirting stopping at its
    edges; the shaft's door wall stands in it. The dock hall's end wall carries one for the goods lift (width the
    shaft's outer face, `to` the lift's id).
  - The riser vestibules' well-side door carries `kind` "opening" and `height` (the pad's underside over L1); no
    module reads either: the kit builds it as a house door.

### Corridor
`{name, kind, class "primary"|"aisle", level, a [x, y], b [x, y], width (clear), z, h, openings}`.
- `kind`: "gallery" (A to D), "branch" (riser branches and a two-leg dock passage), "arc" (a concourse stair's
  chords), "corridor" (the rest).
- h is shorter where the corridor runs under the dock's apron slab (L2 A, the goods lift's L2 passage).
- `openings`: `[{side "L"|"R" (seen walking a to b) or "A"|"B" (the ends), s (distance from a along the axis), width,
  height, to, sign {ko, en}}]`.
  - `sign`: the plate over the opening, Korean over English. Every opening the layout makes carries one; ko and en are
    empty strings where the corridor module's names choose the plate from `to` (its KEYWORDS); the corridor module
    reads an absent `sign` the same way. The layout fills it from ROOM_SIGNS (a room door, by the room's kind),
    RING_SIGNS (a gallery's open end onto the pit or the hub) and the tower's names on each gallery's way to its
    service lift (s4's Korean name from the Towers table over the tower's English name; empty until that table is in
    ctx).
- An arc is a list of straight Corridor chords whose ends meet (`chord_corridors`, below).
- An end with an "A" or "B" opening at least the clear width is open: the corridor stops on the face of what it meets.

### Stair
`{name, kind "spiral"|"switchback"|"straight", level, width, class, flights, landings, well (optional), core
(optional), arc (optional), head (optional)}`.
- `level`: "L1", or "L2-L1" for the L1 to L2 switchbacks.
- `flights`: `[{a [x, y], b [x, y] (walking-line start and end of the run, rising a to b), width, z0, z1, risers}]`;
  `landings`: `[{cx, cy, yaw, w, d, z}]`.
- `well`: `{cx, cy, yaw, w, d, z0, z1, beside (optional), openings (optional)}`, the clear rect inside its walls,
  absent when the stair has none (the spiral). Both lists are in the well's own frame.
  - `beside`: `[{side, z0, z1, t}]`: a side (as a Room's) whose wall another element builds from z0 to z1, t thick: a
    corridor alongside, one wall between them, the corridor's. The stair builds that side's wall only outside those
    heights and stops its slabs at the clear face there. The L1 to L2 switchbacks have one entry per corridor they
    stand beside (the gallery and the L2 corridor under it); the lobby stairs one (the gallery).
  - `openings`: `[{side, s, width, z, height}]`: a plain opening in that side's wall where a corridor ends on the well's
    outer face (s from the side's middle, along +u on a v side and +v on a u side; z its sill, absolute). The
    north-east service stair has one for its passage.
  - A well with `beside` or `openings` cuts no foot or head exit of its own: its corridors' openings are its exits.
- `core`: `{cx, cy, yaw, w, d}`, the stage lift's shaft the spiral wraps (another owner's), absent otherwise.
- `arc`: a concourse stair's arc chord names, foot to gallery.
- `head`: the underside of the upper floor a stair with no well arrives through (the stage spiral's: s2's deck
  underside); nothing of the stair stands over it but the top treads. Luau form: a list of none or one number.

### Lift
`{id, shaft {cx, cy, yaw, w, d}, car {w, d, h}, door_yaw, players_only, stops, top_z (optional)}`.
- ids: StageLift, GoodsLift, ServiceLiftA, ServiceLiftB, ServiceLiftC (base's LIFT_IDS).
- `shaft`: the outer envelope turned to the door (yaw = door_yaw, w the shaft's depth along door_yaw, d its width
  along the door face).
  door_yaw faces plan +x or -x (b3's banks).
- `players_only`: true on the stage lift; no fit-out module reads it.
- `stops`: `[{key, ko, en, label, z, head, flush, lobby (optional), staff (optional)}]`.
  - key, ko, en, label from base's STOP_NAMES: STAGE (S), PIT (B1), DOCK (B1), SERVICE (B1), PLANT (B2), PLAZA (L),
    LOBBY (L). z the stop's finished floor; `head` true on a stop at the top whose head another section opens.
  - `flush`: true on a stop whose door architrave lines a reveal cut in the landing wall, so nothing of the lift but
    the stop plate stands out of the floor opening (StageLift's STAGE, in s2's deck); false on every other stop, whose
    architrave stands LIFT_FRAME_D proud.
  - `lobby` (Luau form: uniform records; see SeoulPlanBelow): the stop's lobby Room, built by the lifts module with
    `room_shell(keep=(the landing side,))`; absent where the stop has none. A lobby omits its side facing the shaft.
  - `staff`: `[x, y, z]`, the point in front of the door on the PIT, DOCK and PLANT stops (TELEPORT_STOPS); the
    lifts module works LiftFields' teleport from the shaft itself.
- `top_z`: the shaft's top when it rises past the car's roof; no lift sets it now.
- The stops:
  - StageLift: PIT (the pit floor), STAGE (the deck, head, s2's glass head).
  - GoodsLift: PLANT (L2, lobby "Goods lift lobby L2"), DOCK (L1, no lobby: the hall's DOOR_LIFT door is its
    landing), PLAZA (the district's walking level, head: s1's GoodsLiftPlaza).
  - ServiceLiftA, B, C: SERVICE (L1, lobby "Service lift lobby <key>"), LOBBY (s4's tower lobby floor, head: s4
    opens its floor). A LOBBY stop is flush with s4's lobby floor (scene.json's floor_z) and a PLAZA stop with the
    district's LEVELS street; `check_street_stops` holds both.

### Pit and Hub
`{cx, cy, r (wall centreline), t, z0, z1, sides, vertex_yaw (plan yaw of one vertex), openings}`; the Hub is the
same shape (the round L2 hall under the pit).
- `openings`: `[{yaw, width, height, to, offset, portal {reach, half, z0, z1}}]`, one per corridor meeting the ring.
  - `offset`: the corridor's axis's distance to the left of the radial line at yaw (gallery D's shift; 0 for A, B
    and C). The cut is where the wall's centre line lies within width / 2 of that line. The pit module reads an
    absent offset as 0.
  - `portal`: the corridor's end line and section: `reach` along yaw from the centre (`ring_reach`), `half` its walls'
    outer faces either side of its axis (clear half width plus the wall), z0 its slab's underside, z1 its roof's top.
    The ring squares its opening off to that line (cheeks across the corridor's walls, the floor and lintel across its
    clear width) so the corridor's layers stop flush on it. Every opening the layout makes carries one; the pit
    module reads an absent portal as an opening at the ring's outer face.

### Riser
`{compound, riser (s3's riser id), well {cx, cy, yaw, w, d, z0, z1}, vestibule: Room, branch [its corridor names]}`.

### Dock
`{hall: Room, platform {cx, cy, yaw, w, d, z0, z1}, bays [{cx, cy, yaw, width}], ramp {a [x, y], b [x, y], width,
z_top, z_bottom, drain_w}}`.
- The hall omits v+ (the portal the ramp comes through, built by the dock module, in its room_shell `keep`) and v-
  when it abuts gallery A (A's wall). Its doors: the WIDE door to A or to its passage, and the goods lift's DOOR_LIFT
  on its far end wall.
- The ramp's a is its head at the street, b its foot on the portal's outer face; its width takes in its retaining
  walls; it slopes all the way from a to b; drain_w is the grated drain across the truck opening inside the hall.

### The other exports
- `Galleries`: `[{key, name, axis, level2 (the L2 twin's name, "" for D), tower (the tower its axis meets, "" for D)}]`.
- `RaftSlots`: `[{tower (its English name), poly (the slot's plan rect, counter-clockwise), z0 (my L1 slab's
  underside), z1 (s4's lobby floor)}]`, one per tower gallery (answer 100), s4's to cut.
- `Heads`: `[{name, owner "s1"|"s2"|"s4", points (counter-clockwise), z}]`: where my stairs and shafts open another
  section's floor. s2's come from `stadium_heads(ctx)`; s4's are each lobby stair, service lift landing and service
  lift shaft (s4 opens its lobby floor over them); s1's the north-east service stair, GoodsLiftPlaza and TruckRamp.
- `PlateOpenings`: `[{x0, y0, x1, y1, name}]`: each head of mine outside s1's plate cut that isn't s4's (with my walls
  round it, unless its walls are in its own poly).
- `StaffSpots`: `[{name, x, y, z, yaw}]`.
- `LiftFields` (Luau form: uniform records; see SeoulPlanBelow): one record per lift in b3's Kit.Lifts.Towers shape
  (`seoul_below_lifts.lift_fields`: id, group "Below", cars, home, tickets, floors keyed `<id>_<key>` with z, lobby
  path, ko, en, label, n, framed and, on the PIT, DOCK and PLANT stops only, teleport; doors with axis, face, inward,
  wall, a0, pitch, size, depth, door, height, carH, panel).
- `Levels`, `Structure` (Footing, Lintels, Columns, Retaining), `Drainage` (Channels, Sumps), `Zones`, `Lowest`,
  `PartEstimate`, `Choices`.

## Junctions: one owner each
The fit-out's cross-module overlap check holds every pair of modules to these (seoul_below_fitout's docstring):
- A gallery (A to D, and L2's A to C) starts on the pit's or the hub's OUTER face (`ring_reach`), open, with no end
  wall. The opening is the ring's: its cut, centred on the corridor's axis (`offset`), and its `portal`.
- A corridor meeting a stair well's end (an arc's lead-in at a concourse stair, D at the arrival stair, the
  north-east passage) or a lift lobby ends OPEN on that element's outer face, its end opening at least its clear
  width; the other element's wall carries the opening (the stair's exit or its well's `openings`, the lobby's door).
- A room beside a corridor: exactly one wall between them, the corridor's (carrying the door); the room omits that
  side, and room_shell stops its slabs at the omitted face and its v walls at an omitted u face. A side the room's own
  module builds (a lift's landing wall on its lobby, the dock's portal) is in room_shell's `keep`.
- A stair well beside corridors (the L1 to L2 switchbacks, the lobby stairs) has their walls as its own on that side
  (the well's `beside`); the corridors' openings are its exits.
- The spiral's guards and cap rails stop on the stage lift's shaft and landing faces; the pit's floor and the hub's
  roof slab are cut round the shaft.
- The goods lift stands past the dock hall's far end, its door wall in the hall's end wall (a DOOR_LIFT door); the
  hall's slabs are cut round the shaft (roof_cuts and slab_cuts) and round the dock sump (slab_cuts; the structure
  module builds the sump).
- Slabs and roofs that meet: one owner per contact; a corridor's slab stops at a room's floor edge (the room's stops at
  its omitted face), a ring's opening floor at the corridor's end line.

## Placement
`layout(ctx)` runs the steps in order: stage, galleries, risers, concourse stairs, tower slots, show control, gallery
rooms, the north-east service stair, the dock, moved rooms, level 2, the L1 to L2 stairs, the goods lift, the
perimeter footing, drainage, columns. Each search that finds no place leaves its element out and writes a layout note
naming it, which the checks print as a FAIL.

### Base helpers and constants (seoul_below_base)
- `ring_reach(ring, yaw, off, half)`: how far along yaw from a ring's centre its outer face reaches at most across the
  band of laterals off - half to off + half (left of yaw): where a corridor of outer half width `half`, its axis `off`
  from the radial line, starts clear of the ring's wall. Galleries A to C start there on the pit (off 0), D at its
  shift, the L2 corridors on the hub.
- `chord_corridors(L, name, centre, radius, a0, a1, width, level, cls, lead=None)`: an arc at `radius` from angle a0
  to a1 as straight chords ("<name> chord <k>", kind "arc") whose ends meet, each turning at most CHORD_DEG; with
  `lead`, a first straight chord from the point `lead` to the arc's start. A concourse stair's arc leads in from the
  well's outer face at its foot, the arc starting LEAD_IN on along the stair's line, so the walk leaves the stair
  square before the arc turns.
- `open_corridor(cor, p, width, to, height=DOOR_H, sign=None)`: an opening in a corridor's wall or end at p; `sign`
  (ko, en) or NO_SIGN's empty strings. SIGN_KO and SIGN_EN name the `sign` fields.
- `ROOM_SIGNS`: the plate over a room's door in its corridor's wall, by the room's kind, where the room's name names no
  wayfinding destination. `RING_SIGNS`: pit (무대 STAGE) and hub (허브 HUB), over a gallery's open end. The Korean
  words await the user's review (docs/builders/s5.md).
- `DOOR_OFF`: a door off its wall's middle, by room name: its centre's offset along the room from the room's middle
  (the workshop's double door between its welding bay and tool cabinet at one end and its drill press at the other).
- `room_on`, `door_to_corridor`, `room`, `corridor`, `patch`: the shared builders.

### Clearances (seoul_below_clear)
Footprints may be concave (s4's are cut along the drum's outer line), so every test against a tower's footprint is
for any simple polygon: `point_in` (ray crossings), `overlap` (a convex polygon, shrunk by EDGE so touching doesn't
count, against a simple one), `gap` (the true clear distance), `inside` (every point inside and no edges crossing),
`towers_clear(L, poly, need)` (at least `need` off every footprint, bounding boxes first), `tower_gap`, `gallery_gap`
(to the towers' podium gallery footprints), `on_plaza` (outside the drum's plaza line). `blocks(L, level, skip)`
lists my elements on a level with their walls plus the other sections' pads, rig footings and megacolumn foot zones;
`clear(poly, blocks)` names those poly overlaps (convex test, bounding boxes first). `axis_entry` is where a ray first
crosses a footprint's outline. `l12_reserve` and `l2_reserve` stand in for the L1 to L2 stairs and the L2 plant rooms,
which are placed later, so the earlier searches keep off them.

### Raft slots, lobby stairs and service lifts (seoul_below_slots)
Each tower gallery (A, B, C) runs on along its axis through its tower's footprint into a slot in the tower's raft
(answer 100: s4 cuts the raft, my parts fill the slot) and ends at its lobby stair and service lift.
- The lobby stair: a switchback BOH wide from L1 to s4's lobby floor, N_LOW risers in its lower flight, on
  LOBBY_STAIR_SIDE[key] beside the gallery (`beside`, the gallery's wall), its mid landing toward the stadium and its
  foot and top at the far end; the gallery opens into it at its near end. Its head (over the upper flight) is s4's.
- The service lift: the house's service lift shaft (Plan.luau's SVC_LIFT), door toward plan +x or -x, on the other
  side. On A, the shaft against the gallery's wall and its lobby on along the wall, the lobby's door in the gallery's
  wall. On B and C, a BOH-deep lobby and a passage along archive v to the gallery's wall; where none fits, the gallery
  bends at its end onto archive u (a mitred leg as wide as itself, "<gallery> lobby leg") into a lobby square to
  archive u with the shaft on its v side. Stops SERVICE and LOBBY; the landing and the shaft are s4's heads.
- The slot: from where its band (the gallery, stair and lift with their walls, across the axis) first enters the
  footprint (`_band_entry`: the least entry over lines a stud apart, since a concave cut dips toward the stadium off
  the axis) to past the stair and the lift. Its far part lies inside the footprint (`inside`); it keeps clear of s3's
  megacolumn foot zones and rig footings and s2's free perimeter columns; its pieces keep clear of every block. The
  search starts at the axis's entry (or `s_min`, an arrival zone's start once s4 sends it) and steps GRID along the
  axis for SEARCH_RUN. `check_slots` holds each slot to these and to holding its stair, lift, lobby and passage.

**The lobby heads come from the tower interiors (agreed between s5 and the tower-interiors owner, approved by the
main director, 2026-11-03; being built).** The tower-interiors owner publishes, per tower, from a pure function that
reads only the archive, `ctx.footprints()` and `joint()` (`seoul_towers_lobby_design_plan.below_heads(ctx, tower)`,
its records also in the Towers table), the lobby stair's cut, the service lift's shaft with its door side and the
landing, all inside its arrival zone, clear of s2's portal jambs and of the 12-stud primary route from the street to
the joint opening. Below fits its lobby switchback and service lift under those rects and FAILs where it can't; the
search above becomes that fit. The lobby floor's top is `design_plan(ctx, tower)["z"]["floor_top"]` (s2's slab top):
the LOBBY stop and the stair's top read it, and Below's well and shaft walls stop at its `floor_bottom`.
`seoul_below.raft_slots(ctx)` gives the slots as those rects grown by Below's wall thickness, z0 Below's L1 slab
underside and z1 the lobby floor top, needing no section table; the towers' owner cuts the raft from it. The
tower-interiors owner builds the lobby floor's holes, the stair's guards (every open side but the upper flight's
arrival), the shaft's enclosure and the landing door above the LOBBY stop (the house lift-lobby door, on the shaft's
door side), and the check that each head is open, guarded and flush.

### Show control, the north-east service stair and the dock (seoul_below_service)
Each is a search in gallery A's frame (s along its axis, t to its side) that keeps clear of every block and the
reserves:
- Show control (answer 23): a Room of kind "show_control" on A's left, its short wall (u-) on A (omitted, the
  gallery's) with a BOH door; stepping back along A from A's raft slot face, the first spot clear of every tower's
  footprint. A side element along A reaches at most to A's raft slot face.
- The north-east service stair: a BOH switchback on A's left whose head (s1's) is on the plaza, SETBACK off every
  tower's footprint and GALLERY_GAP off their galleries, reached from A by a BOH passage ending on the well's outer
  face (the well's `openings`).
- The dock (answers 47, 78): the hall (DOCK_LEN along A, DOCK_D plus APRON deep) on A's right, its ramp straight on
  along A's right normal (plan south) at RAMP_SLOPE up to the street. The search goes out from A (abutting at t 0,
  then a stud at a time) and, at each t, back along A from the slot face. Hall, ramp and the goods lift stand SETBACK
  off the towers (the ramp, yard and road move, never a tower); the ramp and the goods lift's plaza head lie on the
  plaza and GALLERY_GAP off the towers' galleries. The hall abuts A, else a WIDE passage joins it: straight from A's
  wall ("Dock passage"), or two mitred legs out of another gallery along its normal and then square into the hall
  ("Dock passage leg 1", "leg 2", kind "branch"). The hall's middle stays on whole studs (s1's road runs on the ramp's
  axis).
- The goods lift: past the hall's far end along A, its door (GOODS_DOOR) toward the pit onto the platform, the first
  t out from the hall's near wall where its shaft and plaza head (the shaft and the landing in front of its door) lie
  on the plaza, SETBACK off the towers and GALLERY_GAP off their galleries, the shaft clear of every block, and its L2
  lobby and passage keep off the L2 blocks and reserves. Its L2 stop: "Goods lift lobby L2" and "Goods lift passage
  L2" off L2 A, both under the apron's slab.

### Rooms along the galleries (seoul_below_routes)
Each ROOMS row stands beside its gallery at its own s0 and side when it fits, else at the nearest s along that side
from its own outward, then along the other side. It fits when it is at least AISLE from the gallery's start, short of
the gallery's raft slot, its walls clear of every tower's footprint, of every block and reserve (walls may touch, never
overlap) and of every space's clear floor. A room its own gallery can't hold waits for `moved_rooms`, which runs after
the dock and the north-east stair: it tries the other galleries in reverse key order (the arrival spur D first) with a
note naming each move; a room that fits nowhere is left out with a note.

### Structure: columns
`columns(L)` sets a column grid (COL square) only in a room both of whose sides pass SLAB_SPAN; a room with a side
within it spans one way, wall to wall. The dock hall's length along A (DOCK_LEN) is within SLAB_SPAN, so the hall
spans across its length with no columns, bay-line ones included: its bays are marked only by the dock module's open
roller-door frames on the platform edge. No room in the layout gets columns now.

## House constants (read from studio/build/Plan.luau and Kit.luau text through the kit; never retype)
DOOR_H, DOOR_LEAF_T, STAIR_RISER, STAIR_TREAD, LIFT_DOOR, LIFT_DOOR_H, FINISH_T, AVATAR_H, and the Kit.Detail values
the house uses for these pieces (skirting, sills, glow strips, joints): find each in Kit.luau.

## Rules
Parts and built-in materials only. Every size and position in Python from the record or a named constant with a
`why=` comment; Luau gets only rows. Seating floats off the walls (groups with space behind; shelves, cabinets,
counters, ledges on walls). Players may climb; no anti-climb pieces. Signs bilingual (Korean over English), one row a
line, Kit.Display spacing (the builder applies it), never the middle dot. No two visible faces coplanar and
overlapping (no z-fighting): a decorative piece stands off its host face. Linear members meet flush at corners.
Every door: DOOR_H high; widths 8 (single BOH) or 12 (double: docks, stores, plant). Work only in your own worktree;
commit there; never push, never touch main or another worktree, no git stash, no heavy runs (full suite, the
code-quality gate). Report: sha, files, test output, part and light counts, anything in this contract you needed
changed.

## seoul_below_kit.py API (the kit's docstring is the full list; the others call these)
- `house() -> dict`: the house constants above (DOOR_H, DOOR_LEAF_T, STAIR_RISER, STAIR_TREAD, LIFT_DOOR,
  LIFT_DOOR_H, FINISH_T, AVATAR_H, plus WALL_T, SLAB_T, DOOR_W_SINGLE, DOOR_OPENING_H, SKIRTING_H, SKIRTING_D and the
  others the kit itself uses), read once from Plan.luau / Kit.luau text.
- `FIN`: frozen dict of finish roles -> "P:<entry>": wall (Concrete, board-formed), wall_dark (Charcoal), floor
  (BlackStone), floor_plant (Concrete), ceiling (Charcoal), skirting (BlackStone), trim (Brass), glow (Glow), steel
  (Stainless), grate (Grate), hood (Hood), glass (Glass), wood (Walnut), oak (Oak), seat (CharcoalWool), leather
  (CognacLeather), exit (ExitGreen), sign_plate (Brass), sign_text (BlackStone), led (LedWhite), black (Black).
- `toned(finish, step) -> finish`: the finish with a tone step ("P:Concrete@5").
- `Frame(cx, cy, z, yaw)`: `.pt(u, v) -> (x, y)`, `.yaw(a=0) -> plan yaw`, `.box(w, u, v, z0, su, sv, sz, *,
  finish, model, flags="", meta=0, yaw=0) -> part` (z0 the bottom; a box turned by yaw within the frame);
  `.wedge(...)`, `.cyl(...)` alike, `.vcyl` (upright from z0 to z1), `.run`, `.along`; `Frame.of(record)` from any
  record with cx, cy, yaw, z.
- `hid(role, n) -> str`: "house.basement.<role>.<nnn>"; `meta(w, role, n, component, placement) -> index`.
- `wall(w, f, u0, v0, u1, v1, z0, h, t, *, finish, model, openings=(), meta=0, bands=False, face=None) -> [part]`: a
  straight wall from (u0, v0) to (u1, v1), t thick centred on that line, with openings [(s from the start, width,
  height[, sill])], a lintel over each. `bands=True`: board-formed, a piece per BAND course, flush, in alternate tones
  of the finish (+TONE and -TONE through Kit.tone, README section 7); call it rather than making bands yourself.
  `face=(lo, hi)`: the height of the exposed face the courses count over (the plain finish outside it).
- `door(w, f, u, v, z, width, wall_yaw, *, model, double=False, swing=True, wall_t=None, meta=0) -> [part]`: a house
  back-of-house door in an opening (frame, leaves, pulls, threshold, a kick plate), working through `w.gate(...)` when
  swing.
- `shell_pad(room, keep=()) -> {side: pad}`: how far past each clear face a room's shell reaches (its slabs, and its
  v walls past the corners): WALL_T on a built side or a side in `keep`, 0 on an omitted side (that wall and the slab
  under it are another element's). The lifts module uses it to place a lobby's landing wall.
- `room_shell(w, room, *, finishes=None, model, ceiling_services=True, lights="HwaDown", floor_cuts=(), meta=0,
  glow=None, keep=(), slab_cuts=(), roof_cuts=()) -> dict`: floor slab and BlackStone tiles, board-formed walls with
  the room's doors (skipping `omit`; a DOOR_LIFT door a plain full-height opening), skirting, roof slab, ceiling lining
  with glow lines and a services grid, the interior zone.
  - `keep`: omitted sides whose wall is the caller's own (a lift's landing wall on its lobby, the dock's portal): the
    slabs reach under them and the v walls run past their corners, as on a built side.
  - `slab_cuts`: room-local rects (u0, v0, u1, v1) cut through the floor slab and its tiles (a sump or a shaft in the
    floor). `roof_cuts`: the same through the roof slab (a lift shaft rising past it). `floor_cuts`: rects left
    untiled over the slab (a drain).
  - `glow`: None for the default lines, or room-local lines (`[]` for none); the services keep clear of them.
  - Returns `dict(frame, inside (u0, v0, u1, v1), z 0, h, faces {side: dict(a, b, inward, off, doors [(s0, s1)])},
    glow, zone, parts)`.
- `ceiling_services(w, f, u0, v0, u1, v1, z, *, model, spacing, meta=0, clear_of=())`: sprinklers, detectors, speaker
  grilles, diffusers on a grid (the HWA ceiling's vocabulary).
- `glow_line(w, f, u0, v0, u1, v1, z, *, model, light_kind=None, every=None, meta=0)`: a recessed Glow strip with
  optional kit lights along it.
- `sign(w, f, u, v, z, face_yaw, ko, en, *, model, style="plate", width=None, off=0, meta=0)`: a bilingual plate
  (Brass plate, BlackStone text) or the exit sign (style "exit"; EXIT_KO and EXIT_EN from Build/Circulation.luau).
- `cable_tray(...)`, `pipe_run(...)` (both with `ceiling=`), `drain_channel(w, f, u0, v0, u1, v1, z, width, *, model)`
  (a grated trench), `column(w, f, u, v, z0, z1, size, *, model)` (concrete with a brass ring at base and capital),
  `pallet_rack(...)`, `walkway_lines(...)`, `clear_of_lines(...)`.
- `interior_zone(w, f, u0, v0, u1, v1, z0, z1, *, model) -> part`: an invisible decor box with
  `w.interior(part, "LiftHall")`.
- `overlaps(rows) -> list`: pairs of solid parts that intersect (oriented boxes, by the writer's corners()); used by
  every test.
- `VALUES`, `luau_block`, `luau_fields`, `luau_string`, `strip_comments`, `read_text`: the one Luau value reader every
  module uses.
- `DOOR_LIFT` ("lift"): a Room door's kind for a lift's landing in that wall.

### Kit conventions
- Every height a kit helper or Frame method takes (z, z0, z1) is RELATIVE TO THE FRAME'S FLOOR (frame z): 0 is the
  finished floor, h the ceiling lining's underside. For absolute heights use Frame(cx, cy, 0, yaw). Yaws passed to
  helpers (wall_yaw, face_yaw, a box's yaw) are relative to the frame's u.
- Room record reading: w and d are the CLEAR size between wall faces; a door's s runs from the wall's centre, along +v
  on the u walls and +u on the v walls. The v walls run full length, the u walls fit between them; an omitted side
  (not in `keep`) leaves the slabs and the v walls stopped at its clear face for whoever builds that side.
- Solid vs decor: structure "s" (walls, slabs, tiles, ceiling lining, columns, ceiling services); trim that only
  dresses a face "d" (casings, skirting, rings, glow lines, plates, trays, pipes, grate bars). overlaps() checks solids.
