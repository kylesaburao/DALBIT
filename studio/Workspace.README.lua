--[==[
DALBIT (달빛) — PLACE README
============================
This script holds the place's context: the design language, the spatial plan,
the binding decisions, the build workflow and the open items. It contains no
code and is disabled. Read it in full before exploring or changing the place,
and keep it current when a change affects what it describes.

Companion files (outside the place, in the project folder k-bbq-roblox/):
  plans/sky-junction-c3.png   plan sheet: main floor, lower floor, section A-A
  plans/render_plan.py        source of truth for every plan coordinate; it
                              redraws the sheet and prints the clearance and
                              walkability checks
  studio/context/context_plan.py
                              source of truth for every context value
                              (skyline, own tower, air taxis); it prints
                              the context checks and exports ContextPlan
  reference-images/           the client's architectural reference photos


1. CONCEPT
----------
Experience   A hangout with light roleplay and working Korean BBQ tables that
             players order from.
Setting      Seoul, year 2100. The restaurant fills a two-floor structural
             "sky junction" about 600 m up a ~1,200 m megatall. Other
             megatalls stand at eye level.
Tone         Quiet future. Technology is invisible; the future shows through
             structural scale, impossible spans, slowly moving facade fins,
             the 2100 skyline and distant air traffic. No neon, no holograms,
             no sci-fi surfaces.
Identity     Korean identity is subtle and abstracted: proportion, materials,
             rhythm. No literal motifs.
Brand        DALBIT (달빛, "moonlight"): one house, three venues, one evening
             (docs/BRAND.md in the repo). HWA (화, fire): the Korean BBQ,
             i.e. the main floor plus the lower floor's glass bar, communal
             grill, bar lounge and private rooms. UMBRA (shadow): the
             speakeasy. ECLIPSE (darkness): the night club. The evening runs
             Fire -> Shadow -> Darkness; each venue can be visited alone.
Fidelity     PC-first fidelity. Geometry is Parts and unions only (no custom
             meshes). Built-in Roblox materials only (no MaterialVariants, no
             uploaded textures). One exception (phase 6e, the user): the club's
             dance and DJ animations are uploaded animation assets that Claude
             constructs and the user uploads; ids live in Kit.ClubLife.
References   Contemporary Seoul hospitality interiors (concrete, pale oak,
             stainless, terrazzo, hidden light), Pan Pacific Orchard's sky
             garden for the portal, and transfer-slab towers with massive
             round columns for the structure.


2. COORDINATES AND SCALE
------------------------
Units        Studs. Avatar-adjusted scale: an R15 avatar is ~5.5 studs; real
             proportions are stretched so doors, corridors and ceilings feel
             right for a third-person camera.
Planning     4-stud grid for walls, columns and furniture.
Plan frame   Origin at the south-west corner of the floor plate.
             plan x = east, plan y = north, z = height above the lower floor's
             finished floor (the single height datum: every "+n" in the
             plans and this README is measured from it).
World        plan x -> world +X, plan y (north) -> world -Z, plan z -> world
             +Y. The plate's south-west corner is at world (0, 0, 0), so the
             datum is world Y = 0 and world Y equals plan z. The origin is
             one constant (Kit.Y0, section 17); moving the building later is
             one PivotTo of Workspace.Dalbit.
Doors        All 10 high. Widths: 14 sliding openings (portal, east wing),
             12 double doors (core lift lobby on both floors, glass bar), 8
             (club flush and inner doors, service lift, fire stair, kitchen),
             6 (the two UMBRA bookcase doors), 5 (lift doors).
Steps        Changes of level use 1-stud risers.


3. STRUCTURE
------------
Floor plate       240 x 240.
Mega-columns      8 cylinders, diameter 16, raw board-formed concrete, at grid
                  lines A/B/C (x = 20, 120, 220) x 1/2/3 (y = 20, 120, 220),
                  i.e. inset 20 from the plate edge. Each has a thin brass
                  ring at base and capital. They rise uninterrupted through
                  both floors, mega-deck to mega-deck.
Centre column     Cruciform (+) at grid B2 (120, 120): arms 16 thick, overall
                  span 32. Same board-formed concrete.
Core              48 x 48 at x 44-92, y 116-164, walls 2 thick in board-formed
                  bands: six lifts in two banks of three around the lift
                  lobby (x 58-78, y 118-150, on both floors, ceiling 14 above
                  its floor, entered through the 12-wide core door on the
                  south face), fire stair (north-east; door from the main
                  lobby and on the core's north face below), service lift
                  (north-west, opens west to the kitchen on the main floor
                  and north on the lower floor). No other columns in the
                  plate.
Mega-decks        12 deep, above and below the junction. Their edges are
                  exposed board-formed concrete bands with one recessed brass
                  line. Tower floors continue above and below.
Heights (z)       -12 deck bottom | 0 lower floor | 16 lower ceiling |
                  20 main floor | 44 oak rafts | 68 soffit | 80 deck top.
Main floor        One 48-stud volume under the soffit. Dining zones are
                  defined by floating oak-slat rafts at +44 (24 above the
                  main floor).
Lower floor       16 clear. HWA has solid perimeter walls inside the facade:
                  no views. ECLIPSE (north and east facades) and UMBRA (east
                  and south) have no wall behind the facade: their glass is
                  black-tinted EclipseGlass (section 7), so the city shows
                  dimly through it.


4. CLEARANCE STANDARD (binding)
-------------------------------
Primary routes                          >= 12 studs
Aisles between furniture groups         >= 6
Furniture and room walls to any column  >= 6
Every seat, room, door and zone must be reachable.
render_plan.py enforces this every time it runs: it checks every registered
footprint against every column and the key walkways, then flood-fills each
floor over a 0.5-stud point grid from the arrival point (main: the lobby
spawn; lower: the stair foot), keeping only points whose exact distance to
every obstacle is at least half the width (6 or 12), so a 5.0 gap fails at
6. Every seated side of every table, and every room, door and zone, is a
target that must be reached at its required width. Keep both checks passing
when the layout changes. The same targets are exported to Plan.TARGETS and
checked in Play mode with PathfindingService (docs/TOOLING.md).
UMBRA exception (the user's choice, DECISIONS U10): inside UMBRA the aisles
between seat groups are 3 (UMBRA_AISLE), and every UMBRA seat is a target
reached at width 3. NPCs don't fit between its groups: Play pathfinding to
UMBRA's seats uses agent radius <= 1.5. Kept at the standard: the 12-wide
spine along UMBRA's west wall between the two bookcase doors (UMBRA_SPINE),
both bookcase swings, the bar's staff aisle, and >= 6 to every column.


5. MAIN FLOOR (+20) — ARRIVAL SEQUENCE AND ZONES
------------------------------------------------
Spawn             Inside the core: the lift lobby (spawn at plan 68, 138,
                  facing south). Dark stone floor and walls, brass lift
                  doors, a ceiling 14 above the floor, low and dim:
                  compression before release.
Core door         South face on the entry axis (x = 68). West of the door
                  the wordmark: a dark-stone plate with "달빛 DALBIT" in
                  brass, centred on x 55, 6.5 above the floor. East of it
                  the host desk stands flush against the core (x 76-82): a
                  6 x 2.5 dark-stone block 3.6 high on a recessed kick, a
                  brass line along its front's top edge, the same wordmark
                  plate on its front, two oak menus on top. The
                  service lift opens west into the kitchen's door on the
                  main floor and north toward the communal counter on the
                  lower floor.
Entrance hall     48 tall. The monolithic stair and light shaft sit on the
                  entry axis, 24 in front of the core door. Two water
                  channels (x 32-36 and 100-104) flank the stair and run
                  from the stair's top edge (y 92) south to the facade:
                  still black water 0.3 below the floor inside flush
                  black-stone kerbs, in a shallow recess of the slab. The
                  water is walkable (its surface collides). Black stone
                  cubes stand in it every 8 (11 per channel, tops
                  alternately 1.4 and 2.8 above the floor); they are solid,
                  and avatars use them as stepping stones. The 12-wide lanes
                  are measured to the cube rows (12.6 in the plan; beside
                  the void, 12.00 to the balustrade's shoe). Between the
                  channels four dark-stone standing tables stand in a 2 x 2
                  (centres x 52 / 84, y 24 / 36; 4 x 4 tops 3.6 high on a
                  pedestal), with 12-wide lanes along both channels and 24
                  on the axis between the pairs. The DJ stands at the south
                  facade with their back to the glass, facing the hall: a
                  dark-stone console with a brass line on its hall face,
                  two decks and a mixer on it, on a 1-stud plinth that also
                  carries the DJ's spot, and a 12-high dark speaker slab on
                  each side.
Monolithic stair  Board-formed concrete U-stair, 40 x 40 void at x 48-88,
                  y 52-92: west flight (x 48-60) down to a landing at +10,
                  east flight (x 76-88) down to the lower floor. Flights 12
                  clear, 10 risers of 1 with 3-deep treads, the lowest tread
                  flush with the landing. The landing (y 52-62) runs on
                  between the flights to the light shaft (y 64), so the turn
                  is 12 deep. The west flight sits on a sloped waist whose
                  soffit continues the landing's underside (headroom 9 at the
                  landing, rising northward); the east flight is solid to
                  the floor. Glass guards on every open edge of the flights
                  and the landing and across the slots beside the shaft,
                  outside the 12-wide flights; glass balustrade around the
                  void on the main floor, open at the top of the west flight.
                  The landing's guards hang a riser below its underside, as
                  the flights' do below their soffit, so each flight's guard
                  meets the landing's flush where its nosing line reaches the
                  landing (GUARD_JOINT_W y 62, GUARD_JOINT_E y 65).
Light shaft       A tall slot (x 62-74, y 64-90) between the flights, from
                  the lower floor to the soffit: a cream lantern inside a
                  glass skin. It anchors the void and lights it: a
                  SurfaceLight on each side of the lantern glows through the
                  skin.
Lounge            South-west of the hall, west of the water (waiting
                  area): two groups (y 52 and 80) of low cream sofas on oak
                  plinths facing each other across a low oak table with a
                  small brass lamp (shade only, no light), long axis
                  north-south, leaving a 12-wide lane along the water.
                  Between the groups a bare angular tree, about 14 high, on
                  a dark-stone plinth 6 square.
Open kitchen      West of the core (x 6-36, y 134-168), under its own oak
                  raft. Stainless counters with work tops 3.6 high on
                  recessed kicks: the west counter is the cooking line
                  (griddle, range, griddle, with fridge doors either side)
                  under a black trough hood hung from the raft; the island
                  (x 16-28, y 145-157) with its sink; the pass along the
                  north side, open above its top to north dining; along the
                  south side the glass butcher display facing the hall
                  (x 12-34: stainless body, glass front and top to 4 high,
                  trays of meat, a recessed glow strip) between 4-high
                  stainless counter-wall pieces. A 4-high stainless upstand
                  fills the strip between the west glass and the counters
                  (x 3.3-6), so the strip behind the lounge dead-ends there.
                  Two stainless wall shelves above head height on the east
                  wall carry plates and bottles. The kitchen is reached
                  only through its 8-wide door from the service lift; its
                  aisles are 6.0 (west), 7.2 (east; 6.8 by the parked door
                  leaf) and 7.0 either side of the island.
Dining zones      South dining (hall, east of the water), core-side dining
                  (between core and portal, north of the centre column),
                  north dining (two rows of seven tables at y 182 and 200,
                  and four tables against the banquette). Each zone sits
                  under an oak raft: north dining under two rafts with
                  their joint at x 84-88. The banquette is a built-in oak bench against
                  the north glass (y 233-237) with a cream cushion and a
                  low oak back rail; its tables have chairs on the room
                  side. A raft wraps any ring column inside it (A3 and B3
                  in the north rafts, C1-C3 in the east wing) with a square
                  cut-out 2 clear of the column face, an oak fascia and a
                  recessed brass line. Every grill table carries a setting
                  (6 plates, 6 chopstick pairs, 3 banchan).
Wind portal       Open-air passage x 144-200, open at the north and south
                  ends, wind moving through, oak-slat soffit with recessed
                  linear lights above. Entered through a 14-wide sliding
                  opening in the interior glass (y 90-104), on the lane
                  between south dining and the centre column. Six terrace
                  grills run along the west glass 12 off it, with a break on
                  the opening's line; lawn with three oak-and-fabric
                  cabanas in the middle; along the east, 11 board-formed
                  concrete planter troughs (bays of up to 16 with 2-wide
                  paved gaps; 3 high with a brass top line, low grass and
                  one multi-stem angular tree each), with a wide break
                  opposite both openings; at both ends five oak loungers
                  with cream cushions and an upholstered back, and a long
                  dark-stone bench, facing out to the open ends. The open
                  ends get a glass balustrade plus an invisible wall up to
                  the soffit.
East wing         Glass dining pavilion x 200-240, entered from the portal
                  through a 14-wide sliding opening (y 104-118): one column
                  of eight grill tables on x 220 with views into the portal
                  and out over the city, under one continuous oak raft
                  (x 204-236, y 4-236) that wraps columns C1-C3.
Facade            Full-height glass between kinetic vertical fins.


6. LOWER FLOOR (0)
------------------
Stair foot        The east flight lands north of the void. The underside of
                  the west flight and the +10 landing is walkable (headroom
                  9+, 8 under the landing's edge guards), so from the foot
                  you walk under the stair straight to
                  the bar; 12-wide walkways also run around both sides.
Glass bar         South of the stair, x 42-94, y 5-40, glass on three sides
                  to the ceiling, double glass door (x 48-60) under the west
                  flight, in line with the walk-under lane from the stair
                  foot; both leaves park inside east of the door. 12 clear
                  between the stair void and the glass. Walnut counter
                  (BAR_COUNTER x 50-86, y 20-23: BAR_DEPTH 3, top at
                  COUNTER_Z) with a brass edge, a detailed front and
                  under-bar (C2, C3), a beer tower and a brass foot rail
                  at FOOTREST_Z; its ends stand BAR_END 8 from the side
                  glass. Seven square stools with backs on its north side
                  (BAR_STOOLS, STOOL_PITCH 5) at BAR_SEAT_Z, upholstered in
                  charcoal wool (HwaSeat). The walnut back-bar (BACK_BAR, 3
                  deep) along the south wall: a cabinet to COUNTER_Z, a
                  panel to DOOR_H with shelves, mirrors in one level
                  (HwaMirror, opaque), recessed Glow strips and opaque
                  bottles (Roblox draws no transparent part behind Glass);
                  a 12-wide staff aisle between it and the counter.
                  Shakers, ice tongs and tasting flights (four ceramic
                  cups) on the counter.
Communal grill    North of the core (COMMUNAL x 44-128, y 181-187, 6 deep,
                  TABLE_DEPTH): a dark-stone counter at table height with
                  an A7 edge and a brass line along each long face, built
                  round one ember trench (TRENCH_W 2 on the centreline,
                  TRENCH_INSET 2 in from each end, with its liner, ledges
                  and tongs) under a long grate with a brass rim, with
                  downdraft slots. Over the trench hangs a shallow duct
                  (HWA_DUCT, underside HWA_DUCT_UNDER, DUCT_H 0.3, on
                  hangers; DECISIONS 5c2-4 amends F19) with six louvres
                  (HWA_LOUVRES) in its underside and the seven trench
                  downlights flush in it between them. Twenty-one square
                  stools with backs a side (COMMUNAL_STOOLS,
                  COMMUNAL_STOOL_PITCH 4) at SEAT_Z, facing it. Both lanes
                  are 13.4 (core to the south stools, north stools to the
                  room fronts). A place at every stool and the shared
                  spread between them, beef and pork along the grate.
Bar lounge        East of the stair: seven groups (LOUNGE_GROUPS) arranged
                  around the centre column, six south of it and one north,
                  so 12-wide routes stay open to the communal counter, the
                  private rooms and the club. Each group is a legged
                  dark-stone low table (LOUNGE_TABLE_H) with four club
                  lounge chairs in charcoal wool facing it; a brass lamp,
                  candles, menus, a soju bottle and tumblers on each table.
Reading nook      By the UMBRA bookcase door's HWA face: two wing chairs in
                  cognac leather (NookLeather) at NOOK_READING with a side
                  table and a floor lamp on a rug (NOOK_RUG, walkable); a
                  lit glass case and a plant group (NOOK_DISPLAYS); a bench
                  (NOOK_BENCH); a picture light over the bookcase; warm
                  glow lines (no light) at both jambs of the door.
Private rooms     Walnut rooms. North row (front y 204): four rooms at x
                  5-50, 50-72, 72-94, 94-144; columns A3 and B3 stand as
                  features inside the two wide end rooms. West side (front
                  x 36): four rooms (y 40-72, 72-104, 136-166, 166-196).
                  Each north room holds an 8 x 5 grill table seating 4;
                  north room 4 a second one east of B3
                  (NORTH_ROOM_EXTRA_TABLES) with its own walk-in gap
                  (NORTH_EXTRA_SCREEN_DOORS). West rooms 3 and 4 hold two
                  4-tops each, turned along the room (WEST_ROOM_TABLES).
                  West room 2 (WEST_PLATFORM_ROOM) holds one table and a
                  raised floor-seating platform (WEST_PLATFORM, one riser,
                  on the back and far walls): a soban (WEST_SOBAN, a low
                  table at SOBAN_Z with a grill, its hood on a rod, the
                  seating response and its lights) and four floor cushions
                  (DECISIONS 5c2-6). West room 1 (WEST_RESTROOM_ROOM) is
                  empty with an open front, kept for phase 5c3's lower
                  restroom pair. Every table is a detailed grill table with
                  Korean modern chairs in walnut and charcoal wool; its
                  detailed hood hangs on a rod from the ceiling, with the
                  seating response and its hood and ember lights. Each front
                  is a kumiko screen of translucent cream fabric in thin
                  walnut frames up to DOOR_H (F20), with an 8-wide walk-in
                  gap (SCREEN_DOOR) centred on the table; a sliding leaf
                  parks behind the longer screen run (north rooms 2 and 3:
                  two half leaves, one behind each run). North room 4's
                  first table keeps 6.0 to column B3 and 3.2 to the room's
                  west wall, at its unseated end (accepted, DECISIONS 2c).
                  In the rooms: sideboards (ROOM_SIDEBOARDS), byeongpung
                  folding screens behind the west tables and the soban
                  (BYEONGPUNG), coat racks (ROOM_COAT_RACKS) and art (on
                  the north rooms' west walls); walnut panelling on the
                  back walls. A full setting with a dolsot on every table.
                  The rooms have no downlights: each is lit by its hoods.
Open floor        Two 4-seat grill tables (HWA_OPEN_TABLES, (102, 26) and
                  (137, 150), long axis x), as the rooms' tables, their
                  hoods on rods from the lower ceiling.
HWA extras        The dry-aging cabinet (AGING_CABINET: a lit case with a
                  salt-brick wall and cuts), the soju and kimchi fridges
                  (SOJU_FRIDGE, KIMCHI_FRIDGE), four slatted screens
                  (HWA_SCREENS), five planters (HWA_PLANTERS), three wall
                  shelf runs (HWA_SHELVES) with onggi, ceramics and books,
                  and at the stair foot the flush brass floor inlay
                  "화 HWA" (HWA_INLAY), reading upright to guests coming
                  down the stair.
HWA detail        Walnut panelling on the private rooms' back walls (the
                  bar-lounge wall stays bare), skirting standing proud of
                  it (SKIRTING_D) and a crown; cladding on the columns in
                  HWA (A1, A2, A3, B1, B3, B2); thresholds at the
                  doorways, the UMBRA door's included; pulls on the
                  glass-bar door's leaves; three exit signs
                  (HWA_EXIT_SIGNS, "비상구 EXIT" on ExitGreen) and a
                  staff-only sign.
HWA ceiling       Twenty-six hidden downlights, each a lit square recessed
                  in a black ring: 16 over the seating (HWA_DOWN_SEATING,
                  the seven over the trench in the duct's underside) and
                  10 over the walkways (HWA_DOWN_WALK); sprinklers,
                  detectors, speaker grilles and diffusers on a grid
                  (HWA_CEILING_SERVICES).
HWA coves         Charcoal cove ledges under the lower ceiling (COVE_DROP,
                  COVE_D) along the bar-lounge wall, the south wall east of
                  the glass bar, the north room fronts and the west room
                  fronts, each with a hidden light on its glow strip that
                  washes the ceiling.
Lift lobby        The core's lift lobby repeats on the lower floor, its
                  12-wide door facing south onto the stair foot.
Staff route       Service lift (north door) -> west lane -> under the
                  stair -> bar door.
ECLIPSE (club)    Under the portal and east wing, top two thirds (north of
                  the partition at y 80): solid black walls on its HWA and
                  UMBRA sides; open to its north and east facades, whose
                  EclipseGlass has no wall behind it. All black (F15):
                  walls, ceiling and floor; its furniture black leather
                  (ClubLeather) with matte black piping, brass trim and
                  polished black stone tops. Entry is a 2-stage door on the
                  club axis (y 170): the flush door in the bar-lounge wall
                  -> vestibule -> inner door (open flat against the
                  vestibule wall) -> 12-wide lane -> the dance floor. The
                  flush door is a swing door (DoorSwing), hinged at its
                  north jamb on the HWA face: closed, it is flush with that
                  face; one ProximityPrompt at its middle opens it out into
                  the bar lounge (the way out of the club), and it closes
                  again AUTO_CLOSE seconds after the last character leaves.
                  On the HWA face its black leaf (ClubDoor) sits in a thin
                  cool-white LED frame, a small backlit ECLIPSE plaque
                  stands south of it (CLUB_DOOR_PLAQUE), and violet light
                  leaks under it, pulsing with the music: all that shows
                  of the club from HWA. The vestibule holds the coat-check
                  counter with its coats, the security podium, and a lit
                  ECLIPSE wordmark photo wall on its south wall's inside
                  face (PHOTO_WALL) with a floor mark before it.
                  The dance floor IS the room: a sunken pit at -2 (two
                  1-stud risers), x 176-214, y 134-206, its step and floor
                  in polished black stone with lit white nosings on the
                  step edges, a glass rail on the rim with step openings on
                  the axis and at north and south. Leaning ledges with a
                  brass foot rail stand outside the rail's west runs
                  (stopped short of the vestibule's routes) and north runs
                  (stopped clear of C3's ring); the south runs, facing the
                  aisle to the VIP gap, stay plain rails.
                  Overhead floats the halo: two nested dark bronze rings
                  (ClubHalo) on fine steel cables, an outer oval following
                  the pit (HALO_OUTER, 15 x 30) and an inner circle
                  (HALO_INNER, radius 8), both on the pit's centre (195,
                  170), their underside at HALO_Z (13.51), each with a thin
                  white glow line along its inner edge. Each ring is cut
                  into short straight pieces within HALO_SAG of the true
                  curve, with a joint collar about every HALO_SEG. Eight
                  moving heads hang from ring clamps (four at the outer
                  oval's N, S, E and W, four on the inner ring's
                  diagonals), six strobes between them (the outer oval's
                  diagonals, the inner ring's N and S) and four par cans on
                  the outer ring's cable points nearest the pit's ends
                  (WASH_PARS); twelve cables carry the rings. Round the
                  halo, flush under the ceiling, runs the corona: a thin
                  white oval tracing the pit's inscribed oval (CORONA,
                  19 x 36 on the same centre) with 8 lights on hidden
                  carriers (CORONA_LIGHTS, every 45 deg), dimmer than the
                  halo's glow. A haze fills the pit from its floor to the
                  halo and thins past the rim in two rings, glowing in the
                  room's colour; a faint white mist drifts over the rest
                  of the club (not the vestibule). A visible speaker
                  stands at each of the club's seven sound points: four
                  line arrays flown on their own cable pairs at the pit's
                  corners (CLUB_ARRAYS, on the rigging grid CLUB_RIG_GRID),
                  a ceiling pair over the VIP ledge, a wall speaker over
                  the service back-bar, and the DJ's stacks. Nothing in the
                  rig hangs below CLUB_RIG_MIN_Z (twice AVATAR_H) over a
                  walkable floor.
                  The DJ platform (DJ_PLATFORM) runs to the east glass: a
                  black plinth; the console facing the pit, with a white
                  strip and an LED face panel on its pit face, the DJ gear
                  on it (two CDJs, a mixer, a laptop on a stand,
                  headphones, cable runs) and a booth monitor at each end;
                  the DJ behind it with their back to the glass, before an
                  LED wall of white panels (CLUB_LED_WALL); a detailed
                  speaker stack (cabinets, grilles, woofer cones) closing
                  each end so guests cannot walk behind, a blue laser
                  emitter on top of each (CLUB_LASERS), and a haze machine
                  between each stack and the console (CLUB_HAZE).
                  Round the pit, the club's round forms (section 8):
                  high-tops (CLUB_HIGHTOPS) with polished black tops and
                  brass footrings, six with counter stools (three
                  two-tops on the west floor, a four-top at its north end,
                  two two-tops in the south-east corner) and three
                  standing tops in the north band (CLUB_STANDING_TOPS);
                  leaning ledges on the west wall south of the vestibule
                  and on the vestibule's south wall (CLUB_WALL_LEDGES); a
                  drink-ledge ring at standing height round each of
                  columns C2 and C3 (CLUB_COL_RINGS). Low tufted
                  black-leather banquettes (CLUB_BANQUETTES) with a white
                  LED toe line and a low round cocktail table per two
                  seats: three runs on the east glass (south of C2, from
                  C2 to the DJ's south stack, from the north stack to 14
                  short of C3) and a two-seat alcove on the west wall
                  between the vestibule and the back-bar. Along the north
                  glass the sunken sofa lounge (CLUB_LOUNGE), one riser
                  down at -1 with a lit nosing: two U groups of leather
                  sofas with throw cushions round lit coffee tables, open
                  north to the city. Mirror panels fill every second glass
                  bay behind it; thin LED lines on the north glass's
                  mullions and sill chase with the music. Black acoustic
                  panels on the west wall and the partition's north face
                  (CLUB_ACOUSTIC_RUNS). Every high-top, standing top,
                  cocktail and coffee table and the VIP rail tables carry
                  white table pucks (28: a black puck with a violet band
                  and a white diffuser, beside the tea light).
                  Supporting only: the service bar against the bar-lounge
                  wall (SERVICE_BAR) in its plan shape: black, a reeded
                  front over a kick plate, a leather bumper rail, a white
                  LED line and a brass foot rail, an under-bar station
                  (mats, ice well, garnish, glass washer) and a beer tower;
                  seven bar stools on its east side (round leather
                  cushions on swivels, turned posts, footrings); the
                  back-bar with a lit bottle display, glass racks and an
                  ice trough behind a 6-wide staff aisle. The VIP ledge to
                  the south at +1 (x 166-206, y 82-126), railed on its
                  north, west and east edges with a white strip on top of
                  each rail, the one riser at the 6-wide rail gap (x
                  186-192) with a host stand at its east jamb;
                  counter-height rail tables inside the north rail on both
                  sides of the gap (VIP_RAIL_TABLE) with seven stools,
                  looking down at the pit and the DJ; two black U booths
                  side by side (VIP_BOOTH_X 174 and 190), backs on the
                  partition, tufted and lit at their plinths, with bottle
                  service on their tables (a presenter tray, an ice bucket
                  with bottles, sparkler bottles, flutes); the lit
                  champagne wall on the partition behind and above them
                  (VIP_CHAMPAGNE_WALL); a decor restroom door in the
                  partition west of the booths (VIP_RESTROOM_DOOR). This
                  is a club, not a bar.
UMBRA (speakeasy) Bottom third, south of the partition (x 146-237, y 3-80).
                  Dense, after a real speakeasy (DECISIONS U1-U17), teal and
                  gold. Solid walls only at the bar-lounge wall and the
                  partition, both dark Lacquer, the partition with lacquer
                  pilasters (gold capital lines); three gold sconces where
                  neither the library nor the humidor covers the wall; the
                  east and south sides are EclipseGlass with no wall, with
                  sills, blind pockets and blinds on their mullions (I10).
                  Two 6-wide
                  bookcase doors (F17): one in the bar-lounge wall (x 144,
                  y 27-33), so UMBRA can be visited on its own, one in the
                  partition (x 150-156) from ECLIPSE. Each is a walnut
                  bookcase with books on its outside face (HWA, ECLIPSE)
                  and a plain lacquer panel on UMBRA's (the HWA one also
                  carries a lit shelf and a Lever book that swing with
                  it); a swing door
                  (DoorSwing) with one ProximityPrompt, it turns 180 into
                  UMBRA and closes again after AUTO_CLOSE. The 12-wide spine
                  (UMBRA_SPINE) runs along the west wall between them.
                  Ceiling: a lacquered bulkhead round the room
                  (UMBRA_SOFFIT_DROP 2, UMBRA_SOFFIT_W 4) with a gold
                  reveal, lacquer coffer beams on a 12 grid over the
                  seating (UMBRA_COFFERS), the ceiling between them
                  Lacquer with a gold reveal line round each coffer bay
                  (UMBRA_COFFER_FIELD); ten chandeliers
                  (UMBRA_CHANDELIERS: a gold frame, crystal drops, a glow
                  core; bottom +11) over every cluster of three or more
                  seats and every booth table.
                  Seating, 82 seats, organic rather than a grid: nine
                  authored clusters (UMBRA_CLUSTERS), staggered and turned
                  12, 20 or 25 degrees, some chairs pushed or twisted toward
                  a neighbour, about 3 apart: a small round dark-stone table
                  (A7) with a gold rim and big 4 x 4 teal velvet club
                  lounge chairs (CLUB_CHAIR_HALF 2: 0.8 arms, a back below
                  a seated chin), one cluster with a two-seat sofa and its
                  armchairs at the sofa's ends, clear of it; cluster 1's
                  table a square card table with a teal baize
                  (UMBRA_CARD_TABLE); an inlaid rug (teal
                  field, cream band, gold lines and lozenge) under each
                  cluster with a chandelier, walnut boards between. Two
                  banquette runs (UMBRA_BANQUETTES) with small round tables
                  and lounge chairs: on the east glass with a low lacquered
                  back and a gold top line, and along the partition with an
                  upholstered back and a backlit panel over each table's
                  bay. Three U booths on the south glass (UMBRA_BOOTH_X 152,
                  168, 184): low lacquered backs with gold top lines, teal
                  cushions, round tables. The bar against the partition
                  (UMBRA_BAR): dark stone with a gold edge and foot rail,
                  its front and under-bar detailed (C2 to C5), seven teal
                  stools on its south side, a lacquered back-bar with
                  walnut shelves, mirrors (UmbraMirror), dim glow and
                  bottles behind a 10-wide staff aisle. Two potted trees in
                  the glazed south corners (UMBRA_PLANTS). A fringed lamp,
                  a candle and drinks on every table, menus on the booth
                  tables.
                  The extras: a baby grand with its bench, lamp and rug in
                  the foyer inside the HWA bookcase door, outside its swing
                  (UMBRA_PIANO); the library wall with a rolling ladder
                  along the west wall from the parked leaf to the
                  partition (UMBRA_LIBRARY, 1.5 deep, the spine kept at
                  12), the fireplace in its middle with a raised hearth and
                  a mantel (UMBRA_FIREPLACE); the lit glass humidor on the
                  partition by the back-bar (UMBRA_HUMIDOR); a gramophone
                  (UMBRA_GRAMOPHONE); salon art (UMBRA_ART); four wicker
                  ceiling fans (UMBRA_FANS).

7. MATERIALS AND COLOUR (built-in materials only)
-------------------------------------------------
Main floor        Warm stone and oak: pale Limestone / Sandstone, pale Marble
                  or Granite floors, Wood for oak, black Slate / Basalt
                  accents.
Lower floor       HWA: the same family one value darker: black tile
                  (Slate), charcoal concrete, walnut-toned Wood. ECLIPSE:
                  black throughout, a polished black pit, black leather,
                  brass trim, a dark bronze halo, white LED and a violet or
                  deep blue wash (light, not paint).
                  HWA's upholstery is charcoal wool (CharcoalWool), the
                  reading nook's armchairs cognac leather (CognacLeather).
                  UMBRA: dark lacquer, teal velvet and gold (the user's
                  choice, DECISIONS U4), walnut boards.
Structure         Raw board-formed Concrete (columns, stair, deck edges).
Kitchen           Stainless (Metal).
Accent            Brass / copper only (Metal or Foil, warm). Used as thin
                  lines, rings, trims, the wordmark. UMBRA uses its own Gold
                  for all its gold detailing; Brass everywhere else.
Colour            No painted accent colours. Colour comes only from fire,
                  food and plants. The exceptions are UMBRA's teal velvet
                  seating (U4) and HWA lower's small, dim exit signs
                  (ExitGreen, DECISIONS 5c2-2).
Palette (FROZEN since kit lock: changing Kit.Palette or Kit.Finish needs the
user's approval; built-in Material, Color3 RGB):
  Warm stone floor   Limestone      214,204,186  8 x 8 tiles, 0.1 joints, +/-3
  Portal paving      Limestone      200,192,178  8 x 8 tiles, same joints
  Oak                Wood           212,188,152  pale oak
  Walnut (lower)     Wood           104, 74, 52  private rooms, UMBRA floor,
                                                lower HWA seats, bookcases
  Board-formed conc. Concrete       158,153,145  2-stud bands, alternate +/-5
  Black stone        Slate           52, 49, 46
  Brass              Metal          181,146, 88
  Stainless          Metal          176,178,178  kitchen
  Glass              Glass          196,210,214  Transparency 0.75, no shadow
  Facade fins        Metal           92, 84, 74  dark bronze
  Hood               SmoothPlastic   26, 25, 24  matte black
  Lawn               Grass           98,124, 72
  Cabana fabric      Fabric         232,224,208  Transparency 0.15
  Glow (diffusers)   Neon           128,106, 82  recessed only
  Embers             Neon           110, 52, 28  under a dark grate only
  Grate              Metal           40, 38, 36
  Charcoal           Concrete        86, 82, 78  lower HWA walls and ceiling,
                                                HWA coves
  Black              SmoothPlastic   18, 18, 18  ECLIPSE walls, ceiling,
                                                floor, furniture
  Water              Glass           20, 22, 24  Reflectance 0.3, opaque: channels
  Bark               Wood            70, 60, 52  tree stems and branches
  Foliage            LeafyGrass      92,116, 64  portal tree canopies
  Ceramic            SmoothPlastic  236,232,224  plates, bowls
  Beef               Marble         160, 60, 62  food (props)
  Pork               Marble         222,176,164  food (props)
  Greens             SmoothPlastic  110,150, 70  food (props)
  Kimchi             SmoothPlastic  190, 70, 40  food (props)
  Soju glass         Glass           90,150,100  Transparency 0.3, bottles
  Brown glass        Glass          110, 70, 40  Transparency 0.3, bottles
  Oxblood            Fabric          92, 32, 34  unused (U4)
  LED white          Neon           222,228,236  ECLIPSE's LED lines, glow
                                                lines, corona, panels, lenses
  Polished black     Marble          24, 24, 26  Reflectance 0.25: dance pit
  Teal velvet        Fabric          24, 78, 82  UMBRA seating
  Lacquer            SmoothPlastic   22, 24, 30  Reflectance 0.12: UMBRA
                                                walls, furniture frames,
                                                bulkhead, coffers
  Crystal            Glass          240,232,214  Transparency 0.35: UMBRA
                                                chandelier drops
  Gold               Foil           205,168, 92  UMBRA's gold detailing only
  Eclipse glass      Glass           12, 12, 14  Reflectance 0.25,
                                                Transparency 0.5: the tinted
                                                lower facade (ECLIPSE, UMBRA)
  UV violet          Neon           118, 64,232  ECLIPSE only: the door leak,
                                                the wash's violet lenses
  Blue LED           Neon            28, 58,224  ECLIPSE only: the wash's
                                                blue lenses, the laser lenses
  Club leather       Leather         26, 24, 24  ECLIPSE seating only
  Charcoal wool      Fabric          62, 60, 58  HWA lower upholstery
  Cognac leather     Leather         92, 58, 38  the reading nook's armchairs
  Exit green         Neon            40,160, 90  exit signs only, small and dim
Kit.Finish names the entry each piece uses: grill rims Brass; lift lobby
BlackStone with Brass lift doors; lower HWA board-formed Charcoal walls,
Charcoal ceiling, BlackStone 16 x 16 tiles; UMBRA Lacquer walls and ceiling
(UmbraCeiling), Walnut boards; ECLIPSE Black throughout (the pit PolishedBlack);
private rooms Walnut; kitchen wall, counter wall and back upstand Stainless;
light shaft cream Fabric (the palette colour without its transparency, inside
the Glass skin); Upholstery (sofa cushions and backs, banquette cushions,
lounger cushions and backs, lamp shades) the same cream Fabric, opaque.
Lower floor (phase 4): UmbraWall Lacquer; PitFloor PolishedBlack;
ClubFurniture Black (DJ, service bar, VIP booths, coat check, podium);
HwaCove Charcoal; LowerSeat Walnut (lower HWA chairs, stools, seat blocks);
ScreenFrame Walnut and Screen the cabana Fabric (private-room screens);
Bookcase Walnut and BookcaseInside Lacquer (the bookcase doors' outside and
UMBRA faces);
UmbraSeat TealVelvet, UmbraFrame Lacquer, UmbraGold Gold; TintedGlass
EclipseGlass; BarSoju and BarBrown the soju and brown glass without their
transparency (the glass bar's bottles) and BarIce the Crystal colour, opaque
(its ice); Books, the book-spine tones in turn.
ECLIPSE (phase 5c1): ClubDoor Black; ClubRigging and ClubFixture Hood (plates,
heads, strobes, pars, cabinets, lasers, haze machines, DJ gear); ClubMetal Grate
(grilles, fins, plates); ClubCable Stainless; ClubCone Black; ClubLens and
ClubLine LedWhite; ClubUv UvViolet (the door leak; head and par lenses in
violet); ClubBlue BlueLed (the laser lenses; head and par lenses in blue);
ClubPlaque Black; ClubHalo Fin (the halo's dark bronze); ClubSeat ClubLeather;
ClubPiping Hood; ClubTrim Brass; ClubTop PolishedBlack; ClubSteel Stainless;
ClubIce Crystal; ClubAcoustic Hood; ClubMirror Water (a smoked mirror);
ClubLoungeFloor PolishedBlack; ClubThrow the cream Fabric, opaque; ClubBottles
(soju, brown and crystal glass) and Coats, in turn.
HWA lower and UMBRA (phase 5c2): HwaSeat CharcoalWool; HwaPiping Hood; HwaTrim
Brass; HwaJoinery Oak; HwaTop BlackStone; HwaThrow and UmbraThrow the cream
Fabric, opaque; HwaMirror and UmbraMirror Water; SaltBrick Pork; UmbraPiping
Gold; NookLeather CognacLeather; ExitSign ExitGreen; UmbraWicker the Oak
colour in Fabric (the fans' blades); Onggi the Walnut colour in the Ceramic's
SmoothPlastic (a dark brown glaze); Banchan, Sauces and Stew the food tones.
Build code reads all of these from ServerStorage.DalbitBuild.Kit
(Kit.Palette, Kit.Finish).
The context (section 20) reuses Kit.Palette and adds its own finishes in
Context.Finish (ServerStorage.DalbitContext.Context): TowerGlass, SlabEdge,
TaxiBody, SilverGlass, JadeGlass and FrameRed, approved by the user, values
in section 20. Changing them needs the user's approval too.


8. FORM
-------
Orthogonal, on one grid. Curves only for signature elements: the cylindrical
mega-columns and the grill hoods. Furniture is chunky and rectilinear, no thin
spindly legs; HWA lower's Korean modern chairs (DECISIONS 7a) stand on slim
tapered legs with stretchers, and HWA lower stays square. Two exceptions,
each for its own venue: UMBRA (U1, U16), round tables and its seat clusters
turned off the grid (UMBRA_TILT_S/M/L 12, 20, 25 degrees); ECLIPSE
(DECISIONS "ECLIPSE detail" 16), round high-tops, cocktail
tables and stools that echo the halo's rings and the corona overhead, and the
drink-ledge rings round its columns. The rest of the building stays square.


9. LIGHT
--------
Time of day       Fixed golden hour into dusk.
Rule              All architectural light is hidden: coves, wall washers,
                  glowing panels, the light shaft. The only visible fixtures
                  are the grill hoods / pendants and a few small brass lamps;
                  in HWA lower also the floor lamp and the picture light by
                  the UMBRA door (its downlights are recessed, hidden); in
                  UMBRA only, its chandeliers, sconces, fringed lamps and
                  fireplace (U2);
                  in ECLIPSE only, its light rig and table pucks. One warm
                  colour temperature everywhere except inside ECLIPSE
                  (below).
Mood by zone      Main floor bright and open; lower floor dark and intimate;
                  club and speakeasy dimmest.
Light colour      255,196,140 (about 2800 K) for every light; a seated hood
                  warms to 255,176,112. The one exception is fire: grill
                  ember PointLights and UMBRA's fireplace are 255,156,84.
ECLIPSE           The one zone exception, inside the club only (B3, F14;
                  DECISIONS "ECLIPSE detail" 6, 10b, 14, 15, 17): a colour
                  wash driven by the music, one saturated colour at a time,
                  violet (Kit.LightColorUv) or deep blue
                  (Kit.LightColorBlue), changing every 16 bars at most (a
                  crossfade) and cutting on each drop; and fixed white
                  (Kit.LightColorLed) for the halo, the corona and the
                  table pucks, a constant moon over a changing room. The
                  haze glows in the wash's colour (self-lit, no light
                  instances), breathing with the set's swell (the raw
                  level smoothed twice over HALO_SWELL_TAU, mapped over
                  HALO_LEVEL_LO..HI, the swell's own p5..p95), lifted by
                  HAZE_WASH_BURST on a burst; the mist is a steady faint
                  white. At rest the eight moving heads (ClubHead
                  SpotLights, shadowed: the user's choice) open wide and
                  dim (WASH_ANGLE, WASH_LEVEL, their light dying out at the
                  pit floor), rimming heads and shoulders from above in
                  the room's colour, two hot lenses walking round the
                  halo; the four par cans (ClubPar, no shadows) add a soft
                  rim. In the set's louder passages (the swell over
                  HEAD_BEAM_SWELL) the heads show soft visible shafts. On
                  a burst (a drop, or a peak by CLUB_BURST_*, about five a
                  minute) they narrow to their ClubHead cone, their pools
                  and the VIP sweep show, and the shafts flare to full;
                  every shaft ends a standing head plus LASER_HEAD_CLEAR
                  over the floor it aims at. On a drop the heads flash
                  white where they point and the six strobes (ClubStrobe,
                  no shadows) flash straight down; flashes come at most
                  FLASH_MAX_RATE (3) a second, the user's cap. The two
                  lasers on the DJ stacks fan 7 blue Beam lines each: dark
                  between bursts, full through a burst, fading over
                  LASER_FADE; every beam tilts upward, stays at or above
                  LASER_MIN_Z (a head standing on a counter on the VIP
                  ledge, plus LASER_HEAD_CLEAR) along its whole length and
                  ends where it hits (the user's rule, DECISIONS
                  "ECLIPSE detail" 10b). The halo's glow lines and the
                  corona are lit parts that breathe with the swell (from
                  HALO_GLOW_MIN of full; the corona at CORONA_GLOW of the
                  halo's glow), the corona over 8 Corona SurfaceLights
                  facing down (Range 16, shadowed: the user's choice).
                  Each table puck holds unshadowed white lights whose
                  range stops short of the floor (PUCK_REACH): the top,
                  glasses and hands, faces faintly. The LED wall and the
                  console's LED face sit low (LED_BASE) and rise to
                  LED_PEAK only on peaks. Small white LED lights without
                  shadows: the VIP rail strips, the service bar's and
                  back-bar's lines, the banquette toes, the coffee tables'
                  under-glow, the champagne wall and the photo wall; lit
                  parts only: the pit and lounge nosings, the north
                  glass's lines and the flush door's frame. ClubRig drives
                  the rig on each client from the club's set (section 13).
                  The flush door keeps the club unseen from HWA: its LED
                  frame, its plaque and the violet leak under it are all
                  that shows there.
Neon              The only self-lit material. Use it only recessed and at low
                  value (Glow and Embers in section 7); real illumination
                  comes from SurfaceLight / SpotLight / PointLight. The
                  exceptions are ECLIPSE's exposed LED (the halo's glow
                  lines, the corona, its LED lines, panels, lenses and
                  pucks) and UMBRA's chandelier cores.
Fixtures          Every light is built by Kit.light from its fixture type's
                  Kit.Light entry (class, brightness, range, angle, face,
                  shadows): grill hoods (HoodLight SpotLight 3 / 16 / 60 deg)
                  and embers (EmberLight PointLight 1.2 / 8, fire colour) on
                  every grill table; oak-raft downlights (0.3 / 25); the
                  portal soffit lines; the lift-lobby ceilings; the light
                  shaft; the kitchen trough hood and butcher case; the
                  wordmark washers; table lamps (main lounge, bar lounge,
                  UMBRA); the HWA coves; the back-bars; the communal trench;
                  HWA lower's hidden downlights (HwaDown SurfaceLight 1 / 20
                  / 60 deg over the seating, shadowed; HwaWalkDown 0.5, no
                  shadows, over the walkways), its lit cases and the
                  picture light (PictureLight); UMBRA's chandeliers,
                  sconces, banquette panels, humidor and fireplace
                  (Fireplace PointLight 1.2 / 10, fire colour, shadowed);
                  ECLIPSE's rig, pars, corona, pucks, rail strips and LED
                  edges. 312 lights, 212 of them
                  casting shadows; small accent lights (a few
                  studs of range, or behind fabric) cast none. A part with
                  a light inside it casts no shadow (lamp shades,
                  chandelier cores), or it would box the light in.
Lighting          FROZEN since kit lock: changing any value below needs the
(Lighting         user's approval. LightingStyle Realistic (local lights
service)          cast shadows), PrioritizeLightingQuality on. ClockTime 17.65 with
                  GeographicLatitude 37.5 (Seoul): sun ~5 deg up, 14 deg south of west, grazing
                  the south facade. In Roblox the dusk sun swings toward +Z
                  (plan south) as latitude rises above ~23.4, so latitude is
                  the knob for sun azimuth. Brightness 2.2, Exposure -0.3,
                  Ambient 37,34,32, OutdoorAmbient 120,106,98,
                  ColorShift_Top 255,206,160, EnvironmentDiffuseScale 1,
                  EnvironmentSpecularScale 0.6, GlobalShadows on.
                  Atmosphere: Density 0.35, Offset 0.2, Color 250,180,120,
                  Decay 230,140,80, Glare 0.6, Haze 2.6. Sky: default
                  skybox (its moon kept), StarCount 0. Bloom: Intensity 0.5, Size 24,
                  Threshold 1.8. SunRays: Intensity 0.05, Spread 0.5.
                  ColorCorrection: Saturation -0.1, Contrast 0.05, Tint
                  255,248,240. No DepthOfField.


10. GREENERY
------------
Lush in the wind portal (lawn, planters, trees). Indoors, one quiet gesture
per space at most: in HWA lower, small planters at the light shaft's base,
the A1 pocket and the nook screen (HWA_PLANTERS) and the nook's plant group;
in UMBRA, two potted trees.


11. HERO OBJECT: THE GRILL TABLE
--------------------------------
Main floor        12 x 6 dark stone top (Basalt / Slate), one central grill,
                  seats 6 (three per long side). Indoors a matte black
                  cylindrical hood with a brass ring hangs from the oak raft;
                  it is also the table's pendant light.
Portal            Same table, long axis north-south, with a freestanding
                  horizontal vent along its axis instead of a hood.
Lower floor       Private-room and open-floor tables are 8 x 5 and seat 4.
                  The soban on west room 2's platform is a low table with a
                  grill, its top's underside SOBAN_Z above the platform,
                  with four floor cushions round it (A16).
Heights           Fitted to a seated R15 (render_plan.py): seat top +1.2 (feet
                  on the floor), table top +2.6 with a 0.5 slab (the lap /
                  lower chest; the underside clears the knees), hood +8.2 to
                  +12.2, diameter 4.8 (4-seat 4.0). Terrace vent underside
                  +3.0 (0.4 above the table top), 0.5 thick: 0.4 of matte
                  black over a 0.1 brass line (Kit.Detail.VENT_BRASS), top
                  +3.5. Chair backs stop level with the table top.
Behaviour         Every grill table responds (SeatResponse) while any Seat
                  in its model is occupied, chairs and banquette Seats
                  alike: the indoor hood lowers 0.8 and its light, where it
                  has one, warms; the portal vent rises 0.3 (VENT_RISE), so
                  its top (+3.8) stays 0.17 below a seated chin.


12. FURNITURE
-------------
Main floor: oak chairs, built-in oak banquettes, dark-stone standing tables
in the hall. Lower floor: in HWA Korean modern chairs (walnut frames, slim
tapered legs with stretchers, charcoal wool seats and backs with piping),
detailed grill tables and hoods, square stools with backs at the glass bar
and the communal counter, club lounge chairs round legged low tables, the
nook's cognac wing chairs and bench, the soban and floor cushions, and in
the rooms sideboards, byeongpung and coat racks; in UMBRA big teal velvet
club lounge chairs (4 x 4) and a sofa round small round A7 tables, the card
table, teal banquettes, U booths and bar stools, lacquer frames, gold trims;
in ECLIPSE black leather (ClubLeather) with matte
black piping, brass trim and polished black stone tops: round bar stools (a
welted cushion on a swivel, a turned post, a footring, a disc base on sabots),
square counter stools (splayed tapered legs on sabots, a brass front
stretcher), round high-tops on turned pedestals with brass footrings, leaning
ledges and column rings with brass foot rails, low tufted banquettes and
sunken-lounge sofas with throw cushions and lit toes, round cocktail tables
and lit coffee tables, U booths with tufted backs and lit plinths,
counter-height rail tables, the service bar's reeded front and under-bar kit,
and a white table puck on every bar-height and lounge table. ECLIPSE's
families are parametric constructors (section 17) that the later fit-out
phases reuse. Lounge: low cream-upholstered sofas on oak. Portal cabanas: oak
frames with cream fabric that sways in the wind. Portal ends: oak loungers
with cream cushions, long dark-stone benches.


13. MOTION
----------
Always slow and small: facade fins drift with the sun, cabana fabric sways,
hoods and vents respond to seating, air taxis glide on fixed routes, and on
the lower floor fans turn, potted trees sway, the fire flickers and stone
pots steam.
Air taxis         8 craft on 3 fixed closed routes (ContextPlan.ROUTES:
                  north 3 craft, east 3, south 2 below the datum), each a
                  Catmull-Rom loop through its route's waypoints at the
                  route's constant speed, 45-55 studs/s (laps of 24-43 s,
                  printed by context_plan.py). A craft points along its
                  path, banks gently in turns and bobs slowly (bank and
                  bob values in ContextPlan.TAXI). TaxiMotion, a Script
                  with RunContext Client inside the Taxis model, moves the
                  craft on each client and places them by
                  workspace:GetServerTimeNow(), so every player sees the
                  same sky. The server's craft stay parked at their
                  routes' waypoints, so nothing replicates and the
                  snapshot stays stable. Section 20.
Ambient           The shared client motion script (DECISIONS 5c2-2):
                  Ambient, a Script with RunContext Client that
                  Build.motion clones once into the Building's root with
                  every Kit.Motion value as an attribute, read live (so
                  they can be tuned in Play). Constructors tag the moving
                  pieces with CollectionService tags (Kit.Motion's
                  FlickerTag, FanTag, SwayTag, SteamTag); the script
                  follows them as they stream in and out and moves only
                  those within Range (120) of the camera, putting the rest
                  back at rest. UMBRA's wicker fans turn (FanSpeed, one
                  turn in 8 s) about their Pivot attribute; tree canopies
                  tagged by Fitout.tree's spec.sway (UMBRA's potted trees,
                  the HWA planters) lean SwayAngle 2 deg either way over
                  SwayPeriod 7 s; the fireplace's light and ember bed
                  flicker together down to FlickerMin of their rest value;
                  each dolsot's steam ParticleEmitter (the default
                  texture) runs with the Steam values. A piece's plan
                  position sets its phase. The server's pieces stay at
                  rest, so nothing replicates and the snapshot stays
                  stable. Phase 5c3 extends it; ClubRig stays separate.
ECLIPSE           The one exception to slow and small, inside the club
                  only. ClubRig, a Script with RunContext Client in the
                  Eclipse zone's Rig model, moves and lights the rig on each
                  client from the club's set (an AudioAnalyzer off its
                  AudioPlayer, before distance and muffling): the heads
                  scan with speed and spread following the set's energy
                  (smoothed over MOTION_SMOOTH), easing toward their
                  targets under their speed caps, and flash where they
                  point on a drop; the two heads nearest the VIP ledge
                  sweep it in turn; the wash changes colour on phrases and
                  drops; the beams, the lasers and the haze follow the
                  swell and the bursts; the LED walls, the halo's glow, the
                  corona, the north glass's lines and the door leak follow
                  the level. The haze puffs drift and turn slowly; the mist
                  drifts the same way, steady. The clock runs on frame time
                  and drifts toward workspace:GetServerTimeNow(), so every
                  player sees about the same show. The rig's Cue attribute
                  (Music, Scan, Strobe, Hold, Off) is phase 6's hook for DJ
                  and staff control. Parts are anchored and move by CFrame
                  from the rest pose the server keeps, so nothing
                  replicates and the snapshot stays stable.


14. SOUND
---------
Zoned: muffled hum in the lift lobby; water and the DJ in the entrance hall;
sizzle and quiet music in the dining zones; wind and leaves in the portal;
deeper, slower music and bar sounds on the lower floor; the club's set behind
its doors; low and close in the speakeasy.
Systems.Sound builds it (Building/Sound) with the Audio API from Kit.Sound:
Roblox audio-library assets only (licensed partner audio, no uploads), each
with its library name and why it is used. Per zone (Kit.Sound.Zones) a hidden
carrier at ear height (SOUND_Z) at each of its plan points carries an
AudioEmitter (rolling off by the zone's mode between its near and far), and
one looping AudioPlayer per sound is wired to every emitter of its zone, so
they play in step. The hall DJ fades evenly (Linear) across the main floor's
interior; the club has seven speakers (the DJ, the dance floor's corners, the
VIP ledge, the service bar) and sounds within about 4 dB anywhere in it. SoundService: AcousticSimulationEnabled on (walls and
floors muffle), DefaultListenerLocation Camera. The club's set runs through an
AudioFader and a low-pass AudioFilter that ClubMuffle sets on each client:
open inside ECLIPSE and its vestibule; outside it, 2500 Hz at 0.8 with the
flush door open and 400 Hz at 0.35 with it closed (DoorSwing publishes the
door's Open attribute). Just outside the closed door the set is about 33 dB
under the dance floor and low-passed; the acoustic simulation alone gives
about 0 dB there at any door thickness (DECISIONS LS8). The music was picked by length, library and
title; the user's Play review is the audition.


ECLIPSE LIFE (phase 6e)
Runtime scripts, not building geometry: Rojo maps them and Build.building
does not build them, so the Building snapshot is unchanged.
  ServerScriptService.DalbitClub   ClubLife (Script): reads Kit and Plan,
        publishes the client values, spawns and runs the NPCs. ClubLooks
        (ModuleScript): the 13 looks, HumanoidDescription and restPose.
  ReplicatedStorage.DalbitClub     ClubShake (camera shake, Hina's drop
        hands-up) and DanceHud (dance button, move picker, DANCE random
        mode, SPEED and SHAKE sliders): Scripts with RunContext Client.
  ReplicatedStorage.ClubLife       Configuration of attributes ClubLife sets:
        one per Kit.ClubLife.Client entry, ClubMin/ClubMax (the club box,
        vestibule included) and VestibuleMin/VestibuleMax (in the club =
        inside the first, outside the second), PitCenter, PitRadii (the
        pit's half-size with its step, so the shake's full strength covers
        the step ring) and Anim_<Name> per animation (the user's uploads).
  ServerStorage.DalbitAnims        the 13 KeyframeSequences Rojo maps from
        studio/anim/out (generated by studio/anim/build_anims.py): the
        source to re-publish an animation; nothing reads them in Play.
  Workspace.DalbitCrowd            the 12 dancers and Hina (outside the
        Building), scaled 1.2x, no name tags. Dancers cycle between the pit
        and any free Seat in ECLIPSE (dance 2-4 min, sit 1-2 min); while
        dancing they drift between free pit spots facing the DJ, solid and
        pushable (3x their material density), easing back to their spot.
        Walkers step round a player ahead; a blocked walker re-plans, then
        picks another seat or spot; past WalkTimeout it is set onto its
        goal (the last resort). Hina rotates her DJ loops and reactions at
        the console.
  Player dancing   DanceHud plays the picked move on the player's own
        character (it replicates); walking and jumping keep it playing.
        Every chip toggles: tapping the playing move (or DANCE) stops it,
        and so do sitting, leaving the club or respawning. DANCE plays random moves,
        changing as often as the NPCs do. The SHAKE slider (0x-2x, the
        player attribute ClubShakeScale) scales the camera shake.
  Rig signal   ClubRig sets client-local attributes on the Rig model: Swell
        (0..1), Beat (0..1 bass envelope), Burst (boolean) and Drop (+1 per
        drop); ClubShake reads them. The shake is club-only (not the
        vestibule), strongest in the pit.
  Values       Kit.ClubLife holds every tunable (animation ids, timings,
        physics, shake, slider range) with its reason; geometry comes from
        Plan. NPC animation is played on the server except Hina's drop
        hands-up (client-side).


15. UI AND BRAND
----------------
UI is minimal and editorial: off-white and charcoal panels, thin brass rules,
clean sans-serif with a Korean typeface for headings, food-photograph item
cards. The brand is a discreet brass wordmark, "달빛 DALBIT" (Korean +
Latin), at the core door and on the host desk (brass text on a dark-stone
plate) and on the mega-deck band facing the city. It is the house's only sign.
The venues' names stay quiet: ECLIPSE shows its name on a small backlit plaque
beside its flush door and on the lit wordmark photo wall in its vestibule
(DECISIONS "ECLIPSE detail" 9b). HWA lower has the brass "화 HWA" floor inlay
at the stair foot, its exit signs and a staff-only sign (section 6). A floor
zone-name inlay reads upright along the main direction people arrive from
(the user, DECISIONS 5c2-7). Phase 5c3 adds the other subtle signs
(restrooms, stairs and floors; nothing for UMBRA).
No middle dot (U+00B7) anywhere in the game: no sign, label, UI text or
script string uses it (the user, 2026-10-29). Separate words with a space or
a line break instead.


16. SKYLINE (2100)
------------------
A ring of 10 signature megatalls in 11 slots at eye level, each one
developer's masterpiece with an Asian influence: original designs that take
cues from real towers and are not replicas of them. Quiet future (section
1): parts and built-in materials, no neon, no holograms. Lit floors, green
floors, sky bridges and sparse air taxis (section 13) fade into the
golden-hour haze. Every value is in studio/context/context_plan.py (TOWERS,
DESIGNS, TIERS, OWN, TAXI_ROUTES, TAXI, and DETAIL for the constructors' own
sizes), exported as ContextPlan; the build is section 20.
Scale             Inferred, as no scale was set: an R15 is ~5.5 studs
                  ~1.65 m, so 1 stud ~0.3 m (the 240 plate is 72 m, a
                  20-stud floor 6 m). With the junction ~600 m up, the
                  unseen ground is at z -2000 (GROUND_Z); every tower rises
                  from there.
Haze              Measured under the frozen Atmosphere (camera-only
                  captures from the south looking north at the building,
                  docs/context-captures/00a-00d): massing reads at about
                  half contrast 280 studs from the facade, is a faint ghost
                  at 680 and nearly gone at 1,380, and barely thins with
                  altitude; the fog reads grey-teal. The tiers follow it:
                  reads within ~500, ghost by ~1,000, gone by ~1,400
                  (FADE_READ, FADE_GHOST, FADE_GONE).
Sun corridor      Bearing 256 deg (14 deg south of west), 5 deg up, kept
                  clear of every tower (a context_plan.py check), so the
                  low sun keeps grazing the south facade and sets in a gap
                  seen from the west glass.
Tiers             Near (about 300-500 from the plate): fins, mullions, a
                  slab edge per floor, spandrels, lit floors with people.
                  Mid (about 600-800): the same with fewer lit floors and
                  no people. Far (about 900-1,000), framed in the portal
                  axis gaps: massing, setbacks, crowns, fins and bands.
                  Fine detail only in each tier's detail range (TIERS).
Towers (slot, tier: name, the house and its cue)
  NW, near        Hanji Lantern (a Korean craft-paper house; Lotte World
                  Tower): a chamfered square in SilverGlass whose faces
                  step in at three paper-fold creases and lean between
                  them, brass seams; a square lantern crown with a faint
                  lit core and a brass cap.
  NE-a, NE-b,     Dancheong Frame Twins (an engineering house; Parc One):
  near            glass boxes inside an exposed FrameRed frame of corner
                  columns that step in at each belt truss, gongpo bracket
                  clusters at the belt corners, the column tops joined by
                  a red ring beam with an eave lip; two junction floors
                  and two red-trussed sky bridges between the twins.
  E, near         Jade Pagoda (a southern trading house; Taipei 101): a
                  JadeGlass podium, then six tiers that diminish and turn
                  0 / 45 deg in turn, each flaring up to a bronze eave
                  with upturned corners; a short brass finial.
  SE, near        Dragon Garden (a green conglomerate; Shanghai Tower):
                  floor plates twisting +60 deg up to a mid-height
                  sky-garden knot and back above it, open garden floors
                  with lawn and trees, an open twisted crown frame.
  SW, near        Lotus Star (a Kuala Lumpur house; Petronas): one
                  octagram tower with three setbacks and stainless fins at
                  the star points, a sixteen-pointed plan in its upper
                  third, lotus petals round a low stepped cap, no spire.
  ESE-mid         Bamboo Prism (a bank; Bank of China): four triangular
                  culms ending at different heights with slanted culm-cut
                  tops, pale oak node rings standing proud.
  WNW-mid         Ink Stone (a stone-and-ink house; Ping An, CTF):
                  limestone piers standing off the glass on bronze ties,
                  leaning and ending at different heights like brush
                  strokes; an inkstone cap with a carved well.
  WSW-mid         Garden Breaks (a Singapore green developer; CapitaSpring,
                  Bosco Verticale): bronze louvres; three sky-forest breaks,
                  each opening another face; a crown forest.
  N-far           Sky Park (a resort house; Marina Bay Sands): two slabs of
                  different heights with their own crowns, joined by a
                  garden bridge of six planted rice terraces with water
                  channels.
  S-far           Horizon Conservatory (a Chongqing-style group; Raffles
                  City Chongqing): three towers of different heights with
                  their own crowns, joined by a square conservatory ring
                  with a lit ceiling and roof planting.
Far features      Set low in their towers so the portal views read them
                  inside the haze (at the towers' tops the slant range is
                  past FADE_GONE): the Sky Park terraces at about z 451-500,
                  the conservatory ring at about z 360-436 (DESIGNS).
Lit floors        Kit.Glow window panels of random length behind the fins
                  on about a fifth to a quarter of the floors in the detail
                  range (TIERS lit), with dark people silhouettes on the
                  near tier and Dalbit's own tower. No Light instances.
Own tower         Dalbit's host tower continues the plate's 240 x 240 from
                  the ground (GROUND_Z) to the deck bottom and from the
                  deck top to +2000 (OWN.top: the ~1,200 m megatall of
                  section 1), with a crown frame and a mast. Its faces sit
                  Plan.GLASS_IN inside the plate edge, so the mega-deck
                  bands read as projecting transfer slabs. Dark
                  TowerGlass, the junction's fins (Plan.FIN_STEP), corner
                  piers, and within +/-FADE_GONE a slab edge every floor
                  (Plan Z_MAIN - Z_LOWER) and lit floors with people. The
                  sky junction repeats OWN.junction_gap (600) above the
                  deck top and below the deck bottom: decks, the eight
                  ring columns, an inner glass room with a lit ceiling,
                  lawn and trees. It meets the deck bands face to face, as
                  its own model outside Workspace.Dalbit.


17. BUILD WORKFLOW
------------------
1. First build is a vertical slice at final scale: one mega-column, sections
   of mega-deck above and below, a strip of fins and glass, one oak raft with
   two hooded grill tables, a piece of the portal with one cabana, lighting
   set to golden hour. Judge structure, materials and light together before
   building the rest.
2. Layout changes go through plans/render_plan.py first: update it, rerun the
   clearance check, re-render the sheet, then build.
3. Keep this README current.
4. Everything is built by the kit in ServerStorage.DalbitBuild, mirrored
   byte-for-byte in studio/build/:
     Plan       generated from render_plan.py by plans/export_luau.py; never
                edited by hand. Layout: positions, footprints, heights, door
                sizes, wall thicknesses, fin angle, spawns, rails, and the
                walkability TARGETS and ARRIVAL points.
     Kit        plan -> world mapping (Kit.world, Kit.yaw), Kit.SLICE,
                Kit.Palette and Kit.Finish (section 7), light colours and
                Kit.Light (9), Kit.Motion (13), Kit.Sound (14),
                Kit.Detail (every finish dimension, timing and seed, one
                entry each; derived entries such as VENT_BRASS and
                FRONT_SET computed from others), part helpers (box, boxAt,
                cylinder, segment, subtract, light, folder, chunk).
     Snapshot   one sorted line per part, light and audio instance, with a
                checksum: proves two builds identical (docs/TOOLING.md).
     Build      Build.building(root) builds, in order: the shell plus the
                slice's interior, one folder per system in Build.SYSTEMS
                (Build.system(root, name) builds one); the fit-out, one zone
                folder inside its system's folder per entry {system, zone}
                in Build.ZONES (Build.zone(root, system, name) builds one
                without rebuilding its system; two zones are named Dining);
                the props, a Props folder inside the zone's folder per entry
                in Build.PROPS (Build.props(root, system, name)); last, the
                Ambient motion script (Build.motion(root)).
                Build.slice(root) still builds the vertical slice (the
                regression gate). Both read Plan + Kit alone, through
                parametric constructors:
       Structure  slab, megaDeck (one edge, the slice), deck (bodies with
                  their own tops, edge bands along x or y), megaColumn,
                  cruciform (bands, brass rings)
       Facade     facadeBays (glass, sill, head, mullions, fins; a square
                  corner post owned by one facade, the other's glass, sill
                  and head stopping on it; fins abutting their mullions;
                  glass-only option) from bayRuns (its runs, pure), with
                  mainLines and lowerLines (the facade lines), glassLine
                  (any openings, jambs, head, transom, parked panels, both
                  ends, stacked panels), portalEnd (balustrade + invisible
                  wall, either end), balustrade (shoe + glass on a straight
                  run), balustradeRun (shoe + glass through corner points,
                  Kit.run; balustradeRuns, pure)
       Surfaces   tileField (any grid; holes), boards, sheet, lawn, minus
       Walls      wall (openings, hidden doors that read as wall and can be
                  walked through, optional board bands), bands, door
                  (swung, pocket or closed leaves), park (a leaf turned
                  about its hinge), swing (a working swing door: built
                  parked open, its attributes, one ProximityPrompt and the
                  DoorSwing script)
       Core       floor (outer walls with doors, lift lobby, lift doors,
                  lobby floor and ceiling; one floor per call)
       Stair      stair (flights, landing, sloped waist, glass guards, void
                  balustrade, light shaft); guardRuns and voidRailPoints
                  (the guards' and the void balustrade's runs, pure)
       Raft       raft (with cut-outs round columns: fascia, recessed
                  brass line, hangers moved clear), raftLights (downlight
                  carriers round the cut-outs), soffit, soffitLights
       Furniture  chair, stool (post, block, bar or counter, with back,
                  footring, swivel and joinery options), booster, highTop
                  (A7 top, spider, turned pedestal, footring, its stools),
                  grillTable (12 x 6 or 8 x 5, hood or vent, a hood on a
                  rod from a ceiling (zRaft), seating response, chair
                  finish, each long side chairs, none or a caller's seat
                  builder, and the detailed table, chair kind and hood
                  options), tableGeometry (shared with the table
                  settings), wellTop, seatResponse, cabana; chair kinds
                  "korean" and "korean_arm" (slim tapered legs with
                  stretchers, piping); cushion, footring, turnedPost and
                  discBase shared with the other families
       Fitout     block (recessed kick, panel seams, brass line), wordmark,
                  channel, standingTable, sofa, loungeTable, lamp,
                  banquette and banquetteSeat, tree (seeded, angular,
                  optional foliage), counter, doors, appliance, displayCase,
                  troughHood, trough (planter), lounger, bench; for the
                  lower floor seatBlock (seat blocks, lounge chairs and
                  sofas: arms, back, Seats), booth and boothTable, backBar
                  and backBarLayout, footRail, emberTrench and trenchHole,
                  cove, screen and screenFront, bookcase and
                  bookcaseLayout, place (turns a model built about the
                  origin onto a plan point and yaw), roundTable,
                  chandelier, rug, soffit (bulkhead with reveal), pilaster,
                  sconce, backlitPanel; tufts, cushionRow, pedestal,
                  tableTop (A7 edge band, border and inlay), ledge,
                  ledgeRing, loungeBanquette, counterTable, barCounter,
                  barWorkZ, underBar and underBarLayout; roundTable,
                  loungeTable, booth (A11) and backBar take opts; for HWA
                  lower and UMBRA (phase 5c2) loungeChair (club and wing
                  shapes), sideboard, vitrine and vitrineLayout,
                  wallShelves, wallShelvesLayout and ladder, slatScreen,
                  planter, floorLamp, pictureLight, fireplace, piano,
                  ceilingFan, duct, louvre, downlight, ceilingService,
                  byeongpung, coatRack, platform, soban and sobanGeometry,
                  floorCushion, screenFrontGaps (screenFront with a list
                  of walk-in gaps) and screenLeaves
       Club       ECLIPSE: halo (the nested rings: band pieces, glow
                  lines, joint collars, ring clamps and cables, carrying
                  the heads, strobes and par cans), corona (the white oval
                  in sag-limited pieces and its hidden light carriers),
                  movingHead (with its burst beams), strobe, washPar,
                  hazeBox (a haze or mist emitter box), lineArray,
                  ceilingSpeaker, wallSpeaker, monitor, speakerStack,
                  djGear, ledWall, laser, hazeMachine, pitNosings,
                  doorFace (LED frame, violet leak, plaque), glassLines,
                  lectern (host stand, podium), decorDoor, bottleWall,
                  coatCheck, photoWall, acousticPanels, mirrorPanels,
                  rimLines, beerTower, tablePuck and puckBeside
       Props      tableware, cookware, food, bottles, tumblers, shakers,
                  books, menus, DJ gear, a grill table's setting, and
                  ECLIPSE's bottle service, champagne, spirits, sparklers,
                  flutes, ice buckets, tea lights and jiggers, and the
                  full setting's spoons, chopstick rests, rice bowls,
                  water cups, ssam, sauce trio, meat platter, scissors,
                  call button, napkin and utensil boxes, menu card, table
                  number and dolsot, with onggi, decanters, cigar boxes,
                  cards, chips, a gramophone and frames; every
                  prop a plain block or
                  cylinder, decor (no collision, no touch), no shadow
       SeatResponse  Script template cloned into every grill table: hood
                  drop or vent rise, light warming where a HoodLight
                  exists.
       DoorSwing  Script template cloned into every swing door (the
                  ECLIPSE flush door, both bookcases): swings closed at run
                  start; its prompt opens it; it closes AUTO_CLOSE seconds
                  after the last character within reach has left; the
                  attribute HoldOpen opens it and keeps it open (the
                  pathfinding gate); parts under a "Carry" ObjectValue (the
                  books) move with it; the attribute Open tells whether it is
                  open.
       ClubRig    Script template (RunContext Client) cloned into the
                  Eclipse zone's Rig model (streamed whole, Atomic): the
                  rig's motion and light from the club's set (sections 9,
                  13), the cues on the rig's Cue attribute, its values as
                  attributes Build writes from Kit, and ObjectValues to the
                  set's AudioPlayer (Music) and the door leak (Door).
       ClubMuffle  Script template (RunContext Client) cloned into the
                  club's sound: sets its fader and filter by where the
                  listener is and whether the flush door is open (section
                  14).
       Ambient    Script template (RunContext Client) that
                  Build.motion(root) clones once into the Building's root,
                  last in Build.building, with the Kit.Motion values as
                  its attributes: fans, sway, flicker and steam (section
                  13).
   ECLIPSE's rig values live in Plan and Kit.Detail, each with its reason
   (docs/detail-notes/5c1.md lists them all):
     halo       Plan HALO_OUTER and HALO_INNER, and per ring the fixtures'
                and cables' parametric angles (HALO_*_HEADS, *_STROBES,
                *_CABLES), WASH_PARS; Kit HALO_W, HALO_D, HALO_SEG,
                HALO_SAG, HALO_ARC_STEPS, HALO_COLLAR and HALO_LIFT;
                derived HEAD_HANG, HALO_Z (CLUB_RIG_MIN_Z + HEAD_HANG +
                HALO_LIFT) and HALO_TOP, which Kit asserts stays
                HALO_CEIL_CLEAR under the corona's plane; the swell's
                HALO_LEVEL_LO and HALO_LEVEL_HI (its p5 and p95 over one
                loop of the set), HALO_SWELL_TAU and HALO_GLOW_MIN.
     corona     Plan CORONA (derived from DANCE) and CORONA_LIGHTS; Kit
                CORONA_GLOW (its glow as a fraction of the halo's) and
                Kit.Light.Corona; its pieces GLOW_W wide and DIFFUSER_T
                thick, cut by the halo's HALO_SAG rule.
     bursts     DROP_FAST, DROP_SLOW, DROP_RATIO, DROP_TIME,
                DROP_COOLDOWN; CLUB_BURST_RATIO, CLUB_BURST_SWELL,
                CLUB_BURST_HOLD, CLUB_BURST_COOL.
     wash       WASH_ANGLE, WASH_LEVEL, derived WASH_RANGE, WASH_LENS,
                WASH_CORE_TURN, WASH_CORE_SHARP, WASH_BPM, WASH_BEATS,
                WASH_PHRASE_MIN, WASH_PHRASE_MAX, WASH_FADE_BARS; the head
                beams' BEAM_T, BEAM_GLOW_T, BEAM_GLOW_W, BEAM_CORE_W,
                BEAM_BRIGHTNESS, BEAM_CAP, BEAM_FADE_STEPS, HEAD_BEAM_SOFT,
                HEAD_BEAM_SWELL, derived BEAM_HEAD_CLEAR, BEAM_REF_LEN and
                HEAD_BEAM_EASE; the haze's HAZE_WASH_DENSITY, HAZE_WASH_T,
                HAZE_WASH_BRIGHTNESS, HAZE_WASH_BURST, HAZE_RINGS,
                HAZE_RING_FALL, HAZE_WASH_DRIFT, HAZE_WASH_SPIN,
                HAZE_WASH_FADE, derived HAZE_WASH_LO and HAZE_WASH_HI; the
                mist's HAZE_MIST_DENSITY, HAZE_MIST_T and
                HAZE_MIST_BRIGHTNESS; the pars' PAR_R, PAR_L and
                Kit.Light.ClubPar.
     lasers     Kit LASER_BEAMS, LASER_FAN, LASER_SWEEP, LASER_PERIOD,
                LASER_TILT, LASER_TILT_PERIOD, LASER_WIDTH, LASER_T and
                LASER_HEAD_CLEAR; derived LASER_FADE (MOTION_SMOOTH / 2,
                at least 1 / FLASH_MAX_RATE), LASER_RISE, LASER_MIN_Z
                (VIP_RISE + COUNTER_Z + AVATAR_H + LASER_HEAD_CLEAR) and
                LASER_MAX_REACH (the club box's diagonal).
     pucks      PUCK_R, PUCK_H, PUCK_GAP, PUCK_SET and PUCK_REACH;
                Kit.Light.TablePuck, TablePuckLow and TablePuckUp.
     the rest   Plan CLUB_RIG_MIN_Z (twice AVATAR_H), CLUB_RIG_GRID (the
                rigging grid the line arrays and the VIP speakers stand
                on) and CLUB_ARRAYS; Kit HEAD_* (sizes, speeds, scan, the
                VIP heads), FLASH_MAX_RATE, FLASH_ON, LEVEL_SMOOTH,
                MOTION_SMOOTH, CLOCK_RESYNC, CLUB_PEAK_FALL, CLUB_QUIET,
                LED_BASE, LED_PEAK, LED_KNEE and LED_DIM.
   Lights: every fixture builds its light (Kit.light from Kit.Light); no
   build step leaves one out.
   Build code holds no plan coordinates or finish values: layout changes go
   into render_plan.py (then re-export Plan), finish changes into Kit. Its
   only literals are 0, +/-1, halving and doubling, right-angle yaws, seat
   counts, TURN and UDim2.fromScale(1, 1); yaws that are not right angles
   (UMBRA's turned clusters and chairs) live only in Plan data.
   The lower floor's zones are Lower/Bar, Communal, BarLounge, Rooms,
   HwaOpen, Nook, HwaExtras, HwaDetail, HwaCoves, HwaCeiling, Eclipse and
   Umbra in Build.ZONES, all but HwaDetail, HwaCoves and HwaCeiling with
   props in Build.PROPS.
5. Rebuild: build into a sibling folder from a fresh clone of DalbitBuild
   (require caches modules), compare its snapshot rows (Snapshot.rows) with
   the live Building's and with studio/snapshots/building.sums, move the
   old Building to ServerStorage as a backup before any gate and rename the
   new folder (the builder's standing yes within its brief; it deletes its
   own backup once the phase gate passes). On a mismatch, Snapshot.diff in
   Studio against the backup returns only the changed lines. Snapshots are
   taken at the phase start and end. Recipes in docs/TOOLING.md.
6. Players may climb (binding, the user's rule for every phase): "Please
   don't over engineer anti jump. Let players stand on tables." "This is a
   game, keep it fun. Preventing standing on tables is restrictive." Build no
   anti-climb or anti-jump measures. Barriers go only where the plan needs
   them: the envelope, the edges, and access to rooms and back-of-house (such
   as the kitchen's west upstand). Ask the director before building any
   other restriction.
7. The context (sections 16, 20) is built by its own kit,
   ServerStorage.DalbitContext, mirrored byte-for-byte in studio/context/:
     ContextPlan  generated by studio/context/context_plan.py; never edited
                  by hand. Context values (tower slots, designs, tiers, own
                  tower, taxi routes and motion, the constructors' sizes in
                  DETAIL) go into context_plan.py
                  first: run it, keep its checks passing (sun corridor,
                  gap to the plate, taxi clearance to the plate and to
                  every tower's extents), then re-export ContextPlan.luau
                  and push it.
     Context      the constructors and one recipe per design; it reads
                  building values, the plan -> world mapping, Kit.Palette
                  and the part helpers from DalbitBuild's Kit and Plan,
                  read-only, and its own finishes from Context.Finish.
     TaxiMotion   the client motion Script template (section 13).
   Rebuild: Context.build into Workspace.DalbitContext from a fresh clone
   of DalbitContext, its snapshot rows compared with an unparented build
   and with studio/snapshots/context.sums, and Workspace.Dalbit.Building's
   rows unchanged. Recipes in docs/TOOLING.md.
8. Modules reach the place through Rojo: default.project.json at the repo
   root maps the 23 module scripts of ServerStorage.DalbitBuild (20) and
   ServerStorage.DalbitContext (3), this README, the ECLIPSE life scripts
   and ServerStorage.DalbitAnims (section 14) to their mirrors, and nothing
   else (never the building). The director serves it from the main checkout,
   always on, with Two-Way Sync off, so every mirror merged into main writes
   into the place at once; builders work in their own worktrees and go live
   by merging into main. Rojo never deletes an instance it does not map. The README's mirror reaches it through a .server.lua symlink.
   Recipes in docs/TOOLING.md and docs/detail-notes/rojo-setup.md.
9. Structural lock: Kit.structural sets the Kit.STRUCTURAL attribute and
   Locked on the fixed architecture, so the editor can't drag it (scripts
   are unaffected); every new structural piece uses it.
   studio/gates/locks.luau runs with the snapshot gates. A hand edit to
   structure goes back into render_plan.py or the Kit, or a rebuild undoes
   it (docs/TOOLING.md, "Structural lock").


18. CURRENT BUILD: SHELL AND FIT-OUT OF BOTH FLOORS
---------------------------------------------------
Workspace.Dalbit.Building, built by Build.building: the whole 240 x 240 plate,
both floors, fitted out: the main floor, portal and east wing (phase 3) and
the lower floor (phase 4), lit and with sound (phase 5b), with ECLIPSE in full
detail (phase 5c1) and HWA lower and UMBRA in full detail (phase 5c2).
27,364 parts, all anchored, 312 lights (212 casting shadows), 12 audio players
and 35 audio emitters (snapshot 27785 / 107815809, lines / checksum). The cap is 80,000
parts for Dalbit and the context together. studio/snapshots/building.sums
holds its rows
(Snapshot.rows, one per system, zone and Props folder). 4,200 of its parts
are structural and locked (section 17 item 9). Its root also holds Ambient,
the client motion script (section 13). One folder
per system; the fit-out sits in zone folders inside them, props in each zone's
Props folder:
  Structure  Mega-decks below (-12..0, dropped under the dance pit and the
             sunken lounge) and
             above (68..80) with board-formed edge bands and the recessed
             brass line on all four faces; main slab (16.2..19.8) with the
             stair void, a shallow recess under each water channel
             (Slab_ChannelRecess, top 18.7) and bare-slab ledges outside the
             facade glass; eight mega-columns and the cruciform B2, 0..68,
             in 2-stud bands with brass rings.
  Core       Both floors: banded outer walls, the 12-wide core door with
             brass pocket leaves, the lift lobby (dark stone walls, floor and
             ceiling at +14, six pairs of closed brass lift doors), the
             service lift door (west on the main floor, north below) and the
             fire stair door (lobby back wall above, core north face below),
             both closed.
  Stair      The monolithic U-stair with its guards, the void balustrade and
             the light shaft (section 5).
  Envelope   Main-floor facade bays on all six facade runs (glass 20..68,
             fins 0..68 every 6, turned 25 deg toward the west on the south
             face and parallel on the others); the lower floor's glass and
             mullions (0..16) all round, with fins 0..16 under the open
             portal: house Glass in front of HWA's solid walls, EclipseGlass
             (TintedGlass) on the five panes along ECLIPSE and UMBRA
             (LowerNorthPortal, LowerNorthWing, LowerEast, LowerSouthPortal,
             LowerSouthWing; Plan.TINTED_GLASS), the south glass split at
             x 144.
  Main       8 x 8 stone floor (the slice bay's field unchanged plus the rest
             of the interior, its tiles trimmed to the channels), the south
             oak raft and the two slice tables in Furniture (both with the
             seating response and their hood and ember lights), the
             kitchen's east wall (12 high) with its door leaf open flat
             against it. Zones (parts): Hall 59 + Props 8 (host desk and
             wordmarks, DJ, channels with cubes, standing tables; DJ gear,
             menus), Lounge 56, Dining 930 + Props 390 (core-side and north
             rafts, 24 grill tables, the banquette; table settings),
             Kitchen 89 + Props 170 (kitchen raft, counters, cooking line,
             trough hood, island, pass, butcher display, counter wall, back
             upstand, wall shelves; pans, meat, boards, knives, trays,
             bowls, plates, bottles, butcher trays).
  Portal     Glass lines at x 144 and x 200 for the full depth with their
             sliding openings (panels parked); paving (the slice strip's
             field plus the north field); LawnBed, the full lawn with kerbs;
             the slice cabana and terrace grill (with the seating response
             and its ember light); balustrade plus invisible wall at both
             open ends; the oak-slat soffit for the full length. Zones:
             Terrace 160 + Props 90 (five more terrace grills; settings on
             all six), Lawn 58 (two more cabanas), Garden 300 (11 planters
             with trees, 10 loungers, 2 benches).
  EastWing   8 x 8 stone floor (its envelope is the x 200 glass line and the
             facade). Zone: Dining 378 + Props 120 (the wing raft round
             C1-C3, eight grill tables; settings).
  Lower      Floors (HWA BlackStone 16 x 16 tiles, UMBRA Walnut boards,
             ECLIPSE Black; UMBRA's and ECLIPSE's run to the facade
             mullions); the dance pit (riser, step at -1, floor at -2, step
             and floor PolishedBlack, glass rim rail on the step with the
             plan's three openings); the sunken lounge (SunkenLounge: its
             floor at -1 and four risers, the EclipseFloor cut round it);
             the VIP ledge (+1, glass rails outside
             its north, west and east edges, open at x 186-192); perimeter
             walls behind the facade along HWA only (none along ECLIPSE and
             UMBRA, open to their tinted glass); the bar-lounge wall and the
             ECLIPSE/UMBRA partition built in halves, one finish per side,
             ECLIPSE's and UMBRA's halves running on to the mullions; the
             vestibule, with the flush door a swing door (FlushDoorLeaf,
             built parked open flat on the HWA face at x 143.6-144, y
             174-182; DoorSwing closes it at run start) and the inner door
             open flat against the vestibule wall; the two UMBRA door
             openings (their bookcase leaves are in Lower/Umbra); the
             private rooms' walnut walls with their screen openings; the
             glass bar; ceiling skins per zone (UMBRA's, CeilingUmbra, in
             Lacquer). Zones (Snapshot lines, parts and their lights): Bar
             551 + Props 161 (glass-bar counter with its front, under-bar
             and beer tower, stools, back-bar with mirrors; bottles,
             shakers, tongs, tasting flights), Communal 1604 + Props 584
             (counter, ember trench, the duct with its louvres, 42 stools;
             places, the shared spread, meat), BarLounge 973 + Props 77
             (seven groups with lounge chairs and lamps; drinks, candles,
             menus), Rooms 3696 + Props 981 (the private rooms' grill
             tables with hoods and the seating response, Korean chairs,
             kumiko screens, sideboards, byeongpung, coat racks, art, the
             platform with its soban and cushions; full settings), HwaOpen
             518 + Props 172 (the two open-floor tables; settings), Nook
             262 + Props 65 (wing chairs, side table, floor lamp, rug,
             glass case, plant group, bench, picture light, jamb glow
             lines), HwaExtras 473 + Props 409 (the inlay, aging cabinet,
             fridges, slat screens, planters, wall shelving; salt-brick
             cuts, onggi, ceramics, books), HwaDetail 706 (panelling,
             skirting and crown, column cladding, thresholds, door pulls,
             exit and staff signs), HwaCoves 20, HwaCeiling 326 (26
             downlights, the ceiling services), Eclipse 5114 +
             Props 682 (the DJ platform with its gear,
             stacks and monitors; the VIP booths, rail strips, rail
             tables, host stand, restroom door and champagne wall; the
             service bar with its stools, under-bar kit and back-bar; the
             coat check, podium and photo wall; pit and wall ledges,
             column rings, high-tops and standing tops, banquettes and
             cocktail tables, the lounge's sofas and coffee tables, each
             table with its pucks, mirrors, acoustic panels; the door
             face, pit nosings, speakers and haze machines; the Rig model
             with the halo, its heads, strobes and par cans, the corona,
             the Wash model's haze and mist boxes, the line arrays, the
             LED wall and face, the lasers, the north glass's lines and
             ClubRig; bottle service, champagne, bottles, coat-check
             props and tea lights),
             Umbra 3443 + Props 1192 (bulkhead, coffers with their gold
             reveals and the Lacquer ceiling, ten chandeliers, nine
             clusters with rugs and the card table, two banquette runs,
             three booths, the bar, two potted trees, pilasters and three
             sconces, the piano corner, the library with its ladder and
             fireplace, the humidor, the gramophone, art, four fans, the
             sills, blind pockets and blinds, the two bookcase doors with
             DoorSwing, the HWA one with its lit shelf and Lever; bottles,
             drinks, candles, lamps, menus, books).
  Lighting   The south raft's downlight and the portal soffit light lines
             for the full length (three lines).
  Spawn      LobbySpawn: plan (68, 138), facing south.
  Sound      One model per sound zone (Sound_<zone>): its emitter carriers
             (35 in all) with their AudioEmitters, its looping AudioPlayers
             (12) and their Wires; Sound_Eclipse also the fader, the filter
             and ClubMuffle (section 14).
Every grill table (53: 26 indoor on the main floor, 6 terrace, 8 east wing,
10 in the private rooms, the soban and 2 on HWA's open floor) has the seating
response. Three swing doors carry
DoorSwing (the flush door, Bookcase_Hwa, Bookcase_Eclipse); the Eclipse zone's
Rig model carries ClubRig. Every fixture carries its light (section 9). The
shell's lines equal the full-shell build except, from phase 3, the slab
recess, the floor tiles trimmed to the channels and the slice terrace grill's
vent (VENT_Z, VENT_T, VENT_BRASS), and, from phase 4 (each traced): the eight
hidden-door pieces (the bookcase leaves replace them); the pit's four step
pieces and floor in PolishedBlack; UMBRA's walls in Lacquer, the bar-lounge
wall's and partition's ends run on to the mullions; FlushDoorLeaf parked on
the HWA face; PerimeterNorth_Eclipse, PerimeterEast_Eclipse,
PerimeterSouth_Umbra and PerimeterEast_Umbra gone; EclipseFloor and
UmbraFloor run on to the glass; the five tinted lower panes; and, from phase
5c1 (traced): MegaDeckBelow's north strip split round BodyUnderLounge under the
sunken lounge, and EclipseFloor cut round the lounge, and, from phase 5c2
(traced): CeilingUmbra in Lacquer (SmoothPlastic). The shell's lawn chunk is
named LawnBed.
Outside the building: Workspace.README, ServerStorage.DalbitBuild (Plan, Kit,
Snapshot, Build with Structure, Facade, Surfaces, Raft, Furniture, Walls,
Core, Stair, Fitout, Props, Club, SeatResponse, DoorSwing, ClubMuffle,
ClubRig, Ambient), ServerStorage.DalbitContext (ContextPlan, Context,
TaxiMotion) and Workspace.DalbitContext (the context, section 20),
Lighting (Sky,
Atmosphere, Bloom, SunRays, ColorCorrection), SoundService (acoustic
simulation on). ServerStorage also holds the 5c1 backups, deleted under
docs/prompts/10-preview-publish.md after the director's review:
Building_Phase5b (7931 / 259199450), Building_5c1Rig (9276 / 750619669),
Building_5c1Furniture (13286 / 591439003), Building_5c1Waves
(14143 / 649372306), Building_5c1NoWaves (13236 / 717942931),
Building_5c1Corona (13400 / 263282296) and Building_5c1Lasers
(13400 / 263282296).


19. OPEN ITEMS
--------------
- Bloom on ECLIPSE's dark saturated colours: the violet and blue Neon
  lenses and the coloured haze may bloom weakly, or not at all on some
  devices; judge them in the published client.
- Music audition: the five tracks were picked by length, library and title
  (Kit.Sound); the user reviews them in Play and may swap any.
- Console errors: three "Asset type does not match" errors for
  rbxassetid://203785492 in Studio. The id is in no property of the place's
  86,635 instances and in none of its 345 scripts, and the errors start as
  Studio's plugins load: Studio or a plugin, not the place.
- Kit.Detail.CORDLESS_H has no user (Club.lectern uses CORDLESS_R,
  CORDLESS_SHADE_H and CORDLESS_STEM_R); remove it in a later phase.
- facingSide exists twice: Build's local (strict on -90) and Fitout's
  export (mod 360). Build's could call Fitout's with identical output.
- ECLIPSE's cocktail and coffee tables are about 20 and 13 parts, under
  the 40-80 target for tables (small, low pieces); more detail on request.
- ClubMirror is Water, a smoked mirror; a true silver mirror needs a new
  palette entry (the user's call).
- luau-analyze reports Fitout as "too complex to typecheck" (a
  type-inference limit; it builds and runs).
- Private-room screens glow with their rooms' light; glowing only when a
  room is occupied is phase 6 gameplay.
- The channel water still reads dark: it is opaque reflective Glass, so
  light only adds highlights (grazing lights or a lighter Water colour, a
  palette change, are the options).
- Pathfinding across floors: the stair is exactly 12 wide and the landing
  turn 12 deep, but Roblox's navmesh (4-stud voxels) finds the spawn -> stair
  foot route only for agent radius 5 or less (accepted by the user). NPCs
  that cross floors use radius <= 5; staff routes are handled in gameplay
  (phase 6b).
- Pathfinding on the main floor, the same navmesh limit (accepted by the
  user): the four width-12 hall targets (the DJ front and the three
  standing-table lanes) are found only for agent radius 5 or less, because
  the lanes beside the void are 12.00 built (channel cubes to the void
  balustrade's shoe); the dead-end north-dining aisle at x 136 (6.4 between
  chair backs, closed by the portal glass) only for radius 2.5 or less.
  Avatars walk both.
- Pathfinding on the lower floor: "north private rooms (front)" (74, 198),
  width 12, is found at agent radius 6 (the lane is 13.40 built, stool seat
  190.60 to the room front 204.00).
- UMBRA aisle exception (section 4, U10): 3 between seat groups; NPCs do not
  fit between them, so Play pathfinding to UMBRA's seats uses radius <= 1.5.
- Pathfinding, for the director and the user to accept (phase 5c2's walk
  gate: 271 targets, 13 NoPath, 6 of them the main floor's accepted limits
  above): west room 3's five targets fail at radius 3 and pass at 2, and an
  avatar walks into the room; the navmesh class of G4-2, at the 8-wide gap
  between the room's two tables (room 4's identical gap passes). The two
  targets at ECLIPSE's high-top stools at (156, 113) pass at radius 2.
- The private rooms read very dark in Play: each is lit by its hoods alone
  (no downlights, by design). More light there is a Lighting or Kit.Light
  change, the user's call.
- The dolsot steam uses the default ParticleEmitter texture; the user judges
  it in Play.
- Not yet looked at closely (phase 5c2's step agents asked for these): the
  club lounge chair at 24 parts (HWA bar lounge and UMBRA), the double stiles
  where a panelled field starts above a sideboard or byeongpung, the candle
  flame colour, the salt-brick tone and the 7-high glass cases.
- Deferred nits (the user: finish the core, postpone the nits):
  - pale floor joints: every 0.1 joint of UMBRA's boards and the lower HWA
    tiles shows the pale deck beneath (a crack of light in capture 21); the
    fix, dark underlay sheets, is written and approved in
    docs/patches/lower-floor-underlay.md; the bright thin line on the
    slate floor in front of north room 1's screen front is taken as one;
  - a seated avatar's hands and forearms sink slightly into the 0.8 lounge
    chair arms (the user's choice, G4-3); a phase 6 seat animation could
    rest the hands on the arm tops;
  - columns C1 and C3 read pale in the fog (not re-checked under the darker
    Lighting);
  - transparent props on the VIP tables may vanish behind the glass rail
    (Roblox draws no transparent part behind Glass).
- Context performance (phase 7): the context's 8,911 parts cost +1.6-2.0 ms
  of RenderCPU per frame in Studio Play (hall view 6.63 against 4.66 ms
  without it, portal north 6.24 against 4.65; RenderGPUFrameTime reads 0 in
  Studio, and the frame is capped at 33.3 ms). Phase 7 adds the client LOD
  switch that hides the "_Detail" models at a distance (section 20);
  StreamingMesh imposters are an option.
- Ordering flow and staff roleplay mechanics are not designed yet.
- ECLIPSE life (phase 6e, docs/detail-notes/6e.md): the dancers' push
  (Kit.ClubLife.NpcHeft 3) is the user's to judge in Play; ClubRig's
  SpectrumEnabled costs client CPU (watch it in the live F9 check); the
  dance's stop on sitting is checked by reading only; DJ control by
  players and Hina yielding the decks are a later phase.


20. CURRENT BUILD: CONTEXT
--------------------------
Workspace.DalbitContext, built by Context.build from the kit in
ServerStorage.DalbitContext: the skyline, Dalbit's own tower and the air
taxis (sections 13, 16). 8,930 parts, no lights (snapshot 8,930 lines,
checksum 717132973; its rows in studio/snapshots/context.sums): Skyline 7,281,
OwnTower 1,513, Taxis 136 (8 craft of 17 parts). The skyline's and the own tower's
8,794 parts are structural and locked (section 17 item 9); the taxis are not.
  Skyline    A Folder with one Persistent model per slot (NW, NE-a with
             both sky bridges, NE-b, E, SE, SW, N-far, S-far, ESE-mid,
             WNW-mid, WSW-mid), each built by its design's recipe
             (Context.designs) into chunk models (<slot>_Shaft,
             <slot>_Crown and so on).
  OwnTower   A Persistent model: the Base, Below, JunctionBelow, Above,
             JunctionAbove, Top and Crown chunks.
  Taxis      A Persistent model: the craft (Taxi<route>_<slot>, each a
             Persistent model with the attributes Route and Slot), the
             Routes folder (Route1-Route3, each with the attributes Speed,
             Craft and its world waypoints P01..Pn), the motion values
             bank_max, bank_gain, bob and bob_rate as attributes on the
             model (from ContextPlan.TAXI), and the TaxiMotion clone
             (Enabled, RunContext Client).
Streaming    Workspace.StreamingEnabled is on. Every context model is
             Persistent (ModelStreamingMode), so it streams to every
             client whatever its distance (Play check: the client holds
             every context part).
LOD          The fine-detail families (mullions, spandrels, lit panels,
             people) sit in "_Detail" chunk models beside each tower's and
             each own-tower segment's other chunks, so a client LOD switch
             can hide them (phase 7, section 19).
Parts        Every part anchored, decor (no collision, no touch), no
             shadow.
Kit          ServerStorage.DalbitContext, mirrored byte-for-byte in
             studio/context/ (section 17, item 7): ContextPlan (generated),
             Context (constructors: segment, junction, crown, mast, bridge,
             stack, garden, tower, ownTower, skyline, taxi, taxis, build,
             and the design recipes) and TaxiMotion (Script template,
             RunContext Client, disabled; Context captures it when the
             module loads).
Finishes     Context.Finish, approved by the user (2026-10-28); everything
             else reuses Kit.Palette (Glow, Fin, Brass, Concrete, Stone,
             Stainless, Oak, Lawn, Foliage, Bark, Water, Hood and others):
  TowerGlass   Glass          74, 76, 78  Reflectance 0.15, opaque: the
                                          dark curtain wall
  SlabEdge     Concrete      176,170,160  floor-plate edges
  TaxiBody     SmoothPlastic 222,216,206  the taxis' pale body
  SilverGlass  Glass         150,158,160  Reflectance 0.25: Hanji Lantern
  JadeGlass    Glass          64, 92, 84  Reflectance 0.2: Jade Pagoda
  FrameRed     Metal         128, 46, 36  a deep oxide red: the Dancheong
                                          frame
             SilverGlass, JadeGlass and FrameRed are approved as starting
             values, to be judged in the place; ContextPlan's
             SIGNATURE_FINISHES (all on) switches each to its fallback
             (TowerGlass, TowerGlass, Kit Fin bronze). Section 7's "no
             painted accent colours" governs Dalbit itself; FrameRed is a
             neighbour's.
Gates        The snapshot of Workspace.DalbitContext equals an unparented
             Context.build from a fresh clone (8930 / 717132973), and
             Workspace.Dalbit.Building's snapshot is unchanged by the
             context build. Recipes in docs/TOOLING.md.
]==]